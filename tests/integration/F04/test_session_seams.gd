extends GutTest
## F04 fix round 2: phase-5 pre-spawn seam (R1), session signal/clock lifetime across restarts (R4).

var _session: CombatSession


func before_each() -> void:
	_session = CombatSession.new()


func after_each() -> void:
	_session.dispose()


func _start() -> void:
	var diag := ValidationResult.new()
	assert_true(_session.start(1, 99, diag), diag.summary())


func _enqueue(count: int) -> void:
	var requests: Array[SpawnRequest] = []
	for index: int in count:
		requests.append(_session.make_request(SpawnRequest.make_id(1, 0, index), &"grunt"))
	_session.enqueue_spawns(requests)


func test_pre_spawn_hook_fires_before_placement() -> void:
	_start()
	_enqueue(2)  # first placed now (tick 0), second due at tick 20
	var log: Array[Vector2i] = []
	_session.phase5_pre_spawn.connect(
		func(_r: StepResult) -> void: log.append(Vector2i(_session.host().tick(), _session.spawner().accounting().placed_total))
	)
	var after: Array[int] = []
	_session.stepped.connect(func(_r: StepResult) -> void: after.append(_session.spawner().accounting().placed_total))
	for step: int in 21:
		_session.step()
	assert_eq(log[19], Vector2i(20, 1), "hook sees the pre-placement count on the due tick")
	assert_eq(after[19], 2, "stepped fires after the spawn pass")
	assert_eq(log.size(), 21)


func test_clearing_pending_in_hook_prevents_placement_and_rng_draws() -> void:
	_start()
	_enqueue(3)  # s0 placed (draws 1,2); s1,s2 pending
	_session.phase5_pre_spawn.connect(
		func(_r: StepResult) -> void:
			if _session.spawner().pending_count() > 0:
				_session.spawner().cancel_all_pending()
	)
	for step: int in 30:
		_session.step()
	var acc: SpawnAccounting = _session.spawner().accounting()
	assert_eq(acc.placed_total, 1)
	assert_eq(acc.cancelled_total, 2)
	assert_true(acc.balanced())
	var late: SpawnRequest = _session.make_request(&"late", &"grunt")
	_session.enqueue_spawns([late] as Array[SpawnRequest])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|%s" % [99, 1, "spawn"])
	rng.randi_range(0, 3)
	rng.randf()
	var edge: int = rng.randi_range(0, 3)
	var t: float = rng.randf()
	var ref: ActorRef = _session.spawner().actor_for(&"late")
	assert_eq(_session.snapshot().find(ref).actor.position, ArenaDefinition.fixture().edge_position(edge, t), "cancelled requests drew nothing")


func test_skip_spawn_pass_suppresses_one_step() -> void:
	_start()
	_enqueue(2)
	var skip_at: int = 19
	var counter: Array[int] = [0]
	_session.phase5_pre_spawn.connect(
		func(_r: StepResult) -> void:
			if counter[0] == skip_at:
				_session.skip_spawn_pass()
			counter[0] += 1
	)
	for step: int in 20:
		_session.step()
	assert_eq(_session.spawner().accounting().placed_total, 1, "due spawn skipped on tick 20")
	_session.step()
	assert_eq(_session.spawner().accounting().placed_total, 2, "placed on the next unskipped pass")


func test_session_stepped_survives_restarts_with_one_call_per_step() -> void:
	var calls: Array[int] = [0]
	_session.stepped.connect(func(_r: StepResult) -> void: calls[0] += 1)
	for round_index: int in 3:
		var before: int = calls[0]
		_start()
		_enqueue(2)
		for step: int in 21:
			_session.step()
		assert_eq(calls[0] - before, 21)
		assert_eq(_session.snapshot().actors.size(), 2, "spawn pass ran inside a step after restart")
		assert_eq(_session.host().stepped.get_connections().size(), 1)
	assert_eq(_session.generation(), 3)


func test_clock_is_single_and_freed_after_dispose() -> void:
	var base_children: int = get_child_count()
	var clock: SimulationClockAdapter = _session.clock()
	add_child(clock)
	for round_index: int in 3:
		_start()
		assert_same(_session.clock(), clock)
		_session.stop()
	assert_eq(get_child_count(), base_children + 1)
	_session.dispose()
	assert_false(is_instance_valid(clock))
	assert_eq(get_child_count(), base_children)


func test_restart_exposes_cancelled_pending_results() -> void:
	_start()
	_enqueue(4)
	var diag := ValidationResult.new()
	assert_true(_session.start(2, 99, diag))
	assert_eq(_session.last_start_cancelled().size(), 3)
