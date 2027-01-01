extends GutTest
## V09 FxLayer behaviour. Pure presentation: no simulation objects are created or mutated.

var _fx: FxLayer


func before_each() -> void:
	_fx = FxLayer.new()
	_fx.bind_player(1, &"warrior")


func after_each() -> void:
	_fx.free()


func test_duplicate_event_is_dropped_and_clear_resets_dedupe() -> void:
	var row: Dictionary = FxTestRows.hit(7, 1, 2, 12)
	assert_eq(_fx.apply_events(FxTestRows.rows([row])), 1)
	var live: int = _fx.live_count()
	assert_gt(live, 0)
	assert_eq(_fx.apply_events(FxTestRows.rows([row, row])), 0, "replayed id is not a new hit")
	assert_eq(_fx.live_count(), live)
	assert_eq(_fx.stats()["duplicates"], 2)
	_fx.clear()
	_fx.bind_player(1, &"warrior")
	assert_eq(_fx.apply_events(FxTestRows.rows([row])), 1, "after clear the same id is a fresh scope")


func test_same_tick_multi_hit_each_get_effects() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10), FxTestRows.hit(2, 1, 3, 11), FxTestRows.hit(3, 1, 4, 12)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 3)
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 3)
	assert_eq(_fx.count_kind(FxEffect.Kind.HIT_FLASH), 3)


func test_many_hits_on_one_target_cap_numbers_but_not_flashes() -> void:
	var items: Array = []
	for i: int in 5:
		items.append(FxTestRows.hit(10 + i, 1, 2, 5 + i))
	_fx.apply_events(FxTestRows.rows(items))
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 2, "documented per-target number cap")
	assert_eq(_fx.count_kind(FxEffect.Kind.HIT_FLASH), 5)


func test_missing_target_anchor_omits_every_effect() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10, true, false)]))
	assert_eq(_fx.live_count(), 0)
	assert_eq(_fx.stats()["omitted"], 1)


func test_missing_actor_anchor_keeps_target_impact_but_no_slash() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10, false, true)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.SPARK), 1)
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 1)


func test_missing_or_nonfinite_death_anchor_is_omitted() -> void:
	var bad: Dictionary = FxTestRows.death(2, 5)
	bad["actor_position"] = Vector2(INF, 0.0)
	_fx.apply_events(FxTestRows.rows([FxTestRows.death(1, 5, false), bad]))
	assert_eq(_fx.count_kind(FxEffect.Kind.DEATH_BURST), 0)
	assert_eq(_fx.stats()["omitted"], 2)


func test_pool_stays_bounded_under_4x_burst() -> void:
	_fx.set_presentation_clock(false, 4)
	var worst: int = 0
	var next_id: int = 1
	for batch: int in 40:
		var items: Array = []
		for i: int in 30:
			items.append(FxTestRows.hit(next_id, 1, 2 + i % 6, 10 + i))
			next_id += 1
		items.append(FxTestRows.death(next_id, 2 + batch % 6))
		next_id += 1
		_fx.apply_events(FxTestRows.rows(items))
		worst = maxi(worst, _fx.live_count())
		_fx.advance(0.016)
	assert_true(worst <= FxLayer.POOL_SIZE_4X, "live %d" % worst)
	assert_true(_fx.count_kind(FxEffect.Kind.NUMBER) <= 12)
	assert_gt(_fx.stats()["dropped"], 0, "excess is coalesced, not queued")


func test_clear_leaves_no_live_effect_or_flash() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10), FxTestRows.death(2, 2)]))
	assert_gt(_fx.live_count(), 0)
	_fx.clear()
	assert_eq(_fx.live_count(), 0)
	assert_eq(_fx.flash_modulate_for(2), Color(1, 1, 1, 1))
	assert_eq(_fx.current_shake(), Vector2.ZERO)
	assert_eq(_fx.stats()["seen"], 0)


