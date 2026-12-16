extends GutTest
## C07/R01/R03/R04: both channels use existing HP/death authority.
## These are damage primitive tests, not scheduler/delivery qualification.

func _profile() -> ClassStatProfile:
	var base := StatBlock.create(300, 132, 32)
	base.magic_atk = 100
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	return ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())


func _actor(id: int, generation: int = 1) -> ActorCombatState:
	var rows: Array[TypedStatContribution] = []
	var diag := ValidationResult.new()
	var state := ActorCombatState.create_v101(ActorRef.create(generation, id), _profile(), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(state)
	return state


func _request(source: ActorCombatState, target: ActorCombatState, channel: StringName, coefficient: int = 10000) -> DamageRequest:
	return DamageRequest.create_v101(source.actor(), target.actor(), source.final_stats(), channel, coefficient)


func test_physical_and_magic_use_corresponding_defense() -> void:
	var attacker := _actor(1)
	var target := _actor(2)
	var physical := target.apply_damage(_request(attacker, target, DamageRequest.PHYSICAL))
	assert_true(physical.accepted)
	assert_eq(physical.damage, 100)
	assert_eq(physical.applied, 100)
	var magic := target.apply_damage(_request(attacker, target, DamageRequest.MAGIC))
	assert_true(magic.accepted)
	assert_eq(magic.damage, 85)
	assert_eq(target.hp(), 115)


func test_coefficient_and_floor_and_zero_attack() -> void:
	var attacker := _actor(1)
	var target := _actor(2)
	assert_eq(target.apply_damage(_request(attacker, target, DamageRequest.PHYSICAL, 15000)).damage, 166)
	var snapshot := attacker.final_stats()
	snapshot.magic_atk = 1
	assert_eq(target.apply_damage(DamageRequest.create_v101(attacker.actor(), target.actor(), snapshot, DamageRequest.MAGIC, 15000)).damage, 1)
	snapshot.magic_atk = 0
	assert_eq(target.apply_damage(DamageRequest.create_v101(attacker.actor(), target.actor(), snapshot, DamageRequest.MAGIC, 10000)).damage, 1)
	assert_eq(DamageFormula.compute(101, 15, 15000), 136)


func test_source_snapshot_and_current_target_defense() -> void:
	var attacker := _actor(1)
	var target := _actor(2)
	var snapshot := attacker.final_stats()
	var request := DamageRequest.create_v101(attacker.actor(), target.actor(), snapshot, DamageRequest.MAGIC, 10000)
	snapshot.magic_atk = 999
	var source_rows: Array[TypedStatContribution] = [TypedStatContribution.create(&"source", &"magic_atk", &"flat", 40)]
	var target_rows: Array[TypedStatContribution] = [TypedStatContribution.create(&"target", &"magic_def", &"flat", 10)]
	assert_true(attacker.change_stat_inputs_v101(1, source_rows).accepted)
	assert_true(target.change_stat_inputs_v101(1, target_rows).accepted)
	assert_eq(target.apply_damage(request).damage, 75)


func test_invalid_request_rejected_without_hp_mutation() -> void:
	var attacker := _actor(1)
	var target := _actor(2)
	var invalid: Array[DamageRequest] = [
		_request(attacker, target, &"unknown"),
		_request(attacker, target, DamageRequest.PHYSICAL, 0),
		_request(attacker, target, DamageRequest.PHYSICAL, 1000001),
		DamageRequest.create_v101(attacker.actor(), target.actor(), null, DamageRequest.MAGIC, 10000),
		_request(_actor(1, 2), target, DamageRequest.MAGIC),
		_request(attacker, _actor(3), DamageRequest.PHYSICAL),
	]
	var bad := _request(attacker, target, DamageRequest.PHYSICAL)
	bad.target = null
	invalid.append(bad)
	bad = _request(attacker, target, DamageRequest.PHYSICAL)
	bad.attack = 1000001
	invalid.append(bad)
	for request: DamageRequest in invalid:
		var hit := target.apply_damage(request)
		assert_false(hit.accepted)
		assert_false(hit.diagnostics.is_valid())
		assert_eq(target.hp(), 300)


func test_typed_damage_rejects_legacy_target_and_legacy_still_works() -> void:
	var attacker := _actor(1)
	var legacy_rows: Array[StatContribution] = []
	var diag := ValidationResult.new()
	var target := ActorCombatState.create(ActorRef.create(1, 2), _profile(), 1, legacy_rows, diag)
	assert_not_null(target)
	var denied := target.apply_damage(_request(attacker, target, DamageRequest.MAGIC))
	assert_false(denied.accepted)
	assert_true(denied.diagnostics.has_code(ActorCombatState.CODE_STAT_CONTRACT_MISMATCH))
	assert_eq(target.hp(), 300)
	assert_eq(target.apply_damage(DamageRequest.create(attacker.actor(), target.actor(), 132)).damage, 100)


func test_simultaneous_eligible_impacts_and_death_once() -> void:
	var a := _actor(1)
	var b := _actor(2)
	var to_a := _request(b, a, DamageRequest.MAGIC, 50000)
	var to_b := _request(a, b, DamageRequest.PHYSICAL, 50000)
	assert_true(b.apply_damage(to_b).killed)
	assert_true(a.apply_damage(to_a).killed, "Already eligible source may die before its impact is applied.")
	var extra := b.apply_damage(to_b)
	assert_true(extra.accepted)
	assert_eq(extra.applied, 0)
	assert_false(extra.killed)
	var states: Array[ActorCombatState] = [b, a]
	var events := ActorCombatState.resolve_deaths(states, 130, 1)
	assert_eq(events.size(), 2)
	assert_eq(events[0].actor.actor_id, 1)
	assert_eq(events[1].actor.actor_id, 2)
	assert_false(b.apply_damage(to_b).accepted)
	assert_eq(ActorCombatState.resolve_deaths(states, 131, 3).size(), 0)


func test_action_timing_quantizes_independent_speed_and_cdr() -> void:
	assert_eq(ActionTiming.duration_ticks(18, 15000), 12)
	assert_eq(ActionTiming.duration_ticks(12, 15000), 8)
	assert_eq(ActionTiming.duration_ticks(1, 20000), 1)
	assert_eq(ActionTiming.duration_ticks(0, 10000), 0)
	assert_eq(ActionTiming.duration_ticks(18, 5000), 36)
	assert_eq(ActionTiming.cooldown_ticks(60, 2000), 48)
	assert_eq(ActionTiming.cooldown_ticks(1, 5000), 1)
	assert_eq(ActionTiming.cooldown_ticks(0, 0), 0)


func test_action_timing_rejects_invalid_bounds() -> void:
	assert_eq(ActionTiming.duration_ticks(12, 0), -1)
	assert_eq(ActionTiming.duration_ticks(12, 20001), -1)
	assert_eq(ActionTiming.duration_ticks(-1, 10000), -1)
	assert_eq(ActionTiming.duration_ticks(1000001, 10000), -1)
	assert_eq(ActionTiming.cooldown_ticks(60, -1), -1)
	assert_eq(ActionTiming.cooldown_ticks(60, 5001), -1)
	assert_eq(ActionTiming.cooldown_ticks(-1, 0), -1)

func test_legacy_damage_rejects_typed_target_without_hp_or_death_mutation() -> void:
	var attacker := _actor(1)
	var target := _actor(2)
	for attack: int in [132, 1000]:
		var denied := target.apply_damage(DamageRequest.create(attacker.actor(), target.actor(), attack))
		assert_false(denied.accepted)
		assert_true(denied.diagnostics.has_code(ActorCombatState.CODE_STAT_CONTRACT_MISMATCH))
		assert_eq(denied.applied, 0)
		assert_false(denied.killed)
		assert_eq(target.hp(), 300)
		assert_false(target.is_death_pending())
		assert_false(target.has_death_emitted())
	assert_true(target.apply_damage(_request(attacker, target, DamageRequest.PHYSICAL, 50000)).killed)
	var denied_pending := target.apply_damage(DamageRequest.create(attacker.actor(), target.actor(), 132))
	assert_false(denied_pending.accepted)
	assert_true(target.is_death_pending())
	assert_not_null(target.consume_death(130, 1))
	assert_null(target.consume_death(130, 2))
