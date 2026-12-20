extends GutTest

func test_front_arc_edges_and_behind_are_deterministic() -> void:
	var facing := Vector2.RIGHT
	var edge := Vector2(0.5, sqrt(3.0) * 0.5) * 10.0
	assert_true(FrontalDamageReduction.applies(facing, edge, Vector2.ZERO, 120.0, true))
	assert_false(FrontalDamageReduction.applies(facing, edge, Vector2.ZERO, 120.0, false))
	var other_edge := Vector2(edge.x, -edge.y)
	assert_true(FrontalDamageReduction.applies(facing, other_edge, Vector2.ZERO, 120.0, true))
	assert_false(FrontalDamageReduction.applies(facing, other_edge, Vector2.ZERO, 120.0, false))
	assert_false(FrontalDamageReduction.applies(facing, Vector2(-10, 0), Vector2.ZERO, 120.0, true))

func test_projectile_uses_inverse_actual_travel_heading() -> void:
	assert_true(FrontalDamageReduction.applies(Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO,
		120.0, true, Vector2.LEFT))
	assert_false(FrontalDamageReduction.applies(Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO,
		120.0, true, Vector2.RIGHT))

func test_reduction_is_after_defense_and_keeps_minimum_one() -> void:
	assert_eq(FrontalDamageReduction.reduce_after_defense(100, 6000, true), 40)
	assert_eq(DamageFormula.compute(33, 32, StatRegistry.BPS, 6000, true), 1)
	assert_eq(DamageFormula.compute(100, 15, StatRegistry.BPS, 6000, false), 85)