func test_reduced_effects_disable_shake_and_cap_flash() -> void:
	watch_signals(_fx)
	_fx.bind_boss(9)
	_fx.set_reduced_effects(true)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10), FxTestRows.death(2, 9)]))
	assert_signal_not_emitted(_fx, "shake_requested")
	assert_eq(_fx.current_shake(), Vector2.ZERO)
	var params: Array = get_signal_parameters(_fx, "hit_flash_requested")
	assert_eq(params[2], FxLayer.FLASH_INTENSITY_REDUCED)
	assert_lt(_fx.flash_modulate_for(2).r, 1.0 + FxLayer.FLASH_INTENSITY_REDUCED)
	# Same input in normal mode does shake and flashes harder.
	var normal := FxLayer.new()
	watch_signals(normal)
	normal.bind_boss(9)
	normal.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10), FxTestRows.death(2, 9)]))
	assert_signal_emitted(normal, "shake_requested")
	assert_gt(normal.flash_modulate_for(2).r, _fx.flash_modulate_for(2).r)
	normal.free()


func test_pause_freezes_lifetimes_and_resume_expires_them() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	_fx.advance(0.05)
	var ages: Array[float] = []
	for entry: Dictionary in _fx.live_effects():
		ages.append(entry["age"])
	_fx.set_presentation_clock(true, 1)
	_fx.advance(5.0)
	var frozen: Array[float] = []
	for entry: Dictionary in _fx.live_effects():
		frozen.append(entry["age"])
	assert_eq(frozen, ages)
	assert_gt(_fx.live_count(), 0)
	_fx.set_presentation_clock(false, 1)
	for i: int in 30:
		_fx.advance(0.1)
	assert_eq(_fx.live_count(), 0, "TTL always reclaims the pool")


func test_number_text_is_exactly_formula_damage_and_can_be_hidden() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 37), FxTestRows.hit(2, 1, 3, 9999), FxTestRows.hit(3, 1, 4, 0)]))
	var shown: Array[String] = []
	for entry: Dictionary in _fx.live_effects():
		if entry["kind"] == FxEffect.Kind.NUMBER:
			shown.append(entry["text"])
	shown.sort()
	assert_eq(shown, ["0", "37", "9999"], "overkill is not clamped or inferred")
	_fx.clear()
	_fx.bind_player(1, &"warrior")
	_fx.show_numbers = false
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 37)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 1, "hiding numbers keeps the hit cue")
	var negative: Dictionary = FxTestRows.hit(2, 1, 3, -4)
	_fx.show_numbers = true
	_fx.apply_events(FxTestRows.rows([negative]))
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 0, "undocumented values are not displayed")


func test_scope_lock_drops_other_attempt_and_new_scope_purges_old() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	assert_gt(_fx.live_count(), 0)
	_fx.set_scope(1, &"c1", 2)
	assert_eq(_fx.live_count(), 0, "attempt 1 effects purged on scope switch")
	assert_eq(_fx.apply_events(FxTestRows.rows([FxTestRows.hit(2, 1, 2, 10, true, true, 1)])), 0, "stale attempt rejected")
	assert_eq(_fx.live_count(), 0)
	assert_eq(_fx.apply_events(FxTestRows.rows([FxTestRows.hit(2, 1, 2, 10, true, true, 2)])), 1)
	_fx.clear()
	assert_eq(_fx.live_count(), 0)
	assert_eq(_fx.apply_events(FxTestRows.rows([FxTestRows.hit(3, 1, 2, 10, true, true, 9)])), 1, "clear drops the lock")


func test_unlocked_scope_change_purges_previous_attempt() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10, true, true, 1)]))
	_fx.apply_events(FxTestRows.rows([FxTestRows.death(1, 2, true, 2)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.DEATH_BURST), 1)


func test_death_with_removed_actor_uses_last_known_anchor_and_same_step_deaths_both_burst() -> void:
	watch_signals(_fx)
	_fx.bind_boss(9)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 9, 5000), FxTestRows.death(2, 9), FxTestRows.death(3, 1)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.DEATH_BURST), 2)
	assert_signal_emitted(_fx, "shake_requested")
	var sizes: Array[float] = []
	for e: FxEffect in _fx._pool:
		if e.active and e.kind == FxEffect.Kind.DEATH_BURST:
			sizes.append(e.size)
	sizes.sort()
	assert_eq(sizes, [1.2, 1.8], "player and boss bursts differ")


