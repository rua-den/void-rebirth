extends GutTest

func test_plan_keeps_preferred_band_and_is_bounded() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var move := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2.ZERO,
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 280.0, 120.0)
	assert_not_null(move)
	assert_true(move.validate().is_valid())
	assert_true(move.point.distance_to(Vector2.ZERO) >= 160.0)
	assert_true(move.point.distance_to(Vector2.ZERO) <= 200.0)
	assert_true(absf(move.point.x) <= 600.0 and absf(move.point.y) <= 330.0)

func test_plan_skips_when_already_in_band_or_no_legal_retreat() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	assert_null(HoldRange.plan(1, actor, Vector2(180, 0), target, Vector2.ZERO,
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 280.0, 120.0))
	var lateral := HoldRange.plan(1, actor, Vector2(600, 0), target, Vector2(590, 0),
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 1000.0, 120.0)
	assert_not_null(lateral)
	assert_lte(lateral.point.distance_to(Vector2(600, 0)), 2.0 + 0.0001)
	assert_true(lateral.point.y > 0.0)
	var tangent_leash := HoldRange.plan(1, actor, Vector2(600, 0), target, Vector2(590, 0),
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 600.0, 120.0)
	assert_not_null(tangent_leash)
	assert_lte(tangent_leash.point.distance_to(Vector2.ZERO), 600.0 + 0.0001)
	assert_lte(tangent_leash.point.distance_to(Vector2(600, 0)), 2.0 + 0.0001)

func test_plan_intersects_arena_and_off_arena_leash() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var move := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2(10, -5),
		6.0, 20.0, Vector2(10, 10), Vector2(11, 0), 1.1, 120.0)
	assert_not_null(move)
	assert_lte(absf(move.point.x), 10.0)
	assert_lte(absf(move.point.y), 10.0)
	assert_lte(move.point.distance_to(Vector2(11, 0)), 1.1 + 0.0001)

func test_plan_tangent_returns_actor_and_disjoint_leash_skips() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var tangent := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2(10, -5),
		6.0, 20.0, Vector2(10, 10), Vector2(11, 0), 1.0, 120.0)
	assert_null(tangent, "only the tangent actor point is legal, so no retreat is emitted")
	var disjoint := HoldRange.plan(1, actor, Vector2(0, 0), target, Vector2(0, -5),
		6.0, 20.0, Vector2(10, 10), Vector2(20, 0), 1.0, 120.0)
	assert_null(disjoint, "a leash wholly outside the arena has no legal destination")

