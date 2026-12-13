extends GutTest
## F03-AC01/AC02/AC05 (+AC03 explicit stepping): the host run with explicit step() and no scene
## tree, D11-b order, intent acceptance, lifecycle and generation invalidation.

var _host := SimulationHost.new()
var _diag := ValidationResult.new()


func before_each() -> void:
	_host = SimulationHost.new()
	_diag = ValidationResult.new()
	assert_true(_host.start(1, _diag), _diag.summary())


func after_each() -> void:
	_host.stop()  # drops lambda subscriptions that would otherwise form a reference cycle


func _add(profile_id: StringName, team: Combatant.Team, position: Vector2) -> ActorRef:
	var ref: ActorRef = _host.register_actor(ActorSpawn.from_fixture(profile_id, team, position), _diag)
	assert_not_null(ref, _diag.summary())
	return ref


func _warrior_and_grunt(grunt_x: float) -> Array[ActorRef]:
	var warrior: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var grunt: ActorRef = _add(&"grunt", Combatant.Team.ENEMY, Vector2(grunt_x, 0))
	return [warrior, grunt]


func _hp(ref: ActorRef) -> int:
	var entry: CombatantSnapshot = _host.snapshot().find(ref)
	return -1 if entry == null else entry.actor.hp


func test_unrestricted_target_stays_sticky_until_the_target_dies() -> void:
	var enemy := _add(&"grunt", Combatant.Team.ENEMY, Vector2.ZERO)
	var original := _add(&"warrior", Combatant.Team.PLAYER, Vector2(20, 0))
	var policy := TargetPolicy.any()
	assert_true(_host.acquire_target(enemy, policy).equals(original))
	var closer := _add(&"mage", Combatant.Team.PLAYER, Vector2(5, 0))
	assert_true(_host.acquire_target(enemy, policy).equals(original))
	_host.actor_state(original)._hp = 0
	assert_true(_host.acquire_target(enemy, policy).equals(closer))


func test_lifecycle_and_generation_rules() -> void:
	var fresh := SimulationHost.new()
	assert_false(fresh.is_running())
	var result: StepResult = fresh.step()
	assert_false(result.ran, "stepping a stopped host does nothing")
	var diag := ValidationResult.new()
	assert_false(fresh.start(-1, diag))
	assert_true(fresh.start(3, diag))
	assert_false(fresh.start(3, diag), "generation must strictly increase")
	assert_false(fresh.start(2, diag))
	assert_true(fresh.is_running())
	assert_eq(fresh.generation(), 3)
	fresh.stop()
	assert_false(fresh.is_running())
	assert_false(fresh.step().ran)


func test_register_assigns_ascending_ids_and_validates() -> void:
	var first: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var second: ActorRef = _add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	assert_true(first.equals(ActorRef.create(1, 1)))
	assert_true(second.equals(ActorRef.create(1, 2)))
	var bad := ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2.ZERO)
	bad.attack_interval_ticks = 0
	bad.radius = -1.0
	var diag := ValidationResult.new()
	assert_null(_host.register_actor(bad, diag))
	assert_true(diag.has_code(ValidationResult.CODE_NOT_POSITIVE))
	assert_true(diag.has_code(ValidationResult.CODE_NEGATIVE))
	assert_eq(_host.snapshot().actors.size(), 2, "no partial registration")
	assert_null(ActorSpawn.from_fixture(&"unknown", Combatant.Team.ENEMY, Vector2.ZERO))
	_host.stop()
	assert_null(_host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2.ZERO), diag))


func test_attack_cadence_cooldown_and_death_through_f02() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(52.0)
	var hit_ticks: Array[int] = []
	var event_lines: PackedStringArray = PackedStringArray()
	var sequence: int = 1
	for index: int in 81:
		assert_eq(_host.submit_attack(AttackIntent.create(sequence, pair[0], pair[1])), &"", "tick %d" % index)
		sequence += 1
		var result: StepResult = _host.step()
		for event: SimEvent in result.events:
			event_lines.append(F03Fixtures.event_line(event))
			if event.type == SimEvent.ATTACK_HIT:
				hit_ticks.append(event.tick)
		if index in [1, 39]:
			assert_eq(result.rejections.size(), 1)
			assert_eq(result.rejections[0].code, IntentRejection.ON_COOLDOWN)
	assert_eq(hit_ticks, [0, 40, 80], "one attack per attack_interval_ticks, first on the first tick in reach")
	assert_eq(
		event_lines,
		PackedStringArray(["1:0:attack_hit:1/1>1/2:18", "2:40:attack_hit:1/1>1/2:18", "3:80:attack_hit:1/1>1/2:18", "4:80:actor_died:1/2>0/0:0"])
	)
	assert_eq(_hp(pair[1]), -1, "dead actor removed from the simulation")
	assert_eq(_host.submit_attack(AttackIntent.create(500, pair[0], pair[1])), IntentRejection.TARGET_MISSING)