func test_cast_and_melee_read_differently() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 1)
	assert_eq(_fx.count_kind(FxEffect.Kind.BOLT), 0)
	_fx.clear()
	_fx.bind_player(1, &"mage")
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.SLASH), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.BOLT), 1)
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 1)
	_fx.clear()
	_fx.bind_player(1, &"warrior")
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 2, 1, 6)]))
	assert_eq(_fx.count_kind(FxEffect.Kind.CLAW), 1, "enemy hit on the player reads as a claw")


func test_flash_modulate_brightens_only_the_flashed_actor() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	assert_gt(_fx.flash_modulate_for(2).r, 1.0)
	assert_eq(_fx.flash_modulate_for(3), Color(1, 1, 1, 1))


## V101-D118 removes the per-kill EXP label; the loot name is the only reward text left.
func test_reward_floats_the_humanized_loot_and_no_exp() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	assert_eq(_fx.apply_reward(FxTestRows.reward("s1", 24, "admitted", "iron_sword")), 1, "falls back to the player's last row anchor")
	var texts: Array[String] = []
	for entry: Dictionary in _fx.live_effects():
		if entry["kind"] == FxEffect.Kind.TEXT:
			texts.append(entry["text"])
	texts.sort()
	assert_eq(texts, ["Iron Sword"])
	assert_eq(_fx.apply_reward(FxTestRows.reward("s2", 0, "rejected", "ember_ring")), 1, "a lost item is still named")
	assert_eq(_fx.apply_reward(FxTestRows.reward("s3", 5, "no_drop", "")), 0, "EXP alone floats nothing")
	assert_eq(_fx.apply_reward(FxTestRows.reward("s1", 24, "admitted", "iron_sword")), 0, "duplicate reward ignored")


## V101-D112: a drop waiting on the floor is visible there; only a lost one is written out.
func test_only_a_lost_item_floats_a_full_pack_warning() -> void:
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 2, 10)]))
	var waiting := FxTestRows.reward("s1", 0, "rejected", "ember_ring")
	waiting["loot_floor_id"] = 1
	assert_eq(_fx.apply_reward(waiting), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.TEXT), 0)
	assert_eq(_fx.apply_reward(FxTestRows.reward("s2", 0, "rejected", "ember_ring")), 1)
	var texts: Array = _fx.live_effects().filter(func(entry: Dictionary) -> bool: return entry["kind"] == FxEffect.Kind.TEXT)
	assert_eq(texts.size(), 1)
	assert_string_contains(String(texts[0]["text"]), "lost")


func test_reward_without_any_anchor_is_omitted() -> void:
	var fresh := FxLayer.new()
	assert_eq(fresh.apply_reward(FxTestRows.reward("s1", 24, "admitted", "iron_sword")), 0)
	assert_eq(fresh.apply_reward(FxTestRows.reward("s2", 3, "admitted", "iron_sword"), Vector2(10, 10)), 1, "explicit anchor works")
	fresh.free()


func test_level_up_and_enrage_cues() -> void:
	watch_signals(_fx)
	_fx.bind_boss(9)
	_fx.apply_events(FxTestRows.rows([FxTestRows.hit(1, 1, 9, 5)]))
	var enrage: Dictionary = {"type": "boss_enraged", "attempt_id": 1, "session_generation": 1, "character_id": "c1", "event_id": 4}
	assert_eq(_fx.apply_reward(enrage), 1)
	assert_eq(_fx.apply_reward(enrage), 0, "duplicate enrage ignored")
	assert_eq(_fx.count_kind(FxEffect.Kind.ENRAGE_WAVE), 1)
	assert_signal_emitted(_fx, "shake_requested")
	var level: Dictionary = {"type": "level_up", "attempt_id": 1, "session_generation": 1, "character_id": "c1", "level": 6}
	assert_eq(_fx.apply_reward(level), 1)
	assert_eq(_fx.apply_reward({"type": "other"}), 0)
	var texts: Array[String] = []
	for entry: Dictionary in _fx.live_effects():
		texts.append(entry["text"])
	assert_has(texts, "LEVEL 6")


