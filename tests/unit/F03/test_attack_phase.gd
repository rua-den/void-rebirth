extends GutTest
## F03-AC01/AC02: attack validation, delivery and cooldowns through F02 (D11-b phase 3, D15-a..d).

var _delivered: Dictionary = {}


func before_each() -> void:
	_delivered = {}


func _warrior(x: float = 0.0) -> Combatant:
	return F03Fixtures.combatant(&"warrior", Combatant.Team.PLAYER, 1, Vector2(x, 0))


func _grunt(id: int, x: float) -> Combatant:
	return F03Fixtures.combatant(&"grunt", Combatant.Team.ENEMY, id, Vector2(x, 0))


func _run(attacker: Combatant, target: Combatant, world: Dictionary, tick: int = 0) -> AttackPhaseResult:
	var attacks: Array[AttackIntent] = [AttackIntent.create(1, attacker.actor(), target.actor())]
	return AttackPhase.resolve(attacks, world, tick, _delivered)


func test_valid_attack_damages_through_f02_and_sets_cooldown() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 52.0)  # exactly on the inclusive boundary
	var result: AttackPhaseResult = _run(warrior, grunt, F03Fixtures.world([warrior, grunt]))
	assert_eq(result.rejections.size(), 0)
	assert_eq(result.hits.size(), 1)
	assert_eq(result.hits[0].damage, 18)
	assert_eq(grunt.state.hp(), 22)
	assert_eq(warrior.cooldown_ticks, 40)
	assert_eq(grunt.cooldown_ticks, 0)


func test_epsilon_boundary_and_just_out_of_reach() -> void:
	var warrior: Combatant = _warrior()
	var inside: Combatant = _grunt(2, 52.0005)
	assert_eq(_run(warrior, inside, F03Fixtures.world([warrior, inside])).hits.size(), 1)
	var warrior2: Combatant = _warrior()
	var outside: Combatant = _grunt(2, 52.002)
	var result: AttackPhaseResult = _run(warrior2, outside, F03Fixtures.world([warrior2, outside]))
	assert_eq(result.hits.size(), 0)
	assert_eq(result.rejections[0].code, IntentRejection.OUT_OF_REACH)
	assert_eq(outside.state.hp(), 40, "no damage")
	assert_eq(warrior2.cooldown_ticks, 0, "failed validation does not consume the cooldown (D15-c)")


func test_cooldown_rejection_has_no_side_effects() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 10.0)
	warrior.cooldown_ticks = 3
	var result: AttackPhaseResult = _run(warrior, grunt, F03Fixtures.world([warrior, grunt]))
	assert_eq(result.rejections[0].code, IntentRejection.ON_COOLDOWN)
	assert_eq(result.hits.size(), 0)
	assert_eq(grunt.state.hp(), 40)
	assert_eq(warrior.cooldown_ticks, 3, "cooldown unchanged, not reset")


func test_dead_target_at_phase_start_cannot_be_hit() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 10.0)
	grunt.state.apply_damage(DamageRequest.create(warrior.actor(), grunt.actor(), 100))
	assert_eq(grunt.state.hp(), 0)
	var result: AttackPhaseResult = _run(warrior, grunt, F03Fixtures.world([warrior, grunt]))
	assert_eq(result.rejections[0].code, IntentRejection.TARGET_DEAD)
	assert_eq(warrior.cooldown_ticks, 0)