func test_out_of_range_attack_is_rejected_without_side_effects() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(52.002)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], pair[1])), &"")
	var result: StepResult = _host.step()
	assert_eq(result.rejections[0].code, IntentRejection.OUT_OF_REACH)
	assert_eq(result.events.size(), 0)
	assert_eq(_hp(pair[1]), 40)
	assert_eq(_host.snapshot().find(pair[0]).cooldown_ticks, 0)


func test_move_then_attack_validated_against_post_movement_positions() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(54.0)
	assert_eq(_host.submit_move(MoveIntent.toward_target(1, pair[0], pair[1])), &"")
	assert_eq(_host.submit_attack(AttackIntent.create(2, pair[0], pair[1])), &"")
	var result: StepResult = _host.step()
	assert_eq(result.rejections.size(), 0)
	assert_eq(result.events.size(), 1, "moved into reach in phase 2, attacked in phase 3 of the same tick")
	assert_almost_eq(_host.snapshot().find(pair[0]).actor.position.x, 2.0, 0.000001)


func test_target_removed_between_intent_and_resolution() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], pair[1])), &"")
	assert_true(_host.remove_actor(pair[1]))
	var result: StepResult = _host.step()
	assert_eq(result.events.size(), 0)
	assert_eq(result.rejections[0].code, IntentRejection.TARGET_MISSING)
	assert_eq(_host.snapshot().find(pair[0]).cooldown_ticks, 0, "no cooldown consumed")


func test_target_killed_by_other_attacker_same_tick_still_one_death() -> void:
	var warrior: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var mage: ActorRef = _add(&"mage", Combatant.Team.PLAYER, Vector2(100, 0))
	var grunt: ActorRef = _add(&"grunt", Combatant.Team.ENEMY, Vector2(20, 0))
	# 18 + 34 >= 40 HP: simultaneous hits; both are delivered, one death event.
	_host.submit_attack(AttackIntent.create(1, warrior, grunt))
	_host.submit_attack(AttackIntent.create(1, mage, grunt))
	var result: StepResult = _host.step()
	var types: Array[StringName] = []
	for event: SimEvent in result.events:
		types.append(event.type)
	assert_eq(types, [SimEvent.ATTACK_HIT, SimEvent.ATTACK_HIT, SimEvent.ACTOR_DIED])
	assert_eq(result.events[2].event_id, 3)


func test_mutual_kill_events_in_ascending_actor_order() -> void:
	var a: ActorRef = _host.register_actor(F03Fixtures.glass_spawn(Combatant.Team.PLAYER, Vector2.ZERO), _diag)
	var b: ActorRef = _host.register_actor(F03Fixtures.glass_spawn(Combatant.Team.ENEMY, Vector2(30, 0)), _diag)
	_host.submit_attack(AttackIntent.create(1, b, a))
	_host.submit_attack(AttackIntent.create(1, a, b))
	var result: StepResult = _host.step()
	var lines: PackedStringArray = PackedStringArray()
	for event: SimEvent in result.events:
		lines.append(F03Fixtures.event_line(event))
	assert_eq(
		lines,
		PackedStringArray(["1:0:attack_hit:1/1>1/2:10", "2:0:attack_hit:1/2>1/1:10", "3:0:actor_died:1/1>0/0:0", "4:0:actor_died:1/2>0/0:0"])
	)
	assert_eq(_host.snapshot().actors.size(), 0)


func test_invalid_intents_do_not_mutate_the_simulation() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	var before: String = F03Fixtures.fingerprint(_host.snapshot())
	var cast := AttackIntent.create(1, pair[0], pair[1])
	cast.header.kind = IntentHeader.Kind.CAST
	assert_eq(_host.submit_attack(cast), IntentRejection.KIND_MISMATCH)
	assert_eq(_host.submit_attack(AttackIntent.create(1, ActorRef.create(1, 99), pair[1])), IntentRejection.UNKNOWN_ACTOR)
	assert_eq(_host.submit_attack(AttackIntent.create(1, ActorRef.create(2, 1), pair[1])), IntentRejection.GENERATION_MISMATCH)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], ActorRef.create(2, 2))), IntentRejection.TARGET_STALE)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], ActorRef.none())), IntentRejection.NO_TARGET)
	assert_eq(_host.submit_attack(AttackIntent.create(-1, pair[0], pair[1])), IntentRejection.INVALID_HEADER)
	assert_eq(_host.submit_move(MoveIntent.toward_point(1, pair[0], Vector2(NAN, 0), 0.0)), IntentRejection.INVALID_PAYLOAD)
	assert_eq(_host.submit_attack(null), IntentRejection.INVALID_HEADER)
	assert_eq(F03Fixtures.fingerprint(_host.snapshot()), before)
	var result: StepResult = _host.step()
	assert_eq(result.events.size(), 0, "nothing was queued by any rejected intent")
	assert_eq(result.rejections.size(), 0)


