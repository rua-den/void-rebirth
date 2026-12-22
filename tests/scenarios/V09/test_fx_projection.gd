extends GutTest
## FxLayer driven by the real facade projection (MvpGame._resolved_visual_events), including a
## victim absent from the resolved snapshot and a boundary with read-only rows.


const ActiveArt = preload("res://game/presentation/fx/active_skill_art.gd")

class UnavailableDaggerArt extends "res://game/presentation/fx/active_skill_art.gd":
	var wrong_size := false
	var attempted: Array[String] = []

	func _load_atlas(path: String) -> Texture2D:
		attempted.append(path)
		if path == DAGGER_R02_PATH:
			if not wrong_size:
				return null
			var invalid := PlaceholderTexture2D.new()
			invalid.size = Vector2.ONE
			return invalid
		return super._load_atlas(path)

func test_removed_victim_still_bursts_from_projected_last_known_anchor() -> void:
	var result := StepResult.new()
	result.generation = 3
	result.attempt_id = 4
	result.character_id = &"player_warrior"
	result.tick = 10
	var attacker := ActorRef.create(3, 1)
	var target := ActorRef.create(3, 2)
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 10, attacker, target, 55, 4, &"player_warrior"))
	result.events.append(SimEvent.create(SimEvent.ACTOR_DIED, 2, 10, target, ActorRef.none(), 0, 4, &"player_warrior"))
	var resolved: Dictionary = {1: Vector2(0, 0)}
	var previous: Dictionary = {1: Vector2(0, 0), 2: Vector2(80, 5)}
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result, resolved, previous)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["target_position_source"], &"last_known_snapshot")
	var fx := FxLayer.new()
	fx.bind_player(1, &"warrior")
	assert_eq(fx.apply_events(rows), 2)
	assert_eq(fx.count_kind(FxEffect.Kind.DEATH_BURST), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 1)
	assert_eq(fx.apply_events(rows), 0, "re-emitted identical rows are duplicates")
	var numbers: Array[String] = []
	for entry: Dictionary in fx.live_effects():
		if entry["kind"] == FxEffect.Kind.NUMBER:
			numbers.append(entry["text"])
	assert_eq(numbers, ["55"], "number equals the projected formula_damage")
	assert_true(rows[0].is_read_only(), "layer consumed read-only rows without mutating them")
	fx.free()


func test_projection_without_any_position_yields_no_effects() -> void:
	var result := StepResult.new()
	result.generation = 1
	result.attempt_id = 1
	result.character_id = &"c"
	result.tick = 1
	result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, 1, 1, ActorRef.create(1, 1), ActorRef.create(1, 2), 8, 1, &"c"))
	var rows: Array[Dictionary] = MvpGame._resolved_visual_events(result)
	var fx := FxLayer.new()
	assert_eq(fx.apply_events(rows), 1, "accepted event")
	assert_eq(fx.live_count(), 0, "but no guessed anchor, so no effect")
	fx.free()

func test_authored_gloves_normal_hit_keeps_only_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"gloves", false, 10, 0)


func test_authored_gloves_active_hit_keeps_only_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"gloves", true, 12, 0)


func test_authored_sword_hit_keeps_slash_and_victim_feedback() -> void:
	_assert_authored_melee_feedback(&"sword", false, 12, 1)


