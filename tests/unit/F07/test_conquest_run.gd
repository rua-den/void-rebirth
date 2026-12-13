extends GutTest
## F07-T02: pure state machine fixtures (AC02/AC03/AC04).


func _run(final_wave: int = 30) -> ConquestRun:
	var run := ConquestRun.new()
	var events: Array[ConquestEvent] = run.begin(1, 1, final_wave)
	assert_eq(events[0].type, ConquestEvent.WAVE_STARTED)
	return run


func _types(events: Array[ConquestEvent]) -> Array[StringName]:
	var out: Array[StringName] = []
	for event: ConquestEvent in events:
		out.append(event.type)
	return out


func test_completion_requires_pending_zero_live_zero_player_alive() -> void:
	var run: ConquestRun = _run()
	assert_eq(run.step(true, 1, 0, false).size(), 0, "last live enemy gone but a spawn pending")
	assert_eq(run.step(true, 0, 1, false).size(), 0, "pending drained but one live")
	assert_eq(run.step(true, 2, 0, false).size(), 0, "deferred spawns never complete early")
	var events: Array[ConquestEvent] = run.step(true, 0, 0, false)
	assert_eq(_types(events), [ConquestEvent.WAVE_COMPLETED])


func test_intermission_is_120_ticks_then_next_wave() -> void:
	var run: ConquestRun = _run()
	run.step(true, 0, 0, false)
	assert_eq(run.phase, ConquestRun.Phase.INTERMISSION)
	for _i: int in 119:
		assert_eq(run.step(true, 0, 0, false).size(), 0)
	assert_eq(run.wave, 1)
	var events: Array[ConquestEvent] = run.step(true, 0, 0, false)
	assert_eq(_types(events), [ConquestEvent.WAVE_STARTED])
	assert_eq(run.wave, 2)
	assert_eq(run.phase, ConquestRun.Phase.WAVE)


func test_player_death_fails_and_beats_completion() -> void:
	var run: ConquestRun = _run()
	var events: Array[ConquestEvent] = run.step(false, 0, 0, false)
	assert_eq(_types(events), [ConquestEvent.RUN_FAILED], "death evaluated before completion")
	assert_eq(run.phase, ConquestRun.Phase.FAILED)
	assert_eq(run.step(true, 0, 0, false).size(), 0, "terminal: nothing more")


func test_retry_restarts_same_wave_new_attempt() -> void:
	var run: ConquestRun = _run()
	for _w: int in 2:
		run.step(true, 0, 0, false)
		for _i: int in 120:
			run.step(true, 0, 0, false)
	assert_eq(run.wave, 3)
	run.step(false, 3, 3, false)
	assert_eq(run.retry(1).size(), 0, "same attempt id rejected")
	var events: Array[ConquestEvent] = run.retry(2)
	assert_eq(_types(events), [ConquestEvent.WAVE_STARTED])
	assert_eq([run.wave, run.attempt_id, events[0].event_id], [3, 2, 1])
	assert_eq(run.phase, ConquestRun.Phase.WAVE)
	assert_eq(run.retry(3).size(), 0, "only from FAILED")


func test_boss_wave_completes_on_boss_death_even_with_live_adds() -> void:
	var run: ConquestRun = _run(2)
	run.step(true, 0, 0, false)
	for _i: int in 120:
		run.step(true, 0, 0, false)
	assert_true(run.is_boss_wave())
	assert_eq(run.step(true, 0, 0, false).size(), 0, "no boss death yet")
	var events: Array[ConquestEvent] = run.step(true, 3, 5, true)
	assert_eq(_types(events), [ConquestEvent.WAVE_COMPLETED, ConquestEvent.CONQUEST_COMPLETED])
	assert_true(run.conquered())


func test_simultaneous_player_and_boss_death_is_failure() -> void:
	var run: ConquestRun = _run(1)
	var events: Array[ConquestEvent] = run.step(false, 0, 0, true)
	assert_eq(_types(events), [ConquestEvent.RUN_FAILED])
	assert_false(run.conquered())


func test_single_conquest_identity_then_farm() -> void:
	var run: ConquestRun = _run(1)
	var events: Array[ConquestEvent] = run.step(true, 0, 0, true)
	var completed: ConquestEvent = run.completed_event()
	assert_eq(events[1], completed)
	assert_eq(completed.identity, &"conquest_completed|a1|w1")
	for _i: int in 179:
		assert_eq(run.step(true, 0, 0, false).size(), 0)
	var start: Array[ConquestEvent] = run.step(true, 0, 0, false)
	assert_eq(_types(start), [ConquestEvent.WAVE_STARTED], "farm starts after 180 ticks")
	assert_true(run.farm)
	assert_eq([run.wave, run.cycle], [20, 1])
	run.step(true, 0, 0, false)
	assert_eq(_types(run.step(true, 0, 0, false)).size(), 0)
	assert_eq(run.completed_event(), completed, "identity stable")


func test_farm_cycle_wave_completion_does_not_reconquer() -> void:
	var run: ConquestRun = _run(1)
	run.step(true, 0, 0, true)
	for _i: int in 180:
		run.step(true, 0, 0, false)
	var events: Array[ConquestEvent] = run.step(true, 0, 0, false)
	assert_eq(_types(events), [ConquestEvent.WAVE_COMPLETED])
	assert_eq(events[0].cycle, 1)
	for _i: int in 120:
		run.step(true, 0, 0, false)
	assert_eq([run.wave, run.cycle], [20, 2])


func test_fresh_persisted_conquest_can_start_farm_cycle_one() -> void:
	var run := ConquestRun.new()
	var started: Array[ConquestEvent] = run.begin_farm(7)
	assert_eq(_types(started), [ConquestEvent.WAVE_STARTED])
	assert_eq([run.attempt_id, run.wave, run.cycle, run.farm], [7, 20, 1, true])
	assert_true(run.conquered(), "restored farm represents an already persisted conquest")
	assert_null(run.completed_event(), "restore does not fabricate a new completion event")


func test_enrage_once_at_half_hp_boss_wave_only() -> void:
	var run: ConquestRun = _run(1)
	assert_eq(run.check_enrage(1501, 3000).size(), 0)
	assert_eq(_types(run.check_enrage(1500, 3000)), [ConquestEvent.BOSS_ENRAGED])
	assert_eq(run.check_enrage(900, 3000).size(), 0, "exactly once")
	var ordinary: ConquestRun = _run(5)
	assert_eq(ordinary.check_enrage(1, 3000).size(), 0)


func test_event_ids_monotonic_per_attempt() -> void:
	var run: ConquestRun = _run()
	run.step(true, 0, 0, false)
	var events: Array[ConquestEvent] = run.step(false, 0, 0, false)
	assert_eq(events[0].event_id, 3)