func test_humanize() -> void:
	assert_eq(FxLayer.humanize("iron_sword"), "Iron Sword")
	assert_eq(FxLayer.humanize(""), "Item")


func test_malformed_rows_are_rejected_without_error() -> void:
	var bad: Dictionary = {"type": SimEvent.ATTACK_HIT, "generation": 1}
	assert_eq(_fx.apply_events(FxTestRows.rows([bad, {"type": &"unknown"}, {}])), 0)
	assert_eq(_fx.live_count(), 0)


func test_reduced_live_budget_and_speed_switch_trim_existing_pool() -> void:
	var items: Array[Dictionary] = []
	for i: int in 20:
		items.append(FxTestRows.hit(i+1, 1, i+2, 10))
	_fx.apply_events(items)
	_fx.set_reduced_effects(true)
	assert_eq(_fx.effective_capacity(), 48)
	assert_lte(_fx.live_count(), 48)
	_fx.set_presentation_clock(false, 4)
	assert_eq(_fx.effective_capacity(), 24)
	assert_lte(_fx.live_count(), 24)
	assert_lte(_fx.count_kind(FxEffect.Kind.NUMBER), 6)


func test_typed_wand_impact_uses_applied_damage_without_launching_a_cosmetic_bolt() -> void:
	var row := FxTestRows.hit(20, 1, 2, 85)
	row.merge({"typed": true, "applied_damage": 20, "origin_family_id": &"wand"}, true)
	assert_eq(_fx.apply_events(FxTestRows.rows([row])), 1)
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 1)
	assert_eq(_fx.count_kind(FxEffect.Kind.CAST), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.BOLT), 0)
	var numbers: Array[String] = []
	for effect: Dictionary in _fx.live_effects():
		if effect.kind == FxEffect.Kind.NUMBER:
			numbers.append(effect.text)
	assert_eq(numbers, ["20"])
	var positive_count := _fx.live_count()
	var spent := FxTestRows.hit(21, 1, 2, 85)
	spent.merge({"typed": true, "applied_damage": 0, "origin_family_id": &"wand"}, true)
	assert_eq(_fx.apply_events(FxTestRows.rows([spent])), 1)
	assert_eq(_fx.live_count(), positive_count, "Accepted zero-damage cue has no damage feedback.")


func _typed_wand_release(event_id: int, release: int, arrival: int, expiry: int) -> Dictionary:
	var row := FxTestRows.hit(event_id, 1, 2, 0)
	row.merge({"type": SimEvent.PROJECTILE_RELEASED, "typed": true, "delivery_kind": ActionDef.PROJECTILE,
		"action_instance_id": event_id, "tick": release, "release_tick": release,
		"trajectory": {"origin": Vector2.ZERO, "endpoint": Vector2(90, 0),
			"arrival_tick": arrival, "expiry_tick": expiry}}, true)
	return row


func _active_typed_bolts() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for effect: Dictionary in _fx.live_effects():
		if effect.kind == FxEffect.Kind.BOLT and effect.has("action_instance_id"):
			rows.append(effect)
	return rows


func test_typed_release_moves_only_by_observed_tick_then_retires_at_arrival() -> void:
	var release := _typed_wand_release(1, 112, 130, 172)
	_fx.set_scope(1, &"c1", 1)
	_fx.sample_typed_flights(112)
	assert_eq(_fx.apply_events(FxTestRows.rows([release])), 1)
	var bolts := _active_typed_bolts()
	assert_eq(bolts.size(), 1)
	if bolts.is_empty():
		return
	assert_almost_eq(bolts[0].to.x, 0.0, 0.001, "No beam stretches to target at launch.")
	_fx.advance(2.0)
	bolts = _active_typed_bolts()
	assert_eq(bolts.size(), 1)
	if bolts.is_empty():
		return
	assert_almost_eq(bolts[0].to.x, 0.0, 0.001, "Wall-clock cosmetic aging cannot move the flight.")
	_fx.sample_typed_flights(121)
	bolts = _active_typed_bolts()
	assert_almost_eq(bolts[0].to.x, 45.0, 0.001)
	assert_almost_eq(bolts[0].pos.x, 27.0, 0.001, "Only the short travelled tail is painted.")
	_fx.set_presentation_clock(true, 4)
	_fx.sample_typed_flights(124, 0.5)
	assert_almost_eq(_active_typed_bolts()[0].to.x, 45.0, 0.001)
	_fx.set_presentation_clock(false, 4)
	_fx.sample_typed_flights(121, 0.5)
	assert_almost_eq(_active_typed_bolts()[0].to.x, 47.5, 0.001)
	_fx.sample_typed_flights(129, 0.5)
	assert_eq(_active_typed_bolts().size(), 1)
	_fx.sample_typed_flights(130)
	assert_true(_active_typed_bolts().is_empty())
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 0, "Drawing never invents actual damage.")