func _assert_authored_melee_feedback(family: StringName, active: bool, impact: int, slashes: int) -> void:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 61, &"char_1", true), diag.summary())
	# Use the actual reward-mode binder, including STR for the Gloves active.
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	assert_not_null(policy, diag.summary())
	if policy == null:
		host.stop()
		return
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 2, AttributeAllocation.BASE))
	assert_true(allocation.allocate(AttributeAllocation.STR, 5))
	var loadout := policy.compile_loadout(family, 2, allocation, [], [], [], diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		host.stop()
		return
	assert_eq(loadout.primary.family_id(), family)
	var bundle := loadout.actions
	if active and family == &"gloves":
		assert_eq(bundle[1].supplemental_attribute_id, AttributeAllocation.STR)
		assert_gt(loadout.primary.value_q(AttributeAllocation.STR), 0)
		assert_eq(bundle[1].cooldown_ticks, 240)
	var source := loadout.player_spawn(&"char_1", 2, Vector2.ZERO)
	assert_not_null(source)
	if source == null:
		host.stop()
		return
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(20.0, 0.0), 1)
	enemy.radius = 1.0
	enemy.profile.base.max_hp = 500
	var player := host.register_actor(source, diag)
	var target := host.register_actor(enemy, diag)
	assert_true(diag.is_valid() and not player.is_none() and not target.is_none(), diag.summary())
	if player.is_none() or target.is_none():
		host.stop()
		return
	var action_id := bundle[1].action_id if active else &""
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action_id)), &"")
	var found := 0
	for i: int in 45:
		var step := host.step()
		var positions := CombatVisualProjection.actor_positions(host.snapshot())
		for row: Dictionary in CombatVisualProjection.resolved_events(step, positions):
			if row.type != SimEvent.ATTACK_HIT or row.actor_id != player.actor_id:
				continue
			found += 1
			assert_eq(row.origin_family_id, family)
			assert_eq(row.delivery_kind, ActionDef.MELEE)
			assert_eq(row.action_def_id, bundle[1 if active else 0].action_id)
			assert_eq(row.tick - row.start_tick, impact, "Authored, neutral-speed impact tick.")
			assert_eq(row.target_id, target.actor_id)
			assert_gt(row.applied_damage, 0)
			assert_eq(host.actor_state(target).hp(), 500 - int(row.applied_damage))
			_assert_melee_effects(row, player.actor_id, slashes)
			assert_eq(host.actor_state(target).hp(), 500 - int(row.applied_damage), "FX cannot touch HP.")
	assert_eq(found, 1, "The admitted action has exactly one real contact.")
	host.stop()


func _assert_melee_effects(row: Dictionary, player_id: int, slashes: int) -> void:
	var fx := FxLayer.new()
	fx.bind_player(player_id, &"warrior")
	assert_true(row.is_read_only())
	assert_eq(fx.apply_events([row]), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.SLASH), slashes)
	assert_eq(fx.count_kind(FxEffect.Kind.SPARK), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.HIT_FLASH), 1)
	assert_eq(fx.count_kind(FxEffect.Kind.NUMBER), 1)
	assert_eq(fx.live_count(), 3 + slashes, "No replacement actor effect was fabricated.")
	assert_gt(fx.flash_modulate_for(row.target_id).r, 1.0)
	assert_eq(fx.flash_modulate_for(player_id), Color.WHITE)
	for effect: Dictionary in fx.live_effects():
		match effect.kind:
			FxEffect.Kind.SPARK:
				assert_eq(effect.pos, row.target_position + Vector2(0.0, -FxLayer.CHEST_LIFT))
			FxEffect.Kind.NUMBER:
				assert_eq(effect.actor_id, row.target_id)
				assert_eq(effect.text, str(row.applied_damage))
	fx.free()


func test_exact_raster_cues_follow_the_five_real_authored_active_actions() -> void:
	_assert_raster_action(&"sword", [], [12], [])
	_assert_raster_action(&"wand", [12], [47], [])
	_assert_raster_action(&"slingshot", [12, 20, 27], [20, 28, 35], [])
	_assert_raster_action(&"gloves", [], [12], [])
	_assert_raster_action(&"dagger", [], [8, 13, 18], [])


func test_lost_targets_never_get_a_raster_impact_and_affected_flights_retire() -> void:
	_assert_raster_action(&"dagger", [], [8], [13], 9)
	_assert_raster_action(&"slingshot", [], [], [12, 20, 27], 9)
	# The first homing bolt was visible before loss, then the real terminal miss clears it.
	_assert_raster_action(&"wand", [12], [], [], 15)


