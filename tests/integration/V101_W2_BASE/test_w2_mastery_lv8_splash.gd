extends GutTest
## Actual typed host, authored Base actions, synthetic and explicit combat stats.
## No profile, loot or Runtime injection. Final case covers real presentation routing.

const Trace = preload("res://game/presentation/telemetry/playtest_projectile_trace.gd")
const HERO: StringName = &"char_1"
const GENERATION: int = 5
const ATTEMPT: int = 41


func _host() -> SimulationHost:
	var diag := ValidationResult.new()
	var host := SimulationHost.new()
	assert_true(host.start(GENERATION, diag, ATTEMPT, HERO, true), diag.summary())
	return host


func _primary(family: StringName, level: int, diag: ValidationResult) -> EffectivePrimarySnapshot:
	var earned := AttributeAllocation.earned_for(level, &"base")
	var allocation := AttributeAllocation.restore(level, &"base", earned,
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, earned, diag)
	var result := V101W2BaseWeaponContent.resolve_equipped_passive(family, allocation, diag)
	assert_not_null(result, diag.summary())
	return result.primary_snapshot()


func _player(family: StringName, mastery: int, level: int = 8, position: Vector2 = Vector2.ZERO,
		hp: int = 220, attack: int = 22) -> ActorSpawn:
	var diag := ValidationResult.new()
	var spawn := ActorSpawn.new()
	spawn.profile = V101W1BattleContent.base_profile()
	spawn.profile.base.max_hp = hp
	spawn.profile.base.physical_atk = attack
	spawn.profile.base.magic_atk = attack
	spawn.level = level
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = HERO
	spawn.position = position
	spawn.radius = 1.0
	spawn.action_definitions = V101W2PlaytestPolicy.actions_for_family(family, diag)
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	spawn.effective_primary = _primary(family, level, diag)
	spawn.w2_mastery = W2MasteryCombatStamp.create(family, mastery) if mastery >= 0 else null
	assert_true(diag.is_valid(), diag.summary())
	return spawn


func _enemy(position: Vector2, hp: int = 100, physical_def: int = 0, magic_def: int = 0) -> ActorSpawn:
	var spawn := V101W1BattleContent.enemy_spawn(&"grunt", position, 1)
	spawn.position = position
	spawn.radius = 1.0
	spawn.profile.base.max_hp = hp
	spawn.profile.base.physical_def = physical_def
	spawn.profile.base.magic_def = magic_def
	return spawn


func _admit(host: SimulationHost, spawn: ActorSpawn) -> ActorRef:
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(actor)
	return actor


func _attack(host: SimulationHost, source: ActorRef, target: ActorRef, id: StringName,
		sequence: int = 1) -> void:
	assert_eq(host.submit_attack(AttackIntent.create(sequence, source, target, id)), &"")


func _advance(host: SimulationHost, events: Array[SimEvent], count: int) -> void:
	for i: int in count:
		var frame := host.step()
		assert_true(frame.ran)
		events.append_array(frame.events)


func _of(events: Array[SimEvent], kind: StringName) -> Array:
	return events.filter(func(event: SimEvent) -> bool: return event.type == kind)


func _splash(events: Array[SimEvent]) -> Array:
	return events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT and event.mastery_secondary)


func _rebind(host: SimulationHost, actor: ActorRef, family: StringName, mastery: int, ticket: int,
		level: int = 8) -> void:
	var diag := ValidationResult.new()
	var actions := V101W2PlaytestPolicy.actions_for_family(family, diag)
	var state := host.actor_state(actor)
	var primary := _primary(family, level, diag)
	var stamp := W2MasteryCombatStamp.create(family, mastery)
	var done := [false]
	var callback := func() -> void:
		var prep := host.prepare_weapon_rebind(actor, actions, actions[0].action_id, false,
			primary, state.final_stats(), stamp)
		assert_not_null(prep, "Test uses the real claimed rebind boundary.")
		if prep == null:
			return
		assert_true(state.change_stat_inputs_v101(level, [], primary, stamp).accepted)
		done[0] = host.commit_weapon_rebind(actor, prep)
	assert_eq(host.queue_boundary_action(actor, ticket, callback), &"")
	host.step()
	assert_true(done[0])
	assert_true(state.wears_mastery_family(family))