func test_typed_flight_expiry_miss_and_scope_cleanup_do_not_reach_endpoint() -> void:
	var first := _typed_wand_release(1, 112, 130, 116)
	_fx.set_scope(1, &"c1", 1)
	_fx.sample_typed_flights(112)
	assert_eq(_fx.apply_events(FxTestRows.rows([first])), 1)
	var cancelled := first.duplicate(true)
	cancelled["type"] = SimEvent.ACTION_CANCELLED
	cancelled["event_id"] = 2
	assert_eq(_fx.apply_events(FxTestRows.rows([cancelled])), 0)
	assert_eq(_active_typed_bolts().size(), 1, "Cancel after release cannot erase admitted travel.")
	_fx.sample_typed_flights(115, 0.5)
	var bolts := _active_typed_bolts()
	assert_eq(bolts.size(), 1)
	if not bolts.is_empty():
		assert_almost_eq(bolts[0].to.x, 17.5, 0.001)
	_fx.sample_typed_flights(116)
	assert_true(_active_typed_bolts().is_empty())
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 0)

	var next := _typed_wand_release(3, 120, 132, 150)
	_fx.sample_typed_flights(120)
	assert_eq(_fx.apply_events(FxTestRows.rows([next])), 1)
	var miss := next.duplicate(true)
	miss.merge({"type": SimEvent.ACTION_MISSED, "event_id": 4, "tick": 132}, true)
	assert_eq(_fx.apply_events(FxTestRows.rows([miss])), 1)
	assert_true(_active_typed_bolts().is_empty())
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 0)

	var last := _typed_wand_release(5, 134, 152, 173)
	_fx.sample_typed_flights(134)
	assert_eq(_fx.apply_events(FxTestRows.rows([last])), 1)
	assert_eq(_active_typed_bolts().size(), 1)
	_fx.clear_typed_flights()
	assert_true(_active_typed_bolts().is_empty())
	_fx.set_scope(2, &"c1", 2)
	assert_eq(_fx.apply_events(FxTestRows.rows([last])), 0, "Old generation/attempt cannot recreate a cleared flight.")
	var malformed := _typed_wand_release(6, 1, 16, 20)
	malformed.merge({"generation": 2, "attempt_id": 2}, true)
	malformed["trajectory"]["endpoint"] = Vector2.INF
	assert_eq(_fx.apply_events(FxTestRows.rows([malformed])), 0)
	assert_true(_active_typed_bolts().is_empty())


func test_typed_wand_flights_use_existing_reduced_pool_budget() -> void:
	_fx.set_reduced_effects(true)
	_fx.set_presentation_clock(false, 4)
	for tick: int in range(100, 140):
		_fx.sample_typed_flights(tick)
		_fx.apply_events(FxTestRows.rows([_typed_wand_release(tick, tick, 220, 240)]))
	assert_gt(_active_typed_bolts().size(), 0)
	assert_lt(_active_typed_bolts().size(), 40)
	assert_lte(_fx.live_count(), _fx.effective_capacity())
	_fx.clear()
	assert_eq(_fx.live_count(), 0)


