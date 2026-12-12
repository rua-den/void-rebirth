extends GutTest
## F03-AC02: target ties, sticky targets, leash and reach boundaries (D15-d/e/f).


func _candidate(id: int, x: float, y: float, alive: bool = true, generation: int = 1) -> TargetCandidate:
	return TargetCandidate.create(ActorRef.create(generation, id), Vector2(x, y), 12.0, alive)


func test_nearest_wins() -> void:
	var candidates: Array[TargetCandidate] = [_candidate(2, 100, 0), _candidate(3, 40, 0), _candidate(4, 90, 0)]
	assert_eq(TargetSelector.nearest(Vector2.ZERO, candidates).actor.actor_id, 3)


func test_equal_distance_tie_goes_to_lowest_actor_id_in_any_list_order() -> void:
	var forward: Array[TargetCandidate] = [_candidate(3, 0, 100), _candidate(5, 100, 0), _candidate(4, -100, 0)]
	var reversed: Array[TargetCandidate] = [_candidate(4, -100, 0), _candidate(5, 100, 0), _candidate(3, 0, 100)]
	assert_eq(TargetSelector.nearest(Vector2.ZERO, forward).actor.actor_id, 3)
	assert_eq(TargetSelector.nearest(Vector2.ZERO, reversed).actor.actor_id, 3)


func test_dead_candidates_are_never_selected_and_empty_gives_none() -> void:
	var candidates: Array[TargetCandidate] = [_candidate(2, 10, 0, false), _candidate(3, 90, 0)]
	assert_eq(TargetSelector.nearest(Vector2.ZERO, candidates).actor.actor_id, 3)
	var only_dead: Array[TargetCandidate] = [_candidate(2, 10, 0, false)]
	assert_null(TargetSelector.nearest(Vector2.ZERO, only_dead))
	assert_true(TargetSelector.select(ActorRef.none(), Vector2.ZERO, only_dead).is_none())
	assert_true(TargetSelector.select(ActorRef.none(), Vector2.ZERO, []).is_none())


func test_sticky_target_is_kept_while_eligible_even_if_not_nearest() -> void:
	var candidates: Array[TargetCandidate] = [_candidate(2, 100, 0), _candidate(3, 10, 0)]
	var kept: ActorRef = TargetSelector.select(ActorRef.create(1, 2), Vector2.ZERO, candidates)
	assert_true(kept.equals(ActorRef.create(1, 2)))


func test_sticky_target_reselects_when_dead_missing_or_stale_generation() -> void:
	var dead: Array[TargetCandidate] = [_candidate(2, 100, 0, false), _candidate(3, 10, 0)]
	assert_eq(TargetSelector.select(ActorRef.create(1, 2), Vector2.ZERO, dead).actor_id, 3)
	var missing: Array[TargetCandidate] = [_candidate(3, 10, 0), _candidate(4, 5, 0)]
	assert_eq(TargetSelector.select(ActorRef.create(1, 2), Vector2.ZERO, missing).actor_id, 4)
	var stale: Array[TargetCandidate] = [_candidate(2, 100, 0, true, 2), _candidate(3, 10, 0, true, 2)]
	assert_true(
		TargetSelector.select(ActorRef.create(1, 2), Vector2.ZERO, stale).equals(ActorRef.create(2, 3)),
		"a generation-1 target is not sticky in generation 2"
	)


func test_leash_boundary_is_inclusive() -> void:
	var candidates: Array[TargetCandidate] = [_candidate(2, 280, 0), _candidate(3, 280.01, 0), _candidate(4, 0, -279.99)]
	var eligible: Array[TargetCandidate] = TargetSelector.eligible_within_leash(Vector2.ZERO, 280.0, candidates)
	assert_eq(eligible.size(), 2)
	assert_eq(eligible[0].actor.actor_id, 2)
	assert_eq(eligible[1].actor.actor_id, 4)


func test_reach_boundary_is_inclusive_with_epsilon() -> void:
	# reach = attack_range 40 + radius 12 = 52.
	var candidates: Array[TargetCandidate] = [
		_candidate(2, 52.0, 0), _candidate(3, 52.0005, 0), _candidate(4, 52.002, 0), _candidate(5, 0, 51.0)
	]
	var eligible: Array[TargetCandidate] = TargetSelector.eligible_within_reach(Vector2.ZERO, 40.0, candidates)
	var ids: Array[int] = []
	for candidate: TargetCandidate in eligible:
		ids.append(candidate.actor.actor_id)
	assert_eq(ids, [2, 3, 5])


func test_mage_style_selection_has_no_target_beyond_reach() -> void:
	# Mage range 300, radius 12: reach 312.
	var far: Array[TargetCandidate] = [_candidate(2, 313, 0)]
	var eligible: Array[TargetCandidate] = TargetSelector.eligible_within_reach(Vector2.ZERO, 300.0, far)
	assert_true(TargetSelector.select(ActorRef.none(), Vector2.ZERO, eligible).is_none())
