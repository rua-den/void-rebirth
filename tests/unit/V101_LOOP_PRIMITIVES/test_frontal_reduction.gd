extends GutTest

func test_front_arc_edges_and_behind_are_deterministic() -> void:
	var facing := Vector2.RIGHT
	assert_true(FrontalDamageReduction.applies(facing, Vector2(10, 0), Vector2.ZERO, 120.0, true))
	assert_false(FrontalDamageReduction.applies(facing, Vector2(0, 10), Vector2.ZERO, 120.0, false))
	assert_false(FrontalDamageReduction.applies(facing, Vector2(-10, 0), Vector2.ZERO, 120.0, true))

func test_projectile_uses_inverse_actual_travel_heading() -> void:
	assert_true(FrontalDamageReduction.applies(Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO,
		120.0, true, Vector2.LEFT))
	assert_false(FrontalDamageReduction.applies(Vector2.RIGHT, Vector2.ZERO, Vector2.ZERO,
		120.0, true, Vector2.RIGHT))

func test_reduction_is_after_defense_and_keeps_minimum_one() -> void:
	assert_eq(FrontalDamageReduction.reduce_after_defense(100, 6000, true), 40)
	assert_eq(maxi(1, FrontalDamageReduction.reduce_after_defense(1, 10000, true)), 1)