func test_real_sword_hit_uses_p22_then_floor_80_percent_and_its_own_defense_at_exact_radius() -> void:
	var host := _host()
	var sword := _player(&"sword", 8)
	var player := _admit(host, sword)
	var victim := _admit(host, _enemy(Vector2(24, 0), 3, 0))
	var first_at_48 := _admit(host, _enemy(Vector2(24, 48), 100, 5))
	var equal_later_id := _admit(host, _enemy(Vector2(24, -48), 100, 0))
	var beyond := _admit(host, _enemy(Vector2(24, 48.1), 100, 0))
	var friendly := _admit(host, _player(&"sword", -1, 8, Vector2(24, 6)))
	var events: Array[SimEvent] = []
	_attack(host, player, victim, sword.normal_action_id)
	_advance(host, events, 45)
	var hits := _of(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 2)
	assert_eq(_of(events, SimEvent.ACTION_STARTED).size(), 1)
	assert_eq(_of(events, SimEvent.PROJECTILE_RELEASED).size(), 0)
	if hits.size() == 2:
		var hit: SimEvent = hits[0]
		var spill: SimEvent = hits[1]
		assert_true(hit.other_actor.equals(victim))
		assert_eq([hit.amount, hit.applied_damage], [22, 3])
		assert_true(hit.killed)
		assert_true(spill.other_actor.equals(first_at_48))
		assert_eq([spill.amount, spill.applied_damage], [12, 12])
		assert_true(spill.typed)
		assert_true(spill.mastery_secondary)
		assert_eq(spill.action_sequence, hit.action_sequence)
		assert_eq(spill.origin_family_id, &"sword")
		assert_eq(spill.tick, hit.tick)
		assert_eq(spill.event_id, hit.event_id + 1)
	assert_eq(host.actor_state(first_at_48).hp(), 88)
	assert_eq(host.actor_state(equal_later_id).hp(), 100)
	assert_eq(host.actor_state(beyond).hp(), 100)
	assert_eq(host.actor_state(friendly).hp(), 220)
	assert_eq(_of(events, SimEvent.ACTOR_DIED).size(), 1)
	host.stop()


func test_double_ko_has_two_ordered_deaths_and_never_chains_to_the_third_victim() -> void:
	var host := _host()
	var sword := _player(&"sword", 8)
	var player := _admit(host, sword)
	var victim := _admit(host, _enemy(Vector2(24, 0), 10))
	var second := _admit(host, _enemy(Vector2(24, 28), 10))
	var third := _admit(host, _enemy(Vector2(24, 56), 10))
	_attack(host, player, victim, sword.normal_action_id)
	var events: Array[SimEvent] = []
	_advance(host, events, 75)
	var hits := _of(events, SimEvent.ATTACK_HIT)
	var deaths := _of(events, SimEvent.ACTOR_DIED)
	assert_eq(hits.size(), 2)
	assert_eq(deaths.size(), 2)
	if hits.size() == 2 and deaths.size() == 2:
		assert_true(hits[0].killed and hits[1].killed)
		assert_true(deaths[0].actor.equals(victim))
		assert_true(deaths[1].actor.equals(second))
		assert_gt(deaths[0].event_id, hits[1].event_id)
		assert_eq(deaths[0].tick, hits[1].tick)
		assert_eq(deaths[1].tick, hits[1].tick)
	assert_eq(host.actor_state(third).hp(), 10)
	host.stop()


func test_active_and_no_stamp_and_level_seven_and_miss_never_splash() -> void:
	for mode: String in ["multi_active", "no_stamp", "level_seven", "miss"]:
		var host := _host()
		var first := _player(&"dagger" if mode == "multi_active" else &"sword",
			-1 if mode == "no_stamp" else (7 if mode == "level_seven" else 8))
		var player := _admit(host, first)
		var victim := _admit(host, _enemy(Vector2(24, 0), 400))
		var near := _admit(host, _enemy(Vector2(24, 8)))
		var events: Array[SimEvent] = []
		var action := first.action_definitions[1] if mode == "multi_active" else first.action_definitions[0]
		_attack(host, player, victim, action.action_id)
		if mode == "miss":
			_advance(host, events, 2)
			host.remove_actor(victim)
		_advance(host, events, 55)
		assert_eq(_splash(events).size(), 0, mode)
		assert_eq(_of(events, SimEvent.ATTACK_HIT).size(),
			3 if mode == "multi_active" else (0 if mode == "miss" else 1), mode)
		assert_eq(host.actor_state(near).hp(), 100, mode)
		host.stop()