func test_scoped_miss_retires_one_enemy_tide_orb_without_clearing_other_guided_flights() -> void:
	_fx.set_scope(1, &"c1", 1)
	var orb := _typed_wand_release(41, 112, 140, 187)
	orb.merge({"actor_id": 2, "target_id": 1, "action_def_id": &"v101_abbess_of_tides_attack"}, true)
	orb.trajectory["guidance"] = ActionDef.TRACK_LOCKED_TARGET
	var wand := _typed_wand_release(42, 112, 140, 187)
	wand.trajectory["guidance"] = ActionDef.TRACK_LOCKED_TARGET
	_fx.sample_typed_flights(112)
	assert_eq(_fx.apply_events(FxTestRows.rows([orb, wand])), 2)
	# Sampling without a new segment is legal during interpolation; it is not a cancellation.
	_fx.sample_typed_flights(113, 0.85)
	assert_eq(_active_typed_bolts().size(), 2)
	# Terminal event references the released shot, not the killer or a new visual action.
	var miss := SimEvent.create(SimEvent.ACTION_MISSED, 43, 114, ActorRef.create(1, 2),
		ActorRef.create(1, 1), 0, 1, &"c1")
	miss.typed = true
	miss.delivery_kind = ActionDef.PROJECTILE
	miss.action_def_id = &"v101_abbess_of_tides_attack"
	miss.action_sequence = 41
	miss.miss_reason = &"source_retired"
	var result := StepResult.new()
	result.tick = 114
	result.generation = 1
	result.attempt_id = 1
	result.character_id = &"c1"
	result.events.append(miss)
	# Scope survives a boss-to-Farm transition; the source is absent from the current snapshot.
	var rows := CombatVisualProjection.resolved_events(result, {1: Vector2.ZERO}, {2: Vector2(90, 0)})
	assert_eq(rows.size(), 1)
	assert_eq(_fx.apply_events(rows), 1)
	_fx.sample_typed_flights(115, 1.0)
	var remaining := _active_typed_bolts()
	assert_eq(remaining.size(), 1)
	if remaining.size() == 1:
		assert_eq(remaining[0].action_instance_id, 42, "A different caster's guided shot must persist.")
	assert_eq(_fx.count_kind(FxEffect.Kind.NUMBER), 0)
	assert_eq(_fx.count_kind(FxEffect.Kind.ARCANE_IMPACT), 0)


func test_piercing_contacts_keep_one_bolt_until_the_final_victim() -> void:
	var release := _typed_wand_release(1, 112, 130, 172)
	release["origin_family_id"] = &"bow"
	release["action_def_id"] = &"w9_bow_active"
	release["trajectory"]["contact_policy"] = ActionDef.FIRST_ELIGIBLE_CONTACT
	release["trajectory"]["travel_ticks_exact"] = 18.0
	_fx.set_scope(1, &"c1", 1)
	_fx.sample_typed_flights(112)
	assert_eq(_fx.apply_events(FxTestRows.rows([release])), 1)
	for index: int in 3:
		var tick := 115 + 3 * index
		_fx.sample_typed_flights(tick)
		var hit := FxTestRows.hit(index + 2, 1, index + 2, 10)
		hit.merge({"tick": tick, "typed": true, "action_instance_id": 1, "applied_damage": 10,
			"origin_family_id": &"bow", "action_def_id": &"w9_bow_active", "delivery_kind": ActionDef.PROJECTILE,
			"projectile_contact_point": Vector2(15 + index * 15, 0), "projectile_continues": index < 2}, true)
		assert_eq(_fx.apply_events(FxTestRows.rows([hit])), 1)
		assert_eq(_active_typed_bolts().size(), 1 if index < 2 else 0)


func test_recovery_shows_only_a_committed_player_heal_once() -> void:
	var row := FxTestRows.hit(7, 1, 1, 12)
	row["type"] = SimEvent.ALLY_HEALED
	row["healed_hp"] = 0
	assert_eq(_fx.apply_events(FxTestRows.rows([row])), 0)
	row["healed_hp"] = 12
	assert_eq(_fx.apply_events(FxTestRows.rows([row, row])), 1)
	assert_eq(_fx.live_count(), 1)
