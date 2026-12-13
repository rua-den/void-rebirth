extends GutTest
## F04 fix round 2: placement validation (R2), host-refusal accounting (R3), D11-d draw order
## and cadence (R5), request aliasing (R6).

var _host: SimulationHost
var _spawner: SpawnService


class RefusingSpawnService:
	extends SpawnService

	func _register(_host: SimulationHost, _spawn: ActorSpawn, diagnostics: ValidationResult) -> ActorRef:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "test_double", "spawn", "Forced host refusal.")
		return null



func before_each() -> void:
	_host = SimulationHost.new()
	assert_true(_host.start(1, ValidationResult.new()))
	_spawner = SpawnService.new()
	_spawner.begin(1, 7, 99)


func after_each() -> void:
	_host.stop()


func _req(id: String, profile: StringName = &"grunt") -> SpawnRequest:
	return SpawnRequest.create(1, StringName(id), profile)


func _expected_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|%s" % [99, 7, "spawn"])
	return rng


func _fast_spawner() -> SpawnService:
	var arena := ArenaDefinition.fixture()
	arena.spawn_interval_ticks = 1
	var spawner := SpawnService.new(arena)
	spawner.begin(1, 7, 99)
	return spawner


func _on_boundary(p: Vector2) -> bool:
	return is_equal_approx(absf(p.x), 600.0) or is_equal_approx(absf(p.y), 330.0)


func test_invalid_placement_values_are_rejected_with_diagnostics() -> void:
	var cases: Array = [
		["nan_t", -1, NAN, "t"],
		["neg_t", -1, -0.5, "t"],
		["neg_inf_t", -1, -INF, "t"],
		["one_t", -1, 1.0, "t"],
		["inf_t", -1, INF, "t"],
		["edge_m7", -7, -1.0, "edge"],
		["edge_4", 4, 0.5, "edge"],
	]
	for case: Array in cases:
		var request := _req(case[0])
		request.edge = case[1]
		request.t = case[2]
		var result: SpawnResult = _spawner.enqueue(request)
		assert_eq(result.outcome, SpawnResult.Outcome.REJECTED, case[0])
		assert_eq(result.reason, SpawnResult.REASON_INVALID_PLACEMENT, case[0])
		assert_true(result.diagnostics.has_issue(ValidationResult.CODE_OUT_OF_RANGE, case[3]), case[0])
	var acc: SpawnAccounting = _spawner.accounting()
	assert_eq(acc.rejected_total, cases.size())
	assert_eq(acc.accepted_total, 0)
	assert_eq(_spawner.process(_host).size(), 0)


func test_exact_sentinels_and_valid_pins_are_accepted() -> void:
	var drawn := _req("drawn")
	assert_eq(_spawner.enqueue(drawn).outcome, SpawnResult.Outcome.ACCEPTED)
	var pinned := _req("pinned")
	pinned.edge = 3
	pinned.t = 0.0
	assert_eq(_spawner.enqueue(pinned).outcome, SpawnResult.Outcome.ACCEPTED)


func test_host_refusal_counts_as_failed_with_diagnostics() -> void:
	var seen: Array[SpawnResult] = []
	_spawner = RefusingSpawnService.new()
	_spawner.begin(1, 7, 99)
	_spawner.failed.connect(func(r: SpawnResult) -> void: seen.append(r))
	assert_eq(_spawner.enqueue(_req("bad")).outcome, SpawnResult.Outcome.ACCEPTED)
	_spawner.enqueue(_req("good"))
	_spawner.enqueue(_req("later"))
	_spawner.cancel(&"later")
	var outcomes: Array[SpawnResult] = _spawner.process(_host)
	assert_eq(outcomes.size(), 1)
	assert_eq(outcomes[0].outcome, SpawnResult.Outcome.REJECTED)
	assert_eq(outcomes[0].reason, SpawnResult.REASON_HOST_REJECTED)
	assert_false(outcomes[0].diagnostics.is_valid(), "host diagnostics are carried")
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].spawn_id, &"bad")
	var acc: SpawnAccounting = _spawner.accounting()
	assert_eq(acc.failed_total, 1)
	assert_eq(acc.cancelled_total, 1)
	assert_eq(acc.pending, 1, "good is still pending (interval)")
	assert_eq(acc.accepted_total, acc.pending + acc.placed_total + acc.cancelled_total + acc.failed_total)
	assert_eq(_host.snapshot().actors.size(), 0)
	assert_true(_spawner.actor_for(&"bad").is_none())


