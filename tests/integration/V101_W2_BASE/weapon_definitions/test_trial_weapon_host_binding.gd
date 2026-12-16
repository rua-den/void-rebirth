extends GutTest
## Isolated typed host witness; does not install unfinished trial content in the live game.
const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const Fixture = preload("res://tests/unit/V101_W2_BASE/weapon_definitions/trial_weapon_fixture.gd")


func _fixture_host(family: StringName, distance: float) -> Dictionary:
	var diag := ValidationResult.new()
	var authored := Fixture.profile(family, diag)
	var host := SimulationHost.new()
	assert_true(host.start(1, diag, 5, &"char_1", true), diag.summary())
	if authored == null:
		fail_test(diag.summary())
		return {}
	var profile := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [authored.family_passive()])
	profile.action_definitions = authored.actions()
	profile.normal_action_id = Definitions.normal_id(family)
	var player := host.register_actor(profile, diag)
	var opponent := V101W1BattleContent.enemy_spawn(&"brute", Vector2(distance, 0), 1)
	opponent.profile.base.max_hp = 500
	var target := host.register_actor(opponent, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(player.is_none())
	assert_false(target.is_none())
	if player.is_none() or target.is_none():
		host.stop()
		return {}
	return {"host": host, "player": player, "target": target}


## Step a single authored action; replace no combat timing or HP in the host.
func _run_action(host: SimulationHost, player: ActorRef, target: ActorRef, family: StringName,
		action: ActionDef, sequence: int, request_id: StringName) -> void:
	var from_tick := host.tick()
	var projectile := action.delivery_kind == ActionDef.PROJECTILE
	var contact_delay := 17 if projectile else 0
	var expected_contact := from_tick + action.windup_ticks + contact_delay
	var state := host.actor_state(target)
	var previous_hp := state.hp()
	var formula := DamageFormula.compute(105, state.final_stats().physical_def, action.coefficient_bps)
	assert_eq(host.submit_attack(AttackIntent.create(sequence, player, target, request_id)), &"")
	var start_count := 0
	var release_count := 0
	var hit_count := 0
	while host.tick() <= expected_contact + 1:
		var step := host.step()
		for event: SimEvent in step.events:
			if event.type == SimEvent.ACTION_STARTED:
				start_count += 1
				assert_eq(event.tick, from_tick)
				assert_eq(event.action_def_id, action.action_id)
			elif event.type == SimEvent.PROJECTILE_RELEASED:
				release_count += 1
				assert_eq(event.tick, from_tick + action.windup_ticks)
				assert_eq(event.origin_family_id, family)
			elif event.type == SimEvent.ATTACK_HIT:
				hit_count += 1
				assert_eq(event.tick, expected_contact)
				assert_eq(event.action_def_id, action.action_id)
				assert_eq(event.origin_family_id, family)
				assert_eq(event.attempt_id, 5)
				assert_eq(event.applied_damage, formula)
			elif event.type == SimEvent.ACTION_MISSED:
				fail_test("Unexpected stationary fixture miss: " + String(event.miss_reason))
		if step.tick < expected_contact:
			assert_eq(state.hp(), previous_hp, "No HP change from cast start, pre-contact travel, or cosmetics.")
	assert_eq(start_count, 1)
	assert_eq(release_count, 1 if projectile else 0)
	assert_eq(hit_count, 1)
	assert_eq(state.hp(), previous_hp - formula)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)


func test_three_new_trial_profiles_bind_to_existing_host_without_runtime_registration() -> void:
	for family: StringName in Definitions.FAMILIES:
		var fixture := _fixture_host(family, 90.0 if family == &"slingshot" else 30.0)
		if fixture.is_empty():
			continue
		var host: SimulationHost = fixture.host
		var player: ActorRef = fixture.player
		var target: ActorRef = fixture.target
		assert_eq(host.actor_state(player).final_stats().physical_atk, 105, "Exactly one current passive contribution.")
		var invalid := &"w2_bow_active"
		assert_eq(host.submit_attack(AttackIntent.create(1, player, target, invalid)), IntentRejection.INVALID_PAYLOAD)
		_run_action(host, player, target, family, Fixture.normal(family), 2, &"")
		while host.tick() < 25:
			host.step()
		_run_action(host, player, target, family, Fixture.active(family), 3, Definitions.active_id(family))
		while host.tick() < 50:
			host.step()
		var hp := host.actor_state(target).hp()
		assert_eq(host.submit_attack(AttackIntent.create(4, player, target, Definitions.active_id(family))), &"")
		var cooldown := host.step()
		assert_true(cooldown.events.is_empty())
		assert_true(cooldown.rejections.any(func(probe: IntentRejection) -> bool:
			return probe.code == IntentRejection.ON_COOLDOWN or probe.diagnostics.has_code(IntentRejection.ON_COOLDOWN)))
		assert_eq(host.actor_state(target).hp(), hp)
		host.stop()


func test_trial_profiles_reject_outside_reach_before_spending_or_releasing() -> void:
	for family: StringName in Definitions.FAMILIES:
		var fixture := _fixture_host(family, 91.0 if family == &"slingshot" else 31.0)
		if fixture.is_empty():
			continue
		var host: SimulationHost = fixture.host
		var player: ActorRef = fixture.player
		var target: ActorRef = fixture.target
		assert_eq(host.submit_attack(AttackIntent.create(1, player, target)), &"")
		var failed := host.step()
		assert_true(failed.events.is_empty())
		assert_true(failed.rejections.any(func(probe: IntentRejection) -> bool:
			return probe.code == IntentRejection.OUT_OF_REACH or probe.diagnostics.has_code(IntentRejection.OUT_OF_REACH)))
		assert_eq(host.actor_state(target).hp(), 500)
		assert_eq(host.bookkeeping_sizes().typed_flights, 0)
		host.stop()