func test_late_wand_uses_accepted_level_and_current_actual_family_only() -> void:
	for scenario: String in ["same", "mismatch", "qualified_back", "unqualified_back"]:
		var host := _host()
		var wand := _player(&"wand", 7 if scenario == "unqualified_back" else 8)
		var player := _admit(host, wand)
		var victim := _admit(host, _enemy(Vector2(276, 0), 100, 0, 0))
		var near := _admit(host, _enemy(Vector2(276, 35), 100, 68, 5))
		var events: Array[SimEvent] = []
		_attack(host, player, victim, wand.normal_action_id)
		_advance(host, events, 31)
		assert_eq(_of(events, SimEvent.PROJECTILE_RELEASED).size(), 1, scenario)
		assert_eq(_of(events, SimEvent.ATTACK_HIT).size(), 0, scenario)
		if scenario != "same":
			_rebind(host, player, &"sword", 8, 1)
		if scenario in ["qualified_back", "unqualified_back"]:
			_rebind(host, player, &"wand", 8, 2)
		_advance(host, events, 65)
		var hits := _of(events, SimEvent.ATTACK_HIT)
		assert_false(hits.is_empty(), scenario)
		if not hits.is_empty():
			assert_true(hits[0].other_actor.equals(victim))
			assert_eq(hits[0].origin_family_id, &"wand")
			assert_gt(hits[0].tick, hits[0].end_tick, scenario)
		var expected := scenario in ["same", "qualified_back"]
		assert_eq(_splash(events).size(), 1 if expected else 0, scenario)
		assert_eq(host.actor_state(near).hp(), 88 if expected else 100, scenario)
		host.stop()


func test_slingshot_first_contact_centers_on_the_actual_struck_hostile_not_the_aim() -> void:
	var host := _host()
	var sling := _player(&"slingshot", 8)
	var player := _admit(host, sling)
	var aimed := _admit(host, _enemy(Vector2(260, 0)))
	var body := _admit(host, _enemy(Vector2(165, 0)))
	var near_actual := _admit(host, _enemy(Vector2(165, 47)))
	var near_aim := _admit(host, _enemy(Vector2(260, 30)))
	_attack(host, player, aimed, sling.normal_action_id)
	var events: Array[SimEvent] = []
	_advance(host, events, 110)
	var hits := _of(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 2)
	if hits.size() == 2:
		assert_true(hits[0].other_actor.equals(body))
		assert_true(hits[1].other_actor.equals(near_actual))
		assert_true(hits[1].mastery_secondary)
		assert_eq(hits[0].amount, 20)
		assert_eq(hits[1].amount, 16)
		assert_true(hits[0].projectile_contact_point.is_finite())
		assert_false(hits[1].projectile_contact_point.is_finite())
	assert_eq(host.actor_state(aimed).hp(), 100)
	assert_eq(host.actor_state(near_aim).hp(), 100)
	host.stop()


func test_later_primary_kills_chosen_secondary_no_rerank_or_primary_reorder() -> void:
	var host := _host()
	var sword := _player(&"sword", 8)
	var player := _admit(host, sword)
	var other := _admit(host, _player(&"sword", -1, 8, Vector2(0, 8)))
	var victim := _admit(host, _enemy(Vector2(24, 0)))
	var chosen := _admit(host, _enemy(Vector2(24, 10), 3))
	var would_be_backup := _admit(host, _enemy(Vector2(24, 31)))
	_attack(host, player, victim, sword.normal_action_id)
	_attack(host, other, chosen, sword.normal_action_id)
	var events: Array[SimEvent] = []
	_advance(host, events, 45)
	var hits := _of(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 2)
	if hits.size() == 2:
		assert_true(hits[0].actor.equals(player))
		assert_true(hits[0].other_actor.equals(victim))
		assert_true(hits[1].actor.equals(other))
		assert_true(hits[1].other_actor.equals(chosen))
		assert_eq(hits[1].applied_damage, 3)
	assert_eq(_splash(events).size(), 0)
	assert_eq(host.actor_state(would_be_backup).hp(), 100)
	host.stop()


