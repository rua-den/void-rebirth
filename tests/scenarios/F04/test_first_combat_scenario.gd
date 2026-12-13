extends GutTest
## F04-AC05 headless functional scenario (not the rendered smoke): full combat composition with
## cap/backpressure at a larger fixture, plus an early workload observation. No 1080p/60 claim.


func _run(enemy_count: int, ticks: int) -> Dictionary:
	var session := CombatSession.new()
	var diag := ValidationResult.new()
	assert_true(session.start(1, 11, diag))
	var dummy: ActorSpawn = ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO, 1)
	session.register_player(dummy, null, diag)
	var requests: Array[SpawnRequest] = []
	for index: int in enemy_count:
		var profile: StringName = [&"grunt", &"swarmer", &"brute"][index % 3]
		requests.append(session.make_request(SpawnRequest.make_id(1, 0, index), profile))
	session.enqueue_spawns(requests)
	var peak: int = 0
	var start_us: int = Time.get_ticks_usec()
	for tick: int in ticks:
		session.step()
		peak = maxi(peak, session.snapshot().actors.size())
	var elapsed: int = Time.get_ticks_usec() - start_us
	var acc: SpawnAccounting = session.spawner().accounting()
	var result: Dictionary = {
		"peak_actors": peak,
		"us_per_step": float(elapsed) / float(ticks),
		"balanced": acc.balanced(),
		"placed": acc.placed_total,
		"pending": acc.pending,
		"deferred": acc.deferred_events,
		"player_alive": session.snapshot().actors.size() > 0 and session.snapshot().actors[0].team == Combatant.Team.PLAYER,
	}
	session.dispose()
	return result


func test_scenario_obeys_cap_and_accounting() -> void:
	var result: Dictionary = _run(40, 900)
	assert_lte(int(result["peak_actors"]), 11, "cap 10 enemies + dummy")
	assert_true(result["balanced"])
	assert_false(result["player_alive"], "dummy without a controller is killed")
	assert_eq(int(result["placed"]) + int(result["pending"]), 40)
	gut.p("F04 workload 40 requests: %s" % str(result))


func test_workload_observation_increasing_counts() -> void:
	for count: int in [10, 20, 40]:
		var result: Dictionary = _run(count, 600)
		assert_true(result["balanced"])
		assert_gt(float(result["us_per_step"]), 0.0)
		gut.p("F04 workload count=%d peak_actors=%d us_per_step=%.1f" % [count, int(result["peak_actors"]), float(result["us_per_step"])])