func _assert_raster_action(family: StringName, expected_launches: Array, expected_hits: Array,
		expected_misses: Array, lose_target_at: int = -1) -> void:
	var diagnostic := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diagnostic)
	var loadout := policy.compile_loadout(family, 1, AttributeAllocation.new(), [], [], [], diagnostic)
	var active: ActionDef = loadout.actions[1]
	var host := SimulationHost.new()
	var attempt := 61
	assert_true(host.start(1, diagnostic, attempt, &"char_1", true), diagnostic.summary())
	var player := host.register_actor(loadout.player_spawn(&"char_1", 1, Vector2.ZERO), diagnostic)
	var enemy_x: float = 180.0 if family == &"wand" else (120.0 if family == &"slingshot" else 24.0)
	if family == &"dagger" and lose_target_at >= 0:
		enemy_x = 35.0
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(enemy_x, 0.0), 1)
	enemy.radius = 3.0
	enemy.profile.base.max_hp = 100000
	var target := host.register_actor(enemy, diagnostic)
	var interceptor := ActorRef.none()
	if family == &"slingshot":
		var other := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(60.0, 0.0), 1)
		other.radius = 3.0
		other.profile.base.max_hp = 100000
		interceptor = host.register_actor(other, diagnostic)
	assert_true(diagnostic.is_valid(), diagnostic.summary())
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target, active.action_id)), &"")
	var view := ArenaView.new()
	var fx := view.fx_layer()
	view.set_reduced_effects(true)
	view.set_typed_player_family(family)
	fx.set_scope(1, &"char_1", attempt)
	var projection := CombatVisualProjection.new()
	projection.prime(host.snapshot(true))
	var model := {"app_state": "RUNNING", "v101": true, "generation": 1, "attempt_id": attempt, "selected_character_id": "char_1"}
	var launches: Array[int] = []
	var hits: Array[int] = []
	var misses: Array[int] = []
	var launch_lifts := {}
	var active_rows: Array[Dictionary] = []
	for i: int in 62:
		fx.advance(1.0 / float(CombatConstants.TICK_RATE))
		if i == lose_target_at:
			if family == &"dagger":
				assert_eq(host.submit_move(MoveIntent.toward_point(1, target, Vector2(38, 0.0), 0.0)), &"")
			else:
				host.remove_actor(target)
		var step := host.step()
		var snapshot := host.snapshot(true)
		if family != &"slingshot":
			fx.set_actor_height(target.actor_id, 100.0)
		CombatPresentationBridge.observe_snapshot(view, snapshot)
		var rows := CombatPresentationBridge.apply_resolved(view, projection.prepare(step, false, snapshot), model)
		view.present_frame(0.5)
		for row: Dictionary in rows:
			if row.actor_id != player.actor_id or row.get("action_def_id") != active.action_id:
				continue
			var tick := int(row["tick"])
			var ordinal := int(row.get("impact_index", 0))
			var release := StringName("%s_release" % family)
			var flight := StringName("%s_flight" % family)
			var contact := StringName("%s_contact" % family)
			match row.type:
				SimEvent.PROJECTILE_RELEASED:
					launches.append(tick)
					active_rows.append(row)
					var head := _find_raster(fx, flight, row)
					var launch := _find_raster(fx, release, row)
					assert_false(head.is_empty() or launch.is_empty(), "%s release %d has two admitted cue records" % [family, ordinal])
					if not head.is_empty() and not launch.is_empty():
						assert_eq(head["pos"], launch["pos"])
						launch_lifts[ordinal] = launch["pos"] - row["trajectory"]["origin"]
						assert_eq(launch["event_tick"], tick)
				SimEvent.ATTACK_HIT:
					hits.append(tick)
					active_rows.append(row)
					var impact := _find_raster(fx, contact, row)
					assert_false(impact.is_empty(), "%s as emitted at %d, ordinal %d" % [family, tick, ordinal])
					if not impact.is_empty():
						var at: Vector2 = impact["to"] if family == &"sword" else impact["pos"]
						if family == &"slingshot":
							assert_eq(row.target_id, interceptor.actor_id, "use the body actually intersected, never the original aim")
							assert_eq(at, row.projectile_contact_point + launch_lifts[ordinal])
						else:
							assert_eq(row.target_id, target.actor_id)
							assert_eq(at, row.target_position + Vector2(0.0, -100.0 * FxLayer.CHEST_FRACTION),
								"impact uses the actual victim's chest, never the caster or a guessed location")
						assert_eq(impact["event_tick"], tick)
					if family in [&"slingshot", &"wand"]:
						assert_true(_find_raster(fx, flight, row).is_empty(), "terminal contact retires its exact flight")
					if family in [&"slingshot", &"gloves", &"dagger"]:
						assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 0)
				SimEvent.ACTION_MISSED:
					misses.append(tick)
					assert_true(_find_raster(fx, flight, row).is_empty(), "terminal miss retires its exact flight")
					assert_true(_find_raster(fx, contact, row).is_empty(), "no impact VFX on a miss")
	assert_eq(launches, expected_launches, str(family))
	assert_eq(hits, expected_hits, str(family))
	if family == &"wand" and lose_target_at >= 0:
		assert_eq(misses.size(), 1, "the real lost target emits one miss; do not force a hardcoded ETA")
	else:
		assert_eq(misses, expected_misses, str(family))
	assert_eq(fx.count_kind(FxEffect.Kind.BOLT), 0)
	assert_eq(fx.apply_events(active_rows), 0, "re-delivery cannot resurrect a launch or impact")
	fx.set_scope(2, &"char_1", 62)
	assert_eq(fx.live_count(), 0, "retry purges active art and flights")
	assert_eq(fx.apply_events(active_rows), 0, "retry rejects old attempt rows")
	host.stop()
	view.free()


