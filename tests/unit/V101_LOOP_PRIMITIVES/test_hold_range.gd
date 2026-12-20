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
	assert_null(HoldRange.plan(1, actor, Vector2(600, 0), target, Vector2(590, 0),
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 600.0, 120.0))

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
