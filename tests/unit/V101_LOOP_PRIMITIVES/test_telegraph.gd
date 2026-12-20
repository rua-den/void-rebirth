extends GutTest
## P1-WP03b N1: telegraph identity, warning lead time and one-shot impact.

func test_warning_precedes_fixed_impact_and_emits_once() -> void:
	var source := ActorRef.create(4, 10)
	var impact := TelegraphedImpact.create(&"matron_bile", ImpactShape.circle(Vector2.ZERO, 40.0), source, 9, 100, 130)
	assert_not_null(impact)
	assert_true(impact.warning_is_due(100))
	assert_false(impact.warning_is_due(101))
	assert_false(impact.impact_is_due_once(129))
	assert_true(impact.impact_is_due_once(130))
	assert_false(impact.impact_is_due_once(130))

func test_boss_requires_longer_warning_and_cancel_suppresses_query_and_impact() -> void:
	var source := ActorRef.create(4, 10)
	assert_null(TelegraphedImpact.create(&"bad_boss", ImpactShape.circle(Vector2.ZERO, 40.0), source, 9, 100, 140, true))
	var impact := TelegraphedImpact.create(&"boss_slam", ImpactShape.circle(Vector2.ZERO, 40.0), source, 9, 100, 145, true)
	assert_not_null(impact)
	impact.cancel()
	assert_false(impact.warning_is_due(100))
	assert_false(impact.impact_is_due_once(145))

func test_telegraph_query_is_detached_and_filters_before_damage() -> void:
	var original_shape := ImpactShape.circle(Vector2.ZERO, 10.0)
	var impact := TelegraphedImpact.create(&"circle", original_shape, ActorRef.create(1, 1), 3, 0, 30)
	original_shape.radius = -1.0
	var exposed_shape := impact.get_shape()
	exposed_shape.radius = -1.0
	assert_true(impact.get_shape().is_valid(), "scheduled telegraph owns a detached valid shape")
	assert_eq(impact.get_warning_tick(), 0)
	assert_eq(impact.get_impact_tick(), 30)
	assert_true(impact.warning_is_due(0))
	var selected := impact.query_targets([{"actor": ActorRef.create(1, 2), "position": Vector2(5, 0), "team": 2, "alive": true}], 1, 1)
	assert_eq(selected.size(), 1)
	assert_eq(selected[0].actor_id, 2)
	assert_false(impact.impact_is_due_once(29))
	assert_false(impact.query_targets([], 1, 1, 1, 4).size() > 0, "wrong attempt is rejected")
	assert_eq(impact.query_targets([{"actor": ActorRef.create(1, 2), "position": Vector2(5, 0), "team": 2, "alive": true}], 1, 1, 9).size(), 0)
	assert_eq(impact.query_targets([{"actor": ActorRef.create(1, 2), "position": Vector2(5, 0), "team": 2, "alive": true}], 1, 1).size(), 1)
	assert_true(impact.impact_is_due_once(30), "fixed impact tick survives caller mutation")

func test_duplicate_impact_preserves_consumed_state() -> void:
	var impact := TelegraphedImpact.create(&"impact", ImpactShape.circle(Vector2.ZERO, 10.0), ActorRef.create(2, 1), 8, 0, 30)
	assert_true(impact.impact_is_due_once(30))
	var copy := impact.duplicate_impact()
	assert_not_null(copy)
	assert_false(copy.impact_is_due_once(30))