func test_plan_coincident_target_is_deterministic_and_does_not_step_inward() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var first := HoldRange.plan(1, actor, Vector2.ZERO, target, Vector2.ZERO,
		6.0, 20.0, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
	var second := HoldRange.plan(1, actor, Vector2.ZERO, target, Vector2.ZERO,
		6.0, 20.0, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
	assert_not_null(first)
	assert_eq(first.point, second.point)
	assert_true(first.point.x > 0.0)

func test_zero_radius_leash_is_exact_even_for_sub_epsilon_band() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	assert_null(HoldRange.plan(1, actor, Vector2.ZERO, target, Vector2.ZERO,
		0.005, 0.009, Vector2(10, 10), Vector2.ZERO, 0.0, 120.0))

func test_plan_uses_exact_corner_edge_intersection_when_radial_path_is_blocked() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var move := HoldRange.plan(1, actor, Vector2(6, 9.5), target, Vector2(3.5, 7.5),
		160.0, 200.0, Vector2(10, 10), Vector2(-4, 8), sqrt(102.25), 55.0)
	assert_not_null(move)
	assert_true(move.point.distance_to(Vector2(6, 9.5)) <= 55.0 / float(CombatConstants.TICK_RATE) + 0.0001)
	assert_gt(move.point.distance_to(Vector2(3.5, 7.5)), Vector2(6, 9.5).distance_to(Vector2(3.5, 7.5)))
	assert_almost_eq(move.point.y, 10.0, 0.001)

func test_plan_uses_short_legal_edge_step_for_lower_wall_fixture() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var move := HoldRange.plan(1, actor, Vector2(5, -9.5), target, Vector2(0.5, -7.5),
		160.0, 200.0, Vector2(10, 10), Vector2(2, -11), sqrt(11.25), 55.0)
	assert_not_null(move)
	assert_true(move.point.distance_to(Vector2(5, -9.5)) <= 55.0 / float(CombatConstants.TICK_RATE) + 0.0001)
	assert_gt(move.point.distance_to(Vector2(0.5, -7.5)), Vector2(5, -9.5).distance_to(Vector2(0.5, -7.5)))
	assert_almost_eq(move.point.y, -10.0, 0.001)

func test_plan_accepts_strictly_better_sub_epsilon_separation() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var move := HoldRange.plan(1, actor, Vector2(600, 0), target, Vector2(450, 0),
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 1000.0, 30.0)
	assert_not_null(move)
	assert_gt(move.point.distance_to(Vector2(450, 0)), 150.0)
	assert_lte(move.point.distance_to(Vector2(600, 0)), 30.0 / float(CombatConstants.TICK_RATE) + 0.0001)

func test_plan_clips_to_reachable_band_at_wall_and_stabilizes_next_tick() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var position := Vector2(10, 0)
	var move := HoldRange.plan(1, actor, position, target, Vector2(9, 0),
		1.1, 1.2, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
	assert_not_null(move)
	var actual := MovementRules.step_toward(position, move.point, 120.0, 0.0)
	assert_true(actual.distance_to(Vector2(9, 0)) >= 1.1 - 0.0001)
	assert_true(actual.distance_to(Vector2(9, 0)) <= 1.2 + 0.0001)
	assert_lte(absf(actual.x), 10.0 + 0.0001)
	assert_lte(actual.distance_to(position), 2.0 + 0.0001)
	assert_null(HoldRange.plan(2, actor, actual, target, Vector2(9, 0),
		1.1, 1.2, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0))

func test_plan_wall_band_clipping_mirrors_and_handles_narrow_band() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	for side: float in [-1.0, 1.0]:
		var position := Vector2(side * 10.0, 0.0)
		var target_position := Vector2(side * 9.0, 0.0)
		var move := HoldRange.plan(1, actor, position, target, target_position,
			1.1, 1.1001, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
		assert_not_null(move)
		var actual := MovementRules.step_toward(position, move.point, 120.0, 0.0)
		assert_true(actual.distance_to(target_position) >= 1.1 - 0.0001)
		assert_true(actual.distance_to(target_position) <= 1.1001 + 0.0001)
		assert_gt(actual.y, 0.0)

func test_plan_uses_executable_wall_witness_when_first_crossing_is_below_stop_deadzone() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var position := Vector2(10, 0)
	var target_position := Vector2(9, 1)
	var move := HoldRange.plan(1, actor, position, target, target_position,
		1.4145, 1.4147, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
	assert_not_null(move)
	var actual := MovementRules.step_toward(position, move.point, 120.0, 0.0)
	assert_true(actual.distance_to(target_position) >= 1.4145 - 0.00001)
	assert_true(actual.distance_to(target_position) <= 1.4147 + 0.00001)
	assert_gt(actual.distance_to(position), CombatConstants.EPS)
	assert_lt(actual.distance_to(position), 0.01)
	assert_null(HoldRange.plan(2, actor, actual, target, target_position,
		1.4145, 1.4147, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0))

func test_plan_near_threshold_band_executes_and_no_valid_move_stays_idle() -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var near := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2(9, 1),
		1.41435, 1.41445, Vector2(10, 10), Vector2.ZERO, 100.0, 120.0)
	assert_not_null(near)
	var actual := MovementRules.step_toward(Vector2(10, 0), near.point, 120.0, 0.0)
	assert_true(actual.distance_to(Vector2(9, 1)) >= 1.41435 - 0.00001)
	assert_true(actual.distance_to(Vector2(9, 1)) <= 1.41445 + 0.00001)
	var blocked := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2(9, 1),
		1.4145, 1.4147, Vector2(10, 10), Vector2(10, 0), 0.0, 120.0)
	assert_null(blocked)

func _assert_executable_low_speed_move(label: String, position: Vector2, target_position: Vector2,
		band_min: float, band_max: float, speed: float, expect_in_band: bool) -> void:
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var extents := Vector2(10, 10)
	var before := position.distance_to(target_position)
	var move := HoldRange.plan(1, actor, position, target, target_position,
		band_min, band_max, extents, Vector2.ZERO, 100.0, speed)
	if move == null:
		assert_false(expect_in_band, "%s: expected an executable move" % label)
		return
	assert_true(move.validate().is_valid(), label)
	assert_true(move.point.is_finite(), label)
	assert_lte(absf(move.point.x), extents.x + 0.0001, label)
	assert_lte(absf(move.point.y), extents.y + 0.0001, label)
	# The command destination must be far enough that the executor actually moves.
	assert_gt(move.point.distance_to(position), CombatConstants.EPS, "%s: command within stop threshold" % label)
	var actual := MovementRules.step_toward(position, move.point, speed, move.stop_distance)
	assert_gt(actual.distance_to(position), 0.0, "%s: executor did not move" % label)
	assert_lte(actual.distance_to(position), speed / float(CombatConstants.TICK_RATE) + 0.000001, label)
	assert_lte(absf(actual.x), extents.x + 0.0001, label)
	assert_lte(absf(actual.y), extents.y + 0.0001, label)
	var after := actual.distance_to(target_position)
	if before < band_min:
		assert_gt(after, before, "%s: moved the wrong way" % label)
	else:
		assert_lt(after, before, "%s: moved the wrong way" % label)
	if expect_in_band:
		assert_true(after >= band_min - 0.0001 and after <= band_max + 0.0001,
			"%s: actual %.9f outside band" % [label, after])

func test_low_speed_tick_below_stop_threshold_still_moves_in_band() -> void:
	# N12 reproducer: one tick (0.0008) is below the 0.001 stop threshold, so the
	# command destination must be validated separately from the real step.
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	var position := Vector2(10, 0)
	var target_position := Vector2(9, 1)
	var move := HoldRange.plan(1, actor, position, target, target_position,
		1.41445, 1.41450, Vector2(10, 10), Vector2.ZERO, 100.0, 0.048)
	assert_not_null(move, "planner must not return a spurious no-move")
	if move == null:
		return
	assert_gt(move.point.distance_to(position), CombatConstants.EPS)
	var actual := MovementRules.step_toward(position, move.point, 0.048, move.stop_distance)
	assert_gt(actual.distance_to(position), 0.0)
	assert_lte(actual.distance_to(position), 0.048 / 60.0 + 0.000001)
	var after := actual.distance_to(target_position)
	assert_true(after >= 1.41445 - 0.0001 and after <= 1.41450 + 0.0001, "separation %.9f" % after)
	assert_null(HoldRange.plan(2, actor, actual, target, target_position,
		1.41445, 1.41450, Vector2(10, 10), Vector2.ZERO, 100.0, 0.048))

func test_low_speed_sweep_commands_are_executable_and_directional() -> void:
	var position := Vector2(10, 0)
	var target_position := Vector2(9, 1)
	# Reachable in one tick: the real step must land in the band.
	for speed: float in [0.048, 0.054, 0.06, 0.066]:
		for band: Array in [[1.41445, 1.41450], [1.41440, 1.41450], [1.41442, 1.41447]]:
			_assert_executable_low_speed_move("reachable speed=%s band=%s" % [speed, band],
				position, target_position, band[0], band[1], speed, true)
	# Band farther than one tick can reach: any emitted move must still be executable and
	# directional, and a null result is acceptable.
	for speed: float in [0.03, 0.048, 0.06, 0.066]:
		_assert_executable_low_speed_move("far speed=%s" % speed, position, target_position,
			1.4200, 1.4210, speed, false)
	# Outer retreat side: too far for the band, small step toward the target.
	for speed: float in [0.048, 0.06]:
		_assert_executable_low_speed_move("inward speed=%s" % speed, Vector2(1.4156, 0),
			Vector2.ZERO, 1.4144, 1.4148, speed, false)