func test_concurrent_later_primary_ko_preserves_already_accepted_secondary_and_death_order() -> void:
	var host := _host()
	var sword := _player(&"sword", 8, 8, Vector2.ZERO, 5)
	var player := _admit(host, sword)
	var victim := _admit(host, _enemy(Vector2(24, 0), 100))
	var secondary := _admit(host, _enemy(Vector2(24, 7), 12))
	var enemy := _enemy(Vector2(-15, 0), 100)
	enemy.profile.base.physical_atk = 80
	enemy.action_definitions[0].windup_ticks = 12
	enemy.action_definitions[0].recovery_ticks = 18
	var other := _admit(host, enemy)
	_attack(host, player, victim, sword.normal_action_id)
	_attack(host, other, player, enemy.normal_action_id)
	var events: Array[SimEvent] = []
	_advance(host, events, 45)
	var hits := _of(events, SimEvent.ATTACK_HIT)
	var deaths := _of(events, SimEvent.ACTOR_DIED)
	assert_eq(hits.size(), 3)
	assert_eq(deaths.size(), 2)
	if hits.size() == 3 and deaths.size() == 2:
		assert_true(hits[1].other_actor.equals(player) and hits[1].killed)
		assert_true(hits[2].mastery_secondary and hits[2].other_actor.equals(secondary))
		assert_eq(deaths[0].tick, hits[2].tick)
		assert_gt(deaths[0].event_id, hits[2].event_id)
		assert_true(deaths[0].actor.equals(player))
		assert_true(deaths[1].actor.equals(secondary))
	host.stop()


func test_invalid_or_mismatched_admission_and_partial_live_rebind_fail_without_changes() -> void:
	var host := _host()
	for invalid: String in ["beyond_level", "wrong_family", "wrong_character", "enemy", "missing_primary"]:
		var spawn := _player(&"sword", 8)
		match invalid:
			"beyond_level": spawn.w2_mastery = W2MasteryCombatStamp.create(&"sword", 9)
			"wrong_family": spawn.w2_mastery = W2MasteryCombatStamp.create(&"wand", 8)
			"wrong_character": spawn.character_id = &"char_2"
			"enemy": spawn.team = Combatant.Team.ENEMY
			"missing_primary": spawn.effective_primary = null
		var bad := ValidationResult.new()
		assert_null(host.register_actor(spawn, bad), invalid)
		assert_false(bad.is_valid(), invalid)
	var valid := _player(&"sword", 8)
	var guy := _admit(host, valid)
	assert_eq(guy.actor_id, 1)
	var state := host.actor_state(guy)
	var before := state.final_stats()
	var expected := state.mastery_combat_stamp()
	assert_true(expected.equals(valid.w2_mastery))
	assert_false(state.preview_stat_inputs_v101(8, [], valid.effective_primary).accepted)
	assert_false(state.change_stat_inputs_v101(8, [], valid.effective_primary).accepted)
	var wrong := W2MasteryCombatStamp.create(&"sword", 9)
	assert_false(state.change_stat_inputs_v101(8, [], valid.effective_primary, wrong).accepted)
	var callback := func() -> void:
		assert_null(host.prepare_weapon_rebind(guy, valid.action_definitions, valid.normal_action_id,
			true, valid.effective_primary, before))
	assert_eq(host.queue_boundary_action(guy, 1, callback), &"")
	host.step()
	assert_true(state.final_stats().equals(before))
	assert_true(state.mastery_combat_stamp().equals(expected))
	host.stop()


func test_only_outside_radius_or_zero_applied_primary_never_gets_a_secondary() -> void:
	for mode: String in ["outside_radius", "zero_applied"]:
		var host := _host()
		var sword := _player(&"sword", 8)
		var early: ActorRef = null
		if mode == "zero_applied":
			early = _admit(host, _player(&"sword", -1))
		var player := _admit(host, sword)
		var victim := _admit(host, _enemy(Vector2(24, 0), 3))
		var other := _admit(host, _enemy(Vector2(24, 48.01 if mode == "outside_radius" else 10.0)))
		if early != null:
			_attack(host, early, victim, sword.normal_action_id)
		_attack(host, player, victim, sword.normal_action_id)
		var events: Array[SimEvent] = []
		_advance(host, events, 40)
		var hits := _of(events, SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 1 if early == null else 2, mode)
		if not hits.is_empty():
			var final: SimEvent = hits.back()
			assert_true(final.actor.equals(player))
			assert_eq(final.applied_damage, 3 if early == null else 0, mode)
		assert_eq(host.actor_state(other).hp(), 100, mode)
		assert_eq(_splash(events).size(), 0, mode)
		host.stop()