func _find_raster(fx: FxLayer, cue: StringName, row: Dictionary) -> Dictionary:
	for effect: Dictionary in fx.live_effects():
		if (effect.get("raster_cue") == cue and effect.get("action_instance_id") == row.get("action_instance_id")
				and effect.get("impact_index") == row.get("impact_index", 0)):
			return effect
	return {}


func test_raster_lifetimes_use_presentation_clock_and_authored_frames() -> void:
	var fx := FxLayer.new()
	fx.bind_player(1, &"warrior")
	var row := _raster_test_hit()
	assert_eq(fx.apply_events([row]), 1)
	var cue := preload("res://game/presentation/fx/active_skill_art.gd").new()
	var sword := cue.cue_for(row, cue.Phase.CONTACT, 1)
	assert_eq(sword.frame_region(0.04), Rect2(0.0, 0.0, 128.0, 128.0))
	assert_eq(sword.frame_region(0.05), Rect2(128.0, 0.0, 128.0, 128.0))
	assert_eq(sword.frame_region(0.15), Rect2(256.0, 0.0, 128.0, 128.0))
	assert_eq(sword.pivot, Vector2(112.0, 64.0))
	assert_almost_eq(sword.scale, 0.64, 0.0001)
	assert_eq(FxPainter.raster_tint(fx.is_reduced()), Color.WHITE)
	fx.set_reduced_effects(true)
	assert_lt(FxPainter.raster_tint(fx.is_reduced()).a, 1.0, "toggling reduced effects dims the currently bound cue without changing registration")
	assert_eq(_find_raster(fx, &"sword_contact", row)["to"], Vector2(12.0, -FxLayer.CHEST_LIFT))
	fx.set_presentation_clock(true, 1)
	fx.advance(0.08)
	assert_eq(_find_raster(fx, &"sword_contact", row)["age"], 0.0, "paused art does not age")
	fx.set_presentation_clock(false, 4)
	fx.advance(0.08)
	assert_almost_eq(_find_raster(fx, &"sword_contact", row)["age"], 0.14, 0.0001, "4x uses existing 1.75x presentation decay")
	fx.advance(0.08)
	assert_true(_find_raster(fx, &"sword_contact", row).is_empty(), "cue expires within the existing pool")
	fx.free()


func test_normal_secondary_wrong_actor_and_zero_damage_never_bind_active_art() -> void:
	var fx := FxLayer.new()
	fx.bind_player(1, &"warrior")
	var revisions: Array[Dictionary] = [
		{"action_def_id": &"w1_sword_normal"}, {"mastery_secondary": true},
		{"actor_id": 2, "target_id": 1}, {"applied_damage": 0}, {"origin_family_id": &"dagger"},
		{"impact_index": -1}, {"action_instance_id": 0},
	]
	for index: int in revisions.size():
		var row := _raster_test_hit()
		row.merge(revisions[index], true)
		row["event_id"] = index + 1
		assert_eq(fx.apply_events([row]), 1)
		assert_true(_find_raster(fx, &"sword_contact", row).is_empty(), str(revisions[index]))
	fx.free()


