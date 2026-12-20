extends GutTest
## P1-WP03b N1: detached geometry, deterministic target ordering and filtering.

func _candidate(id: int, position: Vector2, team: int = 2, alive: bool = true, generation: int = 7) -> Dictionary:
	return {"actor": ActorRef.create(generation, id), "position": position, "team": team, "alive": alive}

func test_circle_and_ring_boundaries_are_inclusive() -> void:
	var circle := ImpactShape.circle(Vector2.ZERO, 10.0)
	assert_true(circle.contains(Vector2(10.0, 0.0)))
	assert_false(circle.contains(Vector2(10.1, 0.0)))
	var ring := ImpactShape.ring(Vector2.ZERO, 5.0, 10.0)
	assert_false(ring.contains(Vector2(4.9, 0.0)))
	assert_true(ring.contains(Vector2(5.0, 0.0)))
	assert_true(ring.contains(Vector2(10.0, 0.0)))

func test_cone_and_line_use_facing_and_edges() -> void:
	var cone := ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 10.0, 90.0)
	assert_true(cone.contains(Vector2(10.0, 0.0)))
	assert_true(cone.contains(Vector2(7.0, 7.0)))
	assert_false(cone.contains(Vector2(0.0, 10.0)))
	var line := ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 10.0, 4.0)
	assert_true(line.contains(Vector2(10.0, 2.0)))
	assert_false(line.contains(Vector2(10.1, 0.0)))
	assert_false(line.contains(Vector2(-1.0, 0.0)))

func test_selection_filters_live_hostile_current_generation_and_orders_stably() -> void:
	var shape := ImpactShape.circle(Vector2.ZERO, 20.0)
	var candidates := [
		_candidate(9, Vector2(5, 0)), _candidate(3, Vector2(-5, 0)), _candidate(2, Vector2(5, 0)),
		_candidate(1, Vector2(1, 0), 1), _candidate(4, Vector2(2, 0), 2, false),
		_candidate(5, Vector2(3, 0), 2, true, 6), {"actor": ActorRef.create(7, 6), "position": Vector2(INF, 0), "team": 2, "alive": true}
	]
	var selected := shape.select_targets(candidates, 1, 2, 7)
	assert_eq(selected.size(), 2)
	assert_eq(selected[0].actor_id, 2)
	assert_eq(selected[1].actor_id, 3)
	assert_eq(shape.select_targets(candidates, 1, 0, 7).size(), 0)