func test_real_projectile_normal_projects_only_one_flight_terminal_and_distinct_secondary_feedback() -> void:
	for family: StringName in [&"wand", &"slingshot"]:
		var host := _host()
		var spawn := _player(family, 8)
		var player := _admit(host, spawn)
		var primary := _admit(host, _enemy(Vector2(165, 0)))
		var nearby_center := Vector2(165, 35)
		var nearby := _admit(host, _enemy(nearby_center))
		var aimed := primary if family == &"wand" else _admit(host, _enemy(Vector2(260, 0)))
		var projector := CombatVisualProjection.new()
		projector.prime(host.snapshot())
		var trace_rows: Array[Dictionary] = []
		var trace := Trace.new(trace_rows.append)
		trace.observe_model({"v101": true, "app_state": "RUNNING", "generation": GENERATION,
			"attempt_id": ATTEMPT, "weapon_family": String(family), "player": {"actor_id": player.actor_id}})
		var fx := FxLayer.new()
		fx.bind_player(player.actor_id, &"mage" if family == &"wand" else &"warrior")
		fx.set_scope(GENERATION, HERO, ATTEMPT)
		var audio := AudioDirector.new()
		audio.bind_player(player.actor_id, &"mage" if family == &"wand" else &"warrior")
		audio.set_scope(GENERATION, HERO, ATTEMPT)
		var hit_rows: Array[Dictionary] = []
		var order: Array[StringName] = []
		_attack(host, player, aimed, spawn.normal_action_id)
		for i: int in 110:
			var step := host.step()
			var rows := projector.prepare(step, false, host.snapshot())
			trace.observe_events(rows)
			fx.apply_events(rows)
			audio.apply_events(rows)
			for row: Dictionary in rows:
				order.append(row.type)
				if row.type == SimEvent.ATTACK_HIT:
					hit_rows.append(row)
		trace.clear(&"test_cleanup")
		assert_eq(order, [SimEvent.ACTION_STARTED, SimEvent.PROJECTILE_RELEASED,
			SimEvent.ATTACK_HIT, SimEvent.ATTACK_HIT], String(family))
		assert_eq(hit_rows.size(), 2)
		if hit_rows.size() == 2:
			var direct := hit_rows[0]
			var secondary := hit_rows[1]
			assert_eq(direct.target_id, primary.actor_id)
			assert_eq(direct.delivery_kind, ActionDef.PROJECTILE)
			assert_eq(direct.impact_index, 0)
			assert_false(direct.has("mastery_secondary"))
			assert_eq(secondary.target_id, nearby.actor_id)
			assert_eq(secondary.target_position, nearby_center)
			assert_eq(secondary.target_position_source, &"resolved_mastery_secondary")
			assert_eq(secondary.delivery_kind, ActionDef.INSTANT)
			assert_eq(secondary.phase, &"impact")
			assert_true(secondary.mastery_secondary)
			assert_eq(secondary.action_instance_id, direct.action_instance_id)
			assert_eq(secondary.tick, direct.tick)
			assert_gt(secondary.applied_damage, 0)
			for key: String in ["impact_index", "trajectory", "release_tick", "projectile_contact_point"]:
				assert_false(secondary.has(key), "No second flight field: " + key)
		assert_eq(trace_rows.size(), 2, "Exactly one real launch and one real terminal.")
		if trace_rows.size() == 2:
			assert_eq(trace_rows[0].event, &"launch")
			assert_eq(trace_rows[0].target_id, aimed.actor_id)
			assert_eq(trace_rows[1].event, &"impact")
			assert_eq(trace_rows[1].target_id, primary.actor_id)
			assert_eq(trace_rows[0].flight_sequence, trace_rows[1].flight_sequence)
		assert_eq(fx.count_kind(FxEffect.Kind.CAST), 1)
		assert_eq(fx.count_kind(FxEffect.Kind.BOLT), 0)
		assert_eq(fx.count_kind(FxEffect.Kind.SLASH), 0)
		var flash_victims: Array[int] = []
		for effect: Dictionary in fx.live_effects():
			if effect.kind == FxEffect.Kind.HIT_FLASH:
				flash_victims.append(int(effect.actor_id))
		assert_eq(flash_victims, [primary.actor_id, nearby.actor_id])
		var cues: Array[StringName] = []
		for req: Dictionary in audio.recent_requests():
			cues.append(req.cue)
		assert_eq(cues, [&"mage_bolt" if family == &"wand" else &"slingshot", &"hit_soft"])
		audio.free()
		fx.free()
		host.stop()
