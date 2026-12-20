extends GutTest
## P1-WP03b N6: bounded recurring pulses, recomputed membership and cancellation.

func _candidate(id: int, position: Vector2) -> Dictionary:
	return {"actor": ActorRef.create(2, id), "position": position, "team": 2, "alive": true}

func test_180_tick_zone_pulses_six_times_at_30_tick_intervals() -> void:
	var zone := GroundZone.create(&"sigil", ImpactShape.circle(Vector2.ZERO, 20.0), ActorRef.create(2, 1), 8, 0, 180, 30)
	assert_not_null(zone)
	var candidates := [_candidate(2, Vector2(10, 0))]
	for tick: int in range(30, 181, 30):
		var pulse := zone.pulse_targets(tick, candidates, 1, 4, 2)
		assert_eq(pulse.size(), 1)
	assert_eq(zone.pulse_count(), 6)
	assert_eq(zone.pulse_targets(210, candidates, 1, 4, 2).size(), 0)

func test_membership_recomputed_and_duplicate_same_pulse_is_suppressed() -> void:
	var zone := GroundZone.create(&"puddle", ImpactShape.circle(Vector2.ZERO, 20.0), ActorRef.create(2, 1), 8, 10, 90, 30)
	var candidates := [_candidate(2, Vector2(10, 0))]
	assert_eq(zone.pulse_targets(40, candidates, 1, 4, 2).size(), 1)
	assert_eq(zone.pulse_targets(40, candidates, 1, 4, 2).size(), 0)
	candidates[0]["position"] = Vector2(50, 0)
	assert_eq(zone.pulse_targets(70, candidates, 1, 4, 2).size(), 0)
	candidates[0]["position"] = Vector2(5, 0)
	assert_eq(zone.pulse_targets(100, candidates, 1, 4, 2).size(), 1)

func test_cancel_and_invalid_attempt_scope_stop_future_pulses() -> void:
	var zone := GroundZone.create(&"zone", ImpactShape.circle(Vector2.ZERO, 10.0), ActorRef.create(2, 1), 8, 0, 90, 30)
	var exposed_shape := zone.get_shape()
	exposed_shape.radius = -1.0
	assert_true(zone.get_shape().is_valid(), "zone owns a detached valid shape")
	assert_eq(zone.get_start_tick(), 0)
	assert_eq(zone.get_duration_ticks(), 90)
	assert_eq(zone.get_pulse_interval_ticks(), 30)
	assert_false(zone.pulse_due(30, 9), "wrong attempt is rejected")
	var fresh_zone := GroundZone.create(&"generation", ImpactShape.circle(Vector2.ZERO, 10.0), ActorRef.create(2, 1), 8, 0, 90, 30)
	assert_eq(fresh_zone.pulse_targets(30, [_candidate(2, Vector2.ZERO)], 1, 1, 9).size(), 0)
	assert_eq(fresh_zone.pulse_targets(30, [_candidate(2, Vector2.ZERO)], 1, 1).size(), 1)
	zone.cancel()
	assert_false(zone.pulse_due(30))
	assert_eq(zone.pulse_targets(30, [_candidate(2, Vector2.ZERO)], 1, 1, 2).size(), 0)
	assert_null(GroundZone.create(&"bad", ImpactShape.circle(Vector2.ZERO, 10.0), ActorRef.none(), 8, 0, 90, 30))

func test_duplicate_zone_preserves_consumed_pulses_in_independent_copy() -> void:
	var zone := GroundZone.create(&"zone", ImpactShape.circle(Vector2.ZERO, 10.0), ActorRef.create(2, 1), 8, 0, 90, 30)
	assert_eq(zone.pulse_targets(30, [_candidate(2, Vector2.ZERO)], 1, 1, 2).size(), 1)
	var copy := zone.duplicate_zone()
	assert_not_null(copy)
	assert_false(copy.pulse_due(30, 8))
	assert_eq(copy.pulse_targets(60, [_candidate(2, Vector2.ZERO)], 1, 1, 2).size(), 1)
	assert_eq(zone.pulse_targets(60, [_candidate(2, Vector2.ZERO)], 1, 1, 2).size(), 1,
		"duplicate keeps an independent pulse ledger")
