extends GutTest
## F04-AC01/AC03: arena edges, spawn ids, accounting, cap/backpressure, cancellation.

var _host: SimulationHost
var _spawner: SpawnService


func before_each() -> void:
	_host = SimulationHost.new()
	assert_true(_host.start(1, ValidationResult.new()))
	_spawner = SpawnService.new()
	_spawner.begin(1, 1, 42)


func after_each() -> void:
	_host.stop()


func _req(id: String, profile: StringName = &"grunt") -> SpawnRequest:
	return SpawnRequest.create(1, StringName(id), profile)


func test_edge_positions_cover_every_edge_and_corner() -> void:
	var arena := ArenaDefinition.fixture()
	assert_eq(arena.edge_position(0, 0.5), Vector2(0, -330))
	assert_eq(arena.edge_position(0, 0.0), Vector2(-600, -330))
	assert_eq(arena.edge_position(1, 0.0), Vector2(600, -330))
	assert_eq(arena.edge_position(1, 0.5), Vector2(600, 0))
	assert_eq(arena.edge_position(2, 0.5), Vector2(0, 330))
	assert_eq(arena.edge_position(3, 0.5), Vector2(-600, 0))
	assert_true(arena.validate().is_valid())
	assert_true(arena.contains_disc(Vector2.ZERO, 280.0), "leash disc fits the arena")


func test_spawn_places_on_authored_edge() -> void:
	var request := _req("w1c0s0")
	request.edge = 2
	request.t = 0.25
	assert_eq(_spawner.enqueue(request).outcome, SpawnResult.Outcome.ACCEPTED)
	var placed: Array[SpawnResult] = _spawner.process(_host)
	assert_eq(placed.size(), 1)
	var snap: CombatantSnapshot = _host.snapshot().find(placed[0].actor)
	assert_eq(snap.actor.position, Vector2(-300, 330))
	assert_eq(_spawner.spawn_id_of(placed[0].actor), &"w1c0s0")


func test_random_edges_are_deterministic_and_on_an_edge() -> void:
	var runs: Array = []
	for run: int in 2:
		var host := SimulationHost.new()
		host.start(1, ValidationResult.new())
		var spawner := SpawnService.new()
		spawner.begin(1, 7, 99)
		for index: int in 4:
			spawner.enqueue(_req("w1c0s%d" % index))
		var positions: Array[Vector2] = []
		for tick: int in 80:
			spawner.process(host)
			host.step()
		for entry: CombatantSnapshot in host.snapshot().actors:
			positions.append(entry.actor.position)
		host.stop()
		runs.append(positions)
	assert_eq(runs[0].size(), 4)
	assert_eq(runs[0], runs[1], "same seed, same placements")


func test_duplicate_and_stale_requests_do_not_corrupt_counts() -> void:
	assert_eq(_spawner.enqueue(_req("a")).outcome, SpawnResult.Outcome.ACCEPTED)
	var dup: SpawnResult = _spawner.enqueue(_req("a"))
	assert_eq(dup.outcome, SpawnResult.Outcome.REJECTED)
	assert_eq(dup.reason, SpawnResult.REASON_DUPLICATE_SPAWN_ID)
	var stale := SpawnRequest.create(0, &"b", &"grunt")
	assert_eq(_spawner.enqueue(stale).reason, SpawnResult.REASON_STALE_GENERATION)
	assert_eq(_spawner.enqueue(_req("c", &"nope")).reason, SpawnResult.REASON_UNKNOWN_PROFILE)
	var bad_edge := _req("d")
	bad_edge.edge = 4
	assert_eq(_spawner.enqueue(bad_edge).reason, SpawnResult.REASON_INVALID_PLACEMENT)
	_spawner.process(_host)
	assert_eq(_spawner.enqueue(_req("a")).reason, SpawnResult.REASON_DUPLICATE_SPAWN_ID, "dup after placement")
	var acc: SpawnAccounting = _spawner.accounting()
	assert_eq(acc.accepted_total, 1)
	assert_eq(acc.placed_total, 1)
	assert_eq(acc.rejected_total, 5)
	assert_true(acc.balanced())
	assert_eq(_host.snapshot().actors.size(), 1)


func test_interval_cadence_one_spawn_per_20_ticks() -> void:
	for index: int in 3:
		_spawner.enqueue(_req("s%d" % index))
	var placed_ticks: Array[int] = []
	for tick: int in 50:
		if not _spawner.process(_host).is_empty():
			placed_ticks.append(_host.tick())
		_host.step()
	assert_eq(placed_ticks, [0, 20, 40])


func test_cap_defers_without_losing_requests_then_places() -> void:
	var arena := ArenaDefinition.fixture()
	arena.enemy_cap = 2
	arena.spawn_interval_ticks = 1
	var spawner := SpawnService.new(arena)
	spawner.begin(1, 1, 1)
	for index: int in 4:
		spawner.enqueue(_req("s%d" % index))
	var deferred_results: Array[SpawnResult] = []
	spawner.deferred.connect(func(r: SpawnResult) -> void: deferred_results.append(r))
	for tick: int in 10:
		spawner.process(_host)
		_host.step()
	var acc: SpawnAccounting = spawner.accounting()
	assert_eq(acc.live, 2)
	assert_eq(acc.pending, 2)
	assert_eq(acc.placed_total, 2)
	assert_eq(acc.deferred_events, 1, "deferred reported once per blocked request")
	assert_eq(deferred_results[0].reason, SpawnResult.REASON_CAP_REACHED)
	assert_true(acc.balanced())
	assert_false(acc.drained())
	assert_true(_host.remove_actor(_host.snapshot().actors[0].actor.actor))
	spawner.process(_host)
	assert_eq(spawner.accounting().placed_total, 3, "freed slot is used")
	assert_eq(spawner.accounting().pending, 1)


func test_bypass_cap_places_beyond_cap() -> void:
	var arena := ArenaDefinition.fixture()
	arena.enemy_cap = 1
	var spawner := SpawnService.new(arena)
	spawner.begin(1, 1, 1)
	spawner.enqueue(_req("n0"))
	for index: int in 3:
		var add := _req("add%d" % index, &"swarmer")
		add.bypass_cap = true
		spawner.enqueue(add)
	spawner.process(_host)
	assert_eq(_host.snapshot().actors.size(), 4)
	assert_true(spawner.accounting().balanced())


func test_cancel_and_stop_account_for_pending() -> void:
	_spawner.enqueue(_req("a"))
	_spawner.enqueue(_req("b"))
	_spawner.enqueue(_req("c"))
	assert_eq(_spawner.cancel(&"b").outcome, SpawnResult.Outcome.CANCELLED)
	assert_eq(_spawner.cancel(&"b").reason, SpawnResult.REASON_NOT_PENDING)
	assert_true(_spawner.accounting().balanced())
	var cancelled: Array[SpawnResult] = _spawner.stop()
	assert_eq(cancelled.size(), 2)
	assert_eq(_spawner.enqueue(_req("z")).reason, SpawnResult.REASON_NOT_ACTIVE)
	assert_eq(_spawner.pending_count(), 0)


func test_host_refusal_is_counted_as_failed_not_lost() -> void:
	_spawner.enqueue(_req("a"))
	_host.stop()
	assert_true(_spawner.process(_host).is_empty(), "stopped host places nothing")
	assert_eq(_spawner.pending_count(), 1, "still pending, not lost")
	assert_true(_spawner.accounting().balanced())
	assert_true(_host.start(2, ValidationResult.new()))
	assert_true(_spawner.process(_host).is_empty(), "generation mismatch places nothing")
	assert_eq(_spawner.pending_count(), 1)
