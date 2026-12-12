extends GutTest
## F02-AC01/AC02/AC03: damage resolution and one-time death. Fixture numbers are not balance.

const NO_CONTRIBUTIONS: Array[StatContribution] = []


func _state(id: StringName, level: int, generation: int, actor_id: int) -> ActorCombatState:
	var diag := ValidationResult.new()
	var state: ActorCombatState = ActorCombatState.create(
		ActorRef.create(generation, actor_id), FixtureStatTables.profile(id), level, NO_CONTRIBUTIONS, diag
	)
	assert_true(diag.is_valid(), diag.summary())
	return state


func _hit(state: ActorCombatState, attack: int, source_id: int = 99) -> DamageResult:
	return state.apply_damage(DamageRequest.create(ActorRef.create(state.actor().generation, source_id), state.actor(), attack))


func test_formula_exact_fixtures() -> void:
	assert_eq(DamageFormula.compute(18, 0), 18)
	assert_eq(DamageFormula.compute(18, 2), 16)
	assert_eq(DamageFormula.compute(34, 4), 30)
	assert_eq(DamageFormula.compute(5, 2), 3)
	assert_eq(DamageFormula.compute(5, 5), 1, "equal attack and defense still deals 1")
	assert_eq(DamageFormula.compute(5, 40), 1, "minimum damage is 1")


func test_damage_uses_target_defense_and_reduces_hp() -> void:
	var brute: ActorCombatState = _state(&"brute", 1, 1, 2)
	var result: DamageResult = _hit(brute, 18)
	assert_true(result.accepted)
	assert_eq(result.damage, 16)
	assert_eq(result.applied, 16)
	assert_eq(result.hp_before, 140)
	assert_eq(result.hp_after, 124)
	assert_eq(brute.hp(), 124)
	assert_false(result.killed)
	assert_false(brute.is_death_pending())


func test_exact_lethal_gives_zero_hp_and_one_death() -> void:
	var grunt: ActorCombatState = _state(&"grunt", 1, 1, 2)  # 40 HP, defense 0
	assert_false(_hit(grunt, 39).killed)
	assert_eq(grunt.hp(), 1)
	var lethal: DamageResult = _hit(grunt, 1)
	assert_true(lethal.killed)
	assert_eq(grunt.hp(), 0)
	assert_eq(lethal.applied, 1)
	assert_true(grunt.is_death_pending())
	var event: DeathEvent = grunt.consume_death(7, 1)
	assert_not_null(event)
	assert_eq(event.type, &"actor_died")
	assert_eq(event.tick, 7)
	assert_eq(event.event_id, 1)
	assert_eq(event.attempt_id, 1)
	assert_true(event.actor.equals(ActorRef.create(1, 2)))
	assert_null(grunt.consume_death(7, 2), "second consume returns nothing")
	assert_false(grunt.is_alive())


func test_overkill_floors_hp_at_zero() -> void:
	var swarmer: ActorCombatState = _state(&"swarmer", 1, 1, 3)  # 20 HP
	var result: DamageResult = _hit(swarmer, 500)
	assert_true(result.killed)
	assert_eq(result.damage, 500)
	assert_eq(result.applied, 20, "applied is bounded by remaining HP")
	assert_eq(swarmer.hp(), 0)


func test_later_damage_cannot_reemit_death() -> void:
	var swarmer: ActorCombatState = _state(&"swarmer", 1, 1, 3)
	_hit(swarmer, 500)
	var dead_list: Array[ActorCombatState] = [swarmer]
	assert_eq(ActorCombatState.resolve_deaths(dead_list, 1, 1).size(), 1)
	var late: DamageResult = _hit(swarmer, 500)
	assert_false(late.accepted)
	assert_true(late.diagnostics.has_issue(ActorCombatState.CODE_TARGET_DEAD, "target"))
	assert_eq(swarmer.hp(), 0)
	assert_eq(ActorCombatState.resolve_deaths(dead_list, 2, 2).size(), 0)
	assert_null(swarmer.consume_death(2, 2))