func test_duplicate_sequence_and_duplicate_kind_per_step_rejected() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	assert_eq(_host.submit_attack(AttackIntent.create(5, pair[0], pair[1])), &"")
	assert_eq(_host.submit_attack(AttackIntent.create(5, pair[0], pair[1])), IntentRejection.DUPLICATE_SEQUENCE)
	assert_eq(_host.submit_attack(AttackIntent.create(4, pair[0], pair[1])), IntentRejection.DUPLICATE_SEQUENCE)
	assert_eq(_host.submit_attack(AttackIntent.create(6, pair[0], pair[1])), IntentRejection.DUPLICATE_INTENT)
	var result: StepResult = _host.step()
	assert_eq(result.events.size(), 1, "exactly one hit despite repeated delivery")
	assert_eq(_hp(pair[1]), 22)


func test_friendly_target_rejected_at_resolution() -> void:
	var warrior: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var mage: ActorRef = _add(&"mage", Combatant.Team.PLAYER, Vector2(5, 0))
	assert_eq(_host.submit_attack(AttackIntent.create(1, warrior, mage)), &"")
	assert_eq(_host.step().rejections[0].code, IntentRejection.TARGET_FRIENDLY)
	assert_eq(_hp(mage), 180)


func test_stat_change_applies_in_phase_zero_before_damage() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	var contributions: Array[StatContribution] = [
		StatContribution.create(&"blade", StatBlock.create(0, 10, 0), StatBlock.new())
	]
	assert_eq(_host.queue_stat_change(pair[0], 1, contributions), &"")
	_host.submit_attack(AttackIntent.create(1, pair[0], pair[1]))
	var result: StepResult = _host.step()
	assert_eq(result.events[0].amount, 28, "equip in phase 0 affects that tick's damage (D15-i)")
	assert_eq(_host.queue_stat_change(ActorRef.create(9, 1), 1, contributions), IntentRejection.GENERATION_MISMATCH)


func test_ticks_and_event_ids_per_generation() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	assert_eq(_host.tick(), 0)
	_host.submit_attack(AttackIntent.create(1, pair[0], pair[1]))
	assert_eq(_host.step().tick, 0)
	assert_eq(_host.step().tick, 1)
	assert_eq(_host.tick(), 2)
	_host.stop()
	assert_true(_host.start(2, _diag))
	assert_eq(_host.tick(), 0)
	var a: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var b: ActorRef = _add(&"grunt", Combatant.Team.ENEMY, Vector2(10, 0))
	assert_true(a.equals(ActorRef.create(2, 1)))
	_host.submit_attack(AttackIntent.create(1, a, b))
	var event: SimEvent = _host.step().events[0]
	assert_eq(event.event_id, 1, "event ids restart per generation")
	assert_eq(event.attempt_id, 2)


func test_event_attempt_identity_can_differ_from_session_generation() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 47, &"player_mage"))
	var spawn: ActorSpawn = ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var diagnostics := ValidationResult.new()
	var actor: ActorRef = host.register_actor(spawn, diagnostics)
	assert_false(actor.is_none())
	var state: ActorCombatState = host.actor_state(actor)
	state.apply_damage(DamageRequest.create(actor, actor, state.hp() + state.final_stats().defense))
	var result: StepResult = host.step()
	assert_eq(result.generation, 1, "actor references stay scoped to the session generation")
	assert_eq(result.attempt_id, 47, "step output carries the persisted run attempt")
	assert_eq(result.character_id, &"player_mage", "step output carries the producing character identity")
	assert_eq(result.events.size(), 1)
	assert_eq(result.events[0].attempt_id, 47, "domain event entitlement identity uses the persisted run attempt")
	assert_eq(result.events[0].character_id, &"player_mage", "domain event is stamped with its producing character")
	assert_eq(result.events[0].actor.generation, 1, "event actor references retain session generation identity")
	host.stop()


func test_application_heal_and_combat_param_hooks_validate_and_clamp() -> void:
	var warrior: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var state: ActorCombatState = _host._find(warrior).state
	state.apply_damage(DamageRequest.create(warrior, warrior, 50))
	assert_eq(_host.heal_actor(warrior, 10), 10)
	assert_eq(_host.heal_actor(warrior, 10000), 38)
	assert_eq(_host.heal_actor(warrior, 1), 0, "clamped at max HP")
	assert_true(_host.set_actor_combat_params(warrior, 70.0, 50))
	var snapshot: CombatantSnapshot = _host.snapshot().find(warrior)
	assert_eq(snapshot.actor.move_speed_units_per_second, 70.0)
	assert_eq(snapshot.attack_interval_ticks, 50)
	assert_eq(_host.heal_actor(ActorRef.create(0, 1), 100), 0, "stale ref")
	assert_false(_host.set_actor_combat_params(warrior, -1.0, 0), "invalid parameters rejected")
	assert_false(_host.set_actor_combat_params(warrior, NAN, 1), "nonfinite speed rejected")