func test_placements_follow_the_d11d_draw_order() -> void:
	var spawner: SpawnService = _fast_spawner()
	var rng: RandomNumberGenerator = _expected_rng()
	for index: int in 5:
		spawner.enqueue(_req("s%d" % index))
	for tick: int in 6:
		spawner.process(_host)
		_host.step()
	var actors: Array[CombatantSnapshot] = _host.snapshot().actors
	assert_eq(actors.size(), 5)
	var arena := ArenaDefinition.fixture()
	for entry: CombatantSnapshot in actors:
		var edge: int = rng.randi_range(0, 3)
		var t: float = rng.randf()
		var expected: Vector2 = arena.edge_position(edge, t)
		assert_eq(entry.actor.position, expected)
		assert_true(_on_boundary(entry.actor.position))


func test_pinned_request_still_consumes_two_draws() -> void:
	var spawner: SpawnService = _fast_spawner()
	var pinned := _req("boss", &"hollow_warden")
	pinned.edge = 0
	pinned.t = 0.5
	spawner.enqueue(pinned)
	spawner.enqueue(_req("next"))
	for tick: int in 3:
		spawner.process(_host)
		_host.step()
	var rng: RandomNumberGenerator = _expected_rng()
	rng.randi_range(0, 3)
	rng.randf()
	var edge: int = rng.randi_range(0, 3)
	var t: float = rng.randf()
	var actors: Array[CombatantSnapshot] = _host.snapshot().actors
	assert_eq(actors[0].actor.position, Vector2(0, -330), "pinned position honoured")
	assert_eq(actors[1].actor.position, ArenaDefinition.fixture().edge_position(edge, t), "uses draws 3 and 4")


func test_blocked_spawn_is_placed_late_and_next_is_one_interval_after() -> void:
	var arena := ArenaDefinition.fixture()
	arena.enemy_cap = 1
	var spawner := SpawnService.new(arena)
	spawner.begin(1, 7, 99)
	for index: int in 3:
		spawner.enqueue(_req("s%d" % index))
	var placed_at: Dictionary = {}
	for tick: int in 120:
		var tick_now: int = _host.tick()
		if tick_now == 30 or tick_now == 31:
			for entry: CombatantSnapshot in _host.snapshot().actors:
				_host.remove_actor(entry.actor.actor)
		for result: SpawnResult in spawner.process(_host):
			placed_at[result.spawn_id] = tick_now
		_host.step()
	assert_eq(placed_at[&"s0"], 0)
	assert_eq(placed_at[&"s1"], 30, "blocked past its due tick 20, placed when the slot freed")
	assert_eq(placed_at[&"s2"], 50, "next due one interval after the late placement")
	assert_eq(spawner.accounting().deferred_events, 1)


func test_enqueue_stores_a_copy_of_the_request() -> void:
	var request := _req("alias")
	request.edge = 1
	request.t = 0.5
	assert_eq(_spawner.enqueue(request).outcome, SpawnResult.Outcome.ACCEPTED)
	request.edge = 3
	request.t = 0.0
	request.profile_id = &"brute"
	var placed: Array[SpawnResult] = _spawner.process(_host)
	var snap: CombatantSnapshot = _host.snapshot().find(placed[0].actor)
	assert_eq(snap.actor.position, Vector2(600, 0))
	assert_eq(snap.actor.definition_id, &"grunt")