func test_missing_stale_friendly_and_dead_attacker_rejected() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 10.0)
	var world: Dictionary = F03Fixtures.world([warrior, grunt])
	var missing: Array[AttackIntent] = [AttackIntent.create(1, warrior.actor(), ActorRef.create(1, 9))]
	assert_eq(AttackPhase.resolve(missing, world, 0, _delivered).rejections[0].code, IntentRejection.TARGET_MISSING)
	var stale: Array[AttackIntent] = [AttackIntent.create(2, warrior.actor(), ActorRef.create(2, 2))]
	assert_eq(AttackPhase.resolve(stale, world, 0, _delivered).rejections[0].code, IntentRejection.TARGET_STALE)
	var ally: Combatant = F03Fixtures.combatant(&"mage", Combatant.Team.PLAYER, 3, Vector2(5, 0))
	world[3] = ally
	var friendly: Array[AttackIntent] = [AttackIntent.create(3, warrior.actor(), ally.actor())]
	assert_eq(AttackPhase.resolve(friendly, world, 0, _delivered).rejections[0].code, IntentRejection.TARGET_FRIENDLY)
	var stale_attacker: Array[AttackIntent] = [AttackIntent.create(4, ActorRef.create(2, 1), grunt.actor())]
	assert_eq(AttackPhase.resolve(stale_attacker, world, 0, _delivered).rejections[0].code, IntentRejection.GENERATION_MISMATCH)
	assert_eq(grunt.state.hp(), 40)
	assert_eq(warrior.cooldown_ticks, 0)


func test_simultaneous_mutual_kill() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 20.0)
	F03Fixtures.set_hp(warrior, 1)
	F03Fixtures.set_hp(grunt, 1)
	var attacks: Array[AttackIntent] = [
		AttackIntent.create(1, warrior.actor(), grunt.actor()),
		AttackIntent.create(1, grunt.actor(), warrior.actor()),
	]
	var result: AttackPhaseResult = AttackPhase.resolve(attacks, F03Fixtures.world([warrior, grunt]), 5, _delivered)
	assert_eq(result.hits.size(), 2)
	assert_true(result.hits[0].killed)
	assert_true(result.hits[1].killed)
	assert_eq(warrior.state.hp(), 0)
	assert_eq(grunt.state.hp(), 0)


func test_two_attackers_one_target_both_hit_simultaneously() -> void:
	var warrior: Combatant = _warrior()
	var mage: Combatant = F03Fixtures.combatant(&"mage", Combatant.Team.PLAYER, 3, Vector2(100, 0))
	var grunt: Combatant = _grunt(2, 20.0)
	F03Fixtures.set_hp(grunt, 10)
	var attacks: Array[AttackIntent] = [
		AttackIntent.create(1, warrior.actor(), grunt.actor()),
		AttackIntent.create(1, mage.actor(), grunt.actor()),
	]
	var result: AttackPhaseResult = AttackPhase.resolve(attacks, F03Fixtures.world([warrior, grunt, mage]), 0, _delivered)
	assert_eq(result.hits.size(), 2, "both validated against phase-start liveness")
	assert_eq(result.hits[1].applied, 0, "second hit lands on 0 HP and applies nothing")
	assert_eq(grunt.state.hp(), 0)


func test_repeated_delivery_in_same_tick_cannot_duplicate_a_hit() -> void:
	var warrior: Combatant = _warrior()
	var grunt: Combatant = _grunt(2, 10.0)
	var world: Dictionary = F03Fixtures.world([warrior, grunt])
	assert_eq(_run(warrior, grunt, world, 7).hits.size(), 1)
	warrior.cooldown_ticks = 0  # even with a forced-ready cooldown the same hit key is refused
	var repeat: AttackPhaseResult = _run(warrior, grunt, world, 7)
	assert_eq(repeat.hits.size(), 0)
	assert_eq(repeat.rejections[0].code, IntentRejection.DUPLICATE_INTENT)
	assert_eq(grunt.state.hp(), 22)


func test_attack_uses_attacker_attack_and_target_defense() -> void:
	var mage: Combatant = F03Fixtures.combatant(&"mage", Combatant.Team.PLAYER, 1, Vector2.ZERO)
	var brute: Combatant = F03Fixtures.combatant(&"brute", Combatant.Team.ENEMY, 2, Vector2(300, 0))
	var result: AttackPhaseResult = _run(mage, brute, F03Fixtures.world([mage, brute]))
	assert_eq(result.hits[0].damage, 32, "34 attack - 2 defense")
	assert_eq(brute.state.hp(), 108)
	assert_eq(mage.cooldown_ticks, 75)