func test_same_tick_extra_hits_after_lethal_do_not_kill_twice() -> void:
	var grunt: ActorCombatState = _state(&"grunt", 1, 1, 2)
	var first: DamageResult = _hit(grunt, 100, 10)
	var second: DamageResult = _hit(grunt, 100, 11)
	assert_true(first.killed)
	assert_true(second.accepted, "simultaneous hit in the same tick is applied (D11-b phase 3)")
	assert_eq(second.applied, 0)
	assert_false(second.killed)
	var states: Array[ActorCombatState] = [grunt]
	assert_eq(ActorCombatState.resolve_deaths(states, 5, 1).size(), 1)


func test_invalid_requests_rejected_without_mutation() -> void:
	var warrior: ActorCombatState = _state(&"warrior", 1, 1, 1)
	var before: int = warrior.hp()
	var source: ActorRef = ActorRef.create(1, 9)
	var cases: Array[Dictionary] = [
		{"req": DamageRequest.create(source, warrior.actor(), 0), "code": ValidationResult.CODE_NOT_POSITIVE, "field": "attack"},
		{"req": DamageRequest.create(source, warrior.actor(), -5), "code": ValidationResult.CODE_NOT_POSITIVE, "field": "attack"},
		{"req": DamageRequest.create(ActorRef.none(), warrior.actor(), 5), "code": ValidationResult.CODE_NOT_POSITIVE, "field": "source.actor_id"},
		{"req": DamageRequest.create(source, ActorRef.none(), 5), "code": ValidationResult.CODE_NOT_POSITIVE, "field": "target.actor_id"},
		{"req": DamageRequest.create(source, ActorRef.create(-1, 1), 5), "code": ValidationResult.CODE_NEGATIVE, "field": "target.generation"},
		{"req": DamageRequest.create(source, ActorRef.create(1, 2), 5), "code": ActorCombatState.CODE_TARGET_MISMATCH, "field": "target"},
		{"req": DamageRequest.create(source, ActorRef.create(2, 1), 5), "code": ActorCombatState.CODE_TARGET_MISMATCH, "field": "target"},
	]
	for case: Dictionary in cases:
		var result: DamageResult = warrior.apply_damage(case["req"])
		assert_false(result.accepted, "%s" % case["field"])
		assert_true(result.diagnostics.has_issue(case["code"], case["field"]), result.diagnostics.summary())
		assert_eq(warrior.hp(), before, "no partial mutation")
		assert_eq(result.applied, 0)
		assert_false(warrior.is_death_pending())
	var null_result: DamageResult = warrior.apply_damage(null)
	assert_false(null_result.accepted)
	assert_eq(warrior.hp(), before)


func test_hp_stays_within_range_and_enemy_count_alone_never_kills() -> void:
	var warrior: ActorCombatState = _state(&"warrior", 1, 1, 1)  # 220 HP, defense 2
	# Ten living enemies issue no damage requests, so nothing reduces HP by count alone.
	assert_eq(warrior.hp(), 220)
	assert_true(warrior.is_alive())
	for i: int in 200:
		_hit(warrior, 5, 2)  # 3 damage each, 600 total >> 220
		assert_true(warrior.hp() >= 0 and warrior.hp() <= warrior.max_hp())
	assert_eq(warrior.hp(), 0)


func test_zero_and_max_hp_boundaries() -> void:
	var warrior: ActorCombatState = _state(&"warrior", 1, 1, 1)
	assert_eq(warrior.hp(), warrior.max_hp(), "spawns at max HP")
	assert_true(warrior.to_snapshot(&"w", &"char_a", Vector2.ZERO, 150.0).validate().is_valid())
	_hit(warrior, 100000)
	assert_eq(warrior.hp(), 0)
	assert_true(warrior.to_snapshot(&"w", &"char_a", Vector2.ZERO, 150.0).validate().is_valid(), "HP 0 is a valid snapshot")


