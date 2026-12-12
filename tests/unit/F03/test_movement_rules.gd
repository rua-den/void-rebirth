extends GutTest
## F03-AC02: movement bounds, no overshoot, clamp and same-phase independence (D15-d/e/f).

const PHASE_START := Vector2.ZERO


func test_step_is_speed_over_sixty() -> void:
	var moved: Vector2 = MovementRules.step_toward(Vector2.ZERO, Vector2(100, 0), 150.0, 0.0)
	assert_almost_eq(moved.x, 2.5, 0.000001)
	assert_almost_eq(moved.y, 0.0, 0.000001)


func test_never_overshoots_stop_distance() -> void:
	var moved: Vector2 = MovementRules.step_toward(Vector2.ZERO, Vector2(53, 0), 150.0, 52.0)
	assert_almost_eq(moved.x, 1.0, 0.000001, "only distance - reach is covered")
	var arrived: Vector2 = MovementRules.step_toward(moved, Vector2(53, 0), 150.0, 52.0)
	assert_almost_eq(arrived.x, 1.0, 0.000001, "already in reach: no movement")


func test_no_movement_within_stop_distance_plus_epsilon() -> void:
	assert_eq(MovementRules.step_toward(Vector2.ZERO, Vector2(52.0, 0), 150.0, 52.0), Vector2.ZERO)
	assert_eq(MovementRules.step_toward(Vector2.ZERO, Vector2(52.0005, 0), 150.0, 52.0), Vector2.ZERO)
	assert_ne(MovementRules.step_toward(Vector2.ZERO, Vector2(52.01, 0), 150.0, 52.0), Vector2.ZERO)


func test_overlap_is_free_and_zero_distance_is_safe() -> void:
	assert_eq(MovementRules.step_toward(Vector2(5, 5), Vector2(5, 5), 150.0, 0.0), Vector2(5, 5))


func test_disc_clamp_scales_to_radius() -> void:
	assert_eq(MovementRules.clamp_to_disc(Vector2(300, 0), 220.0), Vector2(220, 0))
	assert_eq(MovementRules.clamp_to_disc(Vector2(100, 100), 220.0), Vector2(100, 100))
	var diagonal: Vector2 = MovementRules.clamp_to_disc(Vector2(300, 400), 220.0)
	assert_almost_eq(diagonal.length(), 220.0, 0.0001)
	assert_almost_eq(diagonal.x / diagonal.y, 0.75, 0.0001)


func test_recovery_toward_center_stops_at_boundary() -> void:
	var moved: Vector2 = MovementRules.step_toward(Vector2(11, 0), Vector2.ZERO, 150.0, 10.0)
	assert_almost_eq(moved.x, 10.0, 0.000001)
	assert_eq(MovementRules.step_toward(Vector2(10, 0), Vector2.ZERO, 150.0, 10.0), Vector2(10, 0))


func test_phase_uses_phase_start_positions_independent_of_order() -> void:
	var warrior: Combatant = F03Fixtures.combatant(&"warrior", Combatant.Team.PLAYER, 1, Vector2(0, 0))
	var grunt: Combatant = F03Fixtures.combatant(&"grunt", Combatant.Team.ENEMY, 2, Vector2(0, 100))
	var other: Combatant = F03Fixtures.combatant(&"grunt", Combatant.Team.ENEMY, 3, Vector2(100, 0))
	var world: Dictionary = F03Fixtures.world([warrior, grunt, other])
	var moves: Array[MoveIntent] = [
		MoveIntent.toward_target(1, warrior.actor(), other.actor()),
		MoveIntent.toward_target(1, grunt.actor(), warrior.actor()),
	]
	var rejections: Array[IntentRejection] = MovementPhase.apply(moves, world)
	assert_eq(rejections.size(), 0)
	assert_almost_eq(warrior.position.x, 2.5, 0.000001)
	assert_eq(grunt.position.x, 0.0, "grunt aims at the warrior's phase-start position, not its new one")
	assert_almost_eq(grunt.position.y, 99.0, 0.000001)


func test_phase_applies_patrol_clamp_after_move() -> void:
	var warrior: Combatant = F03Fixtures.combatant(&"warrior", Combatant.Team.PLAYER, 1, Vector2(219.0, 0))
	var grunt: Combatant = F03Fixtures.combatant(&"grunt", Combatant.Team.ENEMY, 2, Vector2(280, 0))
	var moves: Array[MoveIntent] = [MoveIntent.toward_target(1, warrior.actor(), grunt.actor(), 220.0)]
	MovementPhase.apply(moves, F03Fixtures.world([warrior, grunt]))
	assert_almost_eq(warrior.position.x, 220.0, 0.000001, "2.5 step clamped to the patrol disc")


func test_phase_rejects_unknown_dead_and_stale_without_moving() -> void:
	var warrior: Combatant = F03Fixtures.combatant(&"warrior", Combatant.Team.PLAYER, 1, Vector2.ZERO)
	var grunt: Combatant = F03Fixtures.combatant(&"grunt", Combatant.Team.ENEMY, 2, Vector2(100, 0))
	F03Fixtures.set_hp(grunt, 1)
	grunt.state.apply_damage(DamageRequest.create(warrior.actor(), grunt.actor(), 5))
	var world: Dictionary = F03Fixtures.world([warrior, grunt])
	var moves: Array[MoveIntent] = [
		MoveIntent.toward_target(1, warrior.actor(), grunt.actor()),
	]
	var rejections: Array[IntentRejection] = MovementPhase.apply(moves, world)
	assert_eq(rejections[0].code, IntentRejection.TARGET_DEAD)
	assert_eq(warrior.position, Vector2.ZERO)
	var stale: Array[MoveIntent] = [MoveIntent.toward_target(2, warrior.actor(), ActorRef.create(2, 2))]
	assert_eq(MovementPhase.apply(stale, world)[0].code, IntentRejection.TARGET_STALE)
	var unknown: Array[MoveIntent] = [MoveIntent.toward_point(3, ActorRef.create(1, 9), Vector2.ZERO, 0.0)]
	assert_eq(MovementPhase.apply(unknown, world)[0].code, IntentRejection.UNKNOWN_ACTOR)


func test_move_intent_payload_validation() -> void:
	var good: MoveIntent = MoveIntent.toward_point(1, ActorRef.create(1, 1), Vector2(1, 1), 5.0, 220.0)
	assert_true(good.validate().is_valid())
	var bad_point: MoveIntent = MoveIntent.toward_point(1, ActorRef.create(1, 1), Vector2(NAN, 0), 5.0)
	assert_true(bad_point.validate().has_code(ValidationResult.CODE_NOT_FINITE))
	var bad_stop: MoveIntent = MoveIntent.toward_point(1, ActorRef.create(1, 1), Vector2.ZERO, -1.0)
	assert_true(bad_stop.validate().has_code(ValidationResult.CODE_NEGATIVE))
	var no_target: MoveIntent = MoveIntent.toward_target(1, ActorRef.create(1, 1), ActorRef.none())
	assert_true(no_target.validate().has_code(ValidationResult.CODE_NULL_VALUE))
