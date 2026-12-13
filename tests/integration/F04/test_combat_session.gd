extends GutTest
## F04-AC02/AC04: enemies chase and kill through the F03 host; stop/restart cleanup.

var _session: CombatSession


func before_each() -> void:
	_session = CombatSession.new()


func after_each() -> void:
	_session.dispose()


func _start_with_dummy(attempt: int = 1) -> ActorRef:
	var diag := ValidationResult.new()
	assert_true(_session.start(attempt, 5, diag), diag.summary())
	var dummy: ActorSpawn = ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO, 1)
	var ref: ActorRef = _session.register_player(dummy, null, diag)
	assert_false(ref.is_none())
	return ref


func _enqueue(ids: Array[StringName]) -> void:
	var requests: Array[SpawnRequest] = []
	for index: int in ids.size():
		requests.append(_session.make_request(SpawnRequest.make_id(1, 0, index), ids[index]))
	_session.enqueue_spawns(requests)


func test_enemy_approaches_attacks_and_kills_dummy() -> void:
	var player: ActorRef = _start_with_dummy()
	_enqueue([&"grunt"])
	var start_dist: float = 0.0
	var hits: int = 0
	var died: bool = false
	var max_hp: int = _session.snapshot().find(player).actor.max_hp
	for tick: int in 6000:
		var result: StepResult = _session.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT:
				hits += 1
			elif event.type == SimEvent.ACTOR_DIED and event.actor.equals(player):
				died = true
		if tick == 0:
			var enemy: CombatantSnapshot = _session.snapshot().actors[1]
			start_dist = enemy.actor.position.length()
		if died:
			break
	assert_gt(start_dist, 300.0, "spawned at an edge")
	assert_true(died, "lethal damage reaches the dummy")
	assert_gt(hits, 1)
	assert_eq(max_hp > 0, true)
	assert_eq(_session.snapshot().find(player), null, "dead dummy removed")


func test_enemy_with_no_target_idles_without_errors() -> void:
	var diag := ValidationResult.new()
	assert_true(_session.start(1, 5, diag))
	_enqueue([&"grunt"])
	var before: Vector2 = _session.snapshot().actors[0].actor.position
	for tick: int in 30:
		var result: StepResult = _session.step()
		assert_eq(result.rejections.size(), 0)
	assert_eq(_session.snapshot().actors[0].actor.position, before)


func test_stop_cleans_actors_pending_and_subscriptions() -> void:
	_start_with_dummy()
	var many: Array[StringName] = []
	for index: int in 15:
		many.append(&"swarmer")
	_enqueue(many)
	for tick: int in 5:
		_session.step()
	assert_gt(_session.spawner().pending_count(), 0)
	var cancelled: Array[SpawnResult] = _session.stop()
	assert_gt(cancelled.size(), 0)
	assert_eq(_session.snapshot().actors.size(), 0)
	assert_eq(_session.spawner().pending_count(), 0)
	assert_eq(_session.host().stepped.get_connections().size(), 0)
	assert_false(_session.is_running())


func test_repeated_restart_does_not_grow_state_and_old_ids_are_stale() -> void:
	var old_request: SpawnRequest = null
	for attempt: int in 5:
		_start_with_dummy(attempt + 1)
		if old_request != null:
			var stale: SpawnResult = _session.spawner().enqueue(old_request)
			assert_eq(stale.reason, SpawnResult.REASON_STALE_GENERATION)
		old_request = _session.make_request(&"w1c0s0", &"grunt")
		_enqueue([&"grunt", &"grunt"])
		for tick: int in 25:
			_session.step()
		assert_eq(_session.host().stepped.get_connections().size(), 1)
		assert_eq(_session.snapshot().actors.size(), 3)
		assert_eq(_session.spawner().accounting().placed_total, 2)
	assert_eq(_session.generation(), 5)


func test_clock_adapter_drives_session_and_spawns() -> void:
	_start_with_dummy()
	_enqueue([&"grunt", &"grunt"])
	add_child(_session.clock())
	for frame: int in 25:
		_session.clock().advance_frame(1.0 / 60.0)
	assert_gt(_session.host().tick(), 0)
	assert_eq(_session.snapshot().actors.size(), 3)