func test_stop_and_restart_invalidate_commands_targets_and_subscriptions() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	var calls: Array[int] = [0]
	_host.stepped.connect(func(_r: StepResult) -> void: calls[0] += 1)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], pair[1])), &"")
	_host.queue_stat_change(pair[0], 5, [])
	_host.stop()
	assert_eq(_host.submit_attack(AttackIntent.create(2, pair[0], pair[1])), IntentRejection.NOT_RUNNING)
	assert_eq(_host.stepped.get_connections().size(), 0, "subscriptions dropped")
	assert_true(_host.start(2, _diag))
	var a: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var b: ActorRef = _add(&"grunt", Combatant.Team.ENEMY, Vector2(10, 0))
	var result: StepResult = _host.step()
	assert_eq(result.events.size(), 0, "the delayed attack from the old generation never fires")
	assert_eq(result.rejections.size(), 0)
	assert_eq(calls[0], 0, "old subscriber never notified")
	assert_eq(_host.snapshot().actors.size(), 2)
	assert_eq(_host.submit_attack(AttackIntent.create(1, pair[0], pair[1])), IntentRejection.GENERATION_MISMATCH, "old refs are stale")
	assert_eq(_host.submit_attack(AttackIntent.create(1, a, pair[1])), IntentRejection.TARGET_STALE)
	assert_eq(_host.submit_attack(AttackIntent.create(1, a, b)), &"")
	assert_eq(_hp(b), 40)
	assert_eq(_host.snapshot().find(a).actor.hp, 220)
	assert_eq(_host.snapshot().find(a).actor.max_hp, 220, "old level-5 stat command never applied")


func test_stepped_signal_delivers_result_to_current_subscribers() -> void:
	var seen: Array[StepResult] = []
	_host.stepped.connect(func(r: StepResult) -> void: seen.append(r))
	_host.step()
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].generation, 1)


func test_failed_stat_change_reports_real_cause_and_mutates_nothing() -> void:
	var pair: Array[ActorRef] = _warrior_and_grunt(10.0)
	assert_eq(_host.queue_stat_change(pair[0], 0, []), &"")
	var result: StepResult = _host.step()
	assert_eq(result.rejections.size(), 1)
	assert_eq(result.rejections[0].code, IntentRejection.INVALID_PAYLOAD, "living actor is not reported dead")
	assert_true(result.rejections[0].diagnostics.has_code(ValidationResult.CODE_OUT_OF_RANGE))
	assert_eq(_host.snapshot().find(pair[0]).actor.max_hp, 220)
	assert_eq(_host.snapshot().find(pair[0]).actor.hp, 220)
	var negative: Array[StatContribution] = [StatContribution.create(&"bad", StatBlock.create(0, -5, 0), StatBlock.new())]
	_host.queue_stat_change(pair[0], 1, negative)
	var second: StepResult = _host.step()
	assert_eq(second.rejections[0].code, IntentRejection.INVALID_PAYLOAD)
	assert_true(second.rejections[0].diagnostics.has_code(ValidationResult.CODE_NEGATIVE))


func test_per_generation_bookkeeping_stays_bounded() -> void:
	var warrior: ActorRef = _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var sequence: int = 0
	var peak_keys: int = 0
	for round_index: int in 50:
		var victim: ActorRef = _host.register_actor(F03Fixtures.glass_spawn(Combatant.Team.ENEMY, Vector2(10, 0)), _diag)
		var removed: ActorRef = _add(&"swarmer", Combatant.Team.ENEMY, Vector2(10, 0))
		sequence += 1
		_host.submit_attack(AttackIntent.create(sequence, warrior, victim))
		_host.submit_attack(AttackIntent.create(1, removed, warrior))
		_host.step()  # victim dies (5 HP), both actors have recorded sequences
		_host.remove_actor(removed)
		for index: int in 40:
			_host.step()
			peak_keys = maxi(peak_keys, int(_host.bookkeeping_sizes()["delivered_hit_keys"]))
	var sizes: Dictionary = _host.bookkeeping_sizes()
	assert_eq(sizes["delivered_hit_keys"], 0)
	assert_eq(sizes["last_sequence"], 1, "only the living warrior is tracked; dead and removed actors are pruned")
	assert_eq(peak_keys, 0)
	assert_eq(sizes["pending"], 0)