func test_dagger_contact_selects_exact_r02_without_retiming_or_moving_the_cue() -> void:
	var art := ActiveArt.new()
	var row := _dagger_raster_test_hit()
	var cue := art.cue_for(row, ActiveArt.Phase.CONTACT, 1)
	assert_not_null(cue)
	if cue == null:
		return
	assert_eq(cue.atlas.resource_path, "res://assets/vfx/w2_active/dagger_r02.png")
	assert_eq(FileAccess.get_sha256(cue.atlas.resource_path), "69737ae2e2e41be766a0d71be43186e5c99f13dae72089b134f75c654c073f24")
	assert_eq(cue.key, &"dagger_contact")
	assert_eq(cue.atlas.get_size(), Vector2(384.0, 128.0))
	assert_eq(cue.pivot, Vector2(64.0, 64.0))
	assert_almost_eq(cue.scale, 0.26, 0.0001)
	assert_eq(cue.durations, [40, 80, 80])
	assert_almost_eq(cue.duration, 0.20, 0.0001)
	assert_eq(cue.frame_region(0.039), Rect2(0.0, 0.0, 128.0, 128.0))
	assert_eq(cue.frame_region(0.040), Rect2(128.0, 0.0, 128.0, 128.0))
	assert_eq(cue.frame_region(0.120), Rect2(256.0, 0.0, 128.0, 128.0))
	for ordinal: int in [1, 2]:
		row["impact_index"] = ordinal
		assert_same(art.cue_for(row, ActiveArt.Phase.CONTACT, 1), cue, "later real strikes use the same cached contact cue")


func test_dagger_atlas_load_is_gated_and_falls_back_once_to_stock() -> void:
	for wrong_size: bool in [false, true]:
		var art := UnavailableDaggerArt.new()
		art.wrong_size = wrong_size
		var row := _dagger_raster_test_hit()
		assert_null(art.cue_for(row, ActiveArt.Phase.RELEASE, 1))
		var miss := row.duplicate()
		miss["type"] = SimEvent.ACTION_MISSED
		assert_null(art.cue_for(miss, ActiveArt.Phase.CONTACT, 1))
		var wrong_family := row.duplicate()
		wrong_family["origin_family_id"] = &"dual_blades"
		assert_null(art.cue_for(wrong_family, ActiveArt.Phase.CONTACT, 1))
		assert_eq(art.attempted, [], "rejected rows must not warm the texture")
		var cue := art.cue_for(row, ActiveArt.Phase.CONTACT, 1)
		assert_not_null(cue)
		if cue == null:
			continue
		assert_eq(cue.atlas.resource_path, "res://assets/vfx/w2_active/dagger.png")
		assert_eq(FileAccess.get_sha256(cue.atlas.resource_path), "78984c637fc31ba32dc784ab834cace01f02603639dd82ffde064fe6a7dcf9c5")
		assert_same(art.cue_for(row, ActiveArt.Phase.CONTACT, 1), cue)
		assert_eq(art.attempted, ["res://assets/vfx/w2_active/dagger_r02.png", "res://assets/vfx/w2_active/dagger.png"])


func _dagger_raster_test_hit() -> Dictionary:
	var row := _raster_test_hit()
	row["action_def_id"] = &"w2_dagger_active"
	row["origin_family_id"] = &"dagger"
	row["tick"] = 8
	return row


func _raster_test_hit() -> Dictionary:
	return {"typed": true, "type": SimEvent.ATTACK_HIT, "event_id": 1, "attempt_id": 1,
		"character_id": &"char_1", "generation": 1, "actor_id": 1, "target_id": 2, "tick": 12,
		"actor_position": Vector2.ZERO, "target_position": Vector2(12.0, 0.0),
		"action_instance_id": 2, "action_def_id": &"w1_sword_active", "origin_family_id": &"sword",
		"delivery_kind": ActionDef.MELEE, "applied_damage": 50, "impact_index": 0}