func test_generation_reuse_is_a_distinct_actor() -> void:
	var gen1: ActorCombatState = _state(&"grunt", 1, 1, 2)
	var gen2: ActorCombatState = _state(&"grunt", 1, 2, 2)
	_hit(gen1, 100)
	var states: Array[ActorCombatState] = [gen1, gen2]
	assert_eq(ActorCombatState.resolve_deaths(states, 1, 1).size(), 1)
	assert_true(gen2.is_alive(), "same actor number in a new generation is not affected")
	var stale: DamageResult = gen2.apply_damage(DamageRequest.create(ActorRef.create(1, 5), ActorRef.create(1, 2), 100))
	assert_false(stale.accepted, "request aimed at the old generation is rejected")
	assert_eq(gen2.hp(), 40)
	_hit(gen2, 100)
	var again: Array[DeathEvent] = ActorCombatState.resolve_deaths(states, 2, 2)
	assert_eq(again.size(), 1, "the new generation dies once on its own")
	assert_eq(again[0].attempt_id, 2)


func test_simultaneous_deaths_resolve_in_ascending_actor_id() -> void:
	var c: ActorCombatState = _state(&"grunt", 1, 1, 7)
	var a: ActorCombatState = _state(&"grunt", 1, 1, 3)
	var b: ActorCombatState = _state(&"swarmer", 1, 1, 5)
	var alive: ActorCombatState = _state(&"brute", 1, 1, 4)
	var player: ActorCombatState = _state(&"warrior", 1, 1, 1)
	for state: ActorCombatState in [c, a, b, player]:
		_hit(state, 10000)
	var states: Array[ActorCombatState] = [c, alive, a, b, player]
	var events: Array[DeathEvent] = ActorCombatState.resolve_deaths(states, 12, 40)
	var ids: Array[int] = []
	var event_ids: Array[int] = []
	for event: DeathEvent in events:
		ids.append(event.actor.actor_id)
		event_ids.append(event.event_id)
		assert_eq(event.tick, 12)
	assert_eq(ids, [1, 3, 5, 7] as Array[int])
	assert_eq(event_ids, [40, 41, 42, 43] as Array[int])
	assert_true(alive.is_alive())
	assert_eq(ActorCombatState.resolve_deaths(states, 13, 44).size(), 0, "no re-emission")


func test_mutual_kill_in_one_tick_kills_both_once() -> void:
	var player: ActorCombatState = _state(&"warrior", 1, 1, 1)
	var enemy: ActorCombatState = _state(&"grunt", 1, 1, 2)
	# Both hits are computed from stats frozen at phase start, then applied.
	var player_attack: int = player.final_stats().attack
	var enemy_attack: int = enemy.final_stats().attack
	_hit(player, 10000, 2)
	_hit(enemy, 10000, 1)
	assert_eq(player_attack, 18)
	assert_eq(enemy_attack, 8)
	var states: Array[ActorCombatState] = [enemy, player]
	var events: Array[DeathEvent] = ActorCombatState.resolve_deaths(states, 3, 1)
	assert_eq(events.size(), 2)
	assert_eq(events[0].actor.actor_id, 1)
	assert_eq(events[1].actor.actor_id, 2)


func test_creation_rejects_invalid_inputs() -> void:
	var diag := ValidationResult.new()
	assert_null(ActorCombatState.create(ActorRef.none(), FixtureStatTables.profile(&"grunt"), 1, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NOT_POSITIVE, "actor.actor_id"))
	diag = ValidationResult.new()
	assert_null(ActorCombatState.create(null, FixtureStatTables.profile(&"grunt"), 1, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_code(ValidationResult.CODE_NULL_VALUE))
	diag = ValidationResult.new()
	assert_null(ActorCombatState.create(ActorRef.create(1, 1), FixtureStatTables.profile(&"grunt"), 0, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "level"))


func test_resolution_is_deterministic() -> void:
	var first: Array[int] = _run_sequence()
	var second: Array[int] = _run_sequence()
	assert_eq(first, second)
	assert_eq(first, [200, 182, 164, 146, 128] as Array[int])


func _run_sequence() -> Array[int]:
	var warrior: ActorCombatState = _state(&"warrior", 1, 1, 1)
	var trace: Array[int] = []
	for attack: int in [22, 20, 20, 20, 20]:  # 20 vs defense 2 -> 18 each (22 -> 20)
		_hit(warrior, attack, 2)
		trace.append(warrior.hp())
	return trace
