extends GutTest
## F03-AC03/AC04: the Godot clock adapter is the step source; D16 pause, cap and no catch-up.

const SCENARIO_TICKS: int = 300

var _host := SimulationHost.new()
var _adapter: SimulationClockAdapter


func before_each() -> void:
	_host = SimulationHost.new()
	assert_true(_host.start(1, ValidationResult.new()))
	_adapter = autofree(SimulationClockAdapter.new())
	_adapter.bind_host(_host)


func after_each() -> void:
	_host.stop()


func test_frame_deltas_become_fixed_steps_on_the_host() -> void:
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1)
	assert_eq(_host.tick(), 1)
	assert_eq(_adapter.advance_frame(1.0 / 30.0), 2)
	assert_eq(_host.tick(), 3)
	assert_eq(_adapter.advance_frame(0.0), 0)
	assert_eq(_host.tick(), 3)


func test_slow_frame_is_bounded_and_not_caught_up_later() -> void:
	assert_eq(_adapter.advance_frame(2.0), 5)
	assert_eq(_host.tick(), 5)
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1)
	assert_eq(_host.tick(), 6, "no banked backlog")


func test_time_scale_applies_through_adapter() -> void:
	assert_false(_adapter.set_time_scale(3))
	assert_true(_adapter.set_time_scale(4))
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 4)
	assert_eq(_adapter.advance_frame(5.0), 20)


func test_pause_during_multi_step_frame_stops_remaining_steps() -> void:
	assert_true(_adapter.set_time_scale(4))
	_host.stepped.connect(func(_result: StepResult) -> void: _adapter.set_manual_pause(true))
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1, "only the completed step counts")
	assert_eq(_host.tick(), 1, "death or another step-boundary pause stops this frame immediately")
	assert_true(_adapter.is_paused())


func test_manual_pause_runs_nothing_and_clears_accumulator() -> void:
	_adapter.advance_frame(0.01)
	_adapter.set_manual_pause(true)
	assert_true(_adapter.is_paused())
	assert_eq(_adapter.advance_frame(1.0), 0)
	assert_eq(_host.tick(), 0)
	_adapter.set_manual_pause(false)
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1, "resume has no catch-up and no stale remainder")


func test_focus_loss_checkpoints_once_and_simulation_continues() -> void:
	watch_signals(_adapter)
	_adapter.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_signal_emitted_with_parameters(_adapter, "checkpoint_requested", [SimulationClockAdapter.REASON_FOCUS_LOST])
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1)
	_adapter.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_signal_emit_count(_adapter, "checkpoint_requested", 1, "repeated loss does not re-request")
	_adapter.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(_adapter.is_paused())
	assert_eq(_adapter.advance_frame(1.0 / 60.0), 1)


func test_minimize_pauses_and_restore_resumes_without_catch_up_in_any_focus_order() -> void:
	watch_signals(_adapter)
	assert_eq(_adapter.advance_frame(0.01), 0)
	_adapter.process_window_frame(5.0, true)
	assert_true(_adapter.is_paused())
	_adapter.notify_focus_lost()
	assert_signal_emitted_with_parameters(_adapter, "checkpoint_requested", [SimulationClockAdapter.REASON_FOCUS_LOST])
	_adapter.process_window_frame(5.0, false)
	assert_false(_adapter.is_paused(), "restore resumes once no longer minimized")
	assert_eq(_host.tick(), 0, "restore frame discards its delta")
	_adapter.process_window_frame(1.0 / 60.0, false)
	assert_eq(_host.tick(), 1, "next frame resumes normally")

	_adapter.process_window_frame(5.0, true)
	_adapter.notify_focus_regained()
	_adapter.notify_window_restored()
	assert_false(_adapter.is_paused())
	assert_eq(_adapter.advance_frame(0.0), 0, "focus-in-before-restore still discards restore delta")


func test_manual_pause_survives_focus_regain() -> void:
	_adapter.set_manual_pause(true)
	_adapter.notify_focus_lost()
	_adapter.notify_focus_regained()
	assert_true(_adapter.is_paused())
	assert_eq(_adapter.advance_frame(1.0), 0)


func test_close_request_asks_for_a_checkpoint() -> void:
	watch_signals(_adapter)
	_adapter.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_signal_emitted_with_parameters(_adapter, "checkpoint_requested", [SimulationClockAdapter.REASON_QUIT_REQUESTED])


func test_stopped_or_unbound_host_gets_no_steps() -> void:
	_host.stop()
	assert_eq(_adapter.advance_frame(1.0), 0)
	var unbound: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
	assert_eq(unbound.advance_frame(1.0), 0)


func _scenario(host: SimulationHost) -> void:
	var diag := ValidationResult.new()
	host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO), diag)
	host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2(150, 40)), diag)
	host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2(-150, 40)), diag)
	host.register_actor(ActorSpawn.from_fixture(&"swarmer", Combatant.Team.ENEMY, Vector2(0, -200)), diag)
	host.register_actor(ActorSpawn.from_fixture(&"brute", Combatant.Team.ENEMY, Vector2(300, 100)), diag)
	assert_true(diag.is_valid(), diag.summary())
	host.add_source(F03ScenarioController.new())


## Per-tick fingerprint (state + events) recorded through the host's stepped signal.
func _record(host: SimulationHost, log: Array[String]) -> void:
	host.stepped.connect(
		func(result: StepResult) -> void:
			var parts: PackedStringArray = PackedStringArray([F03Fixtures.fingerprint(host.snapshot())])
			for event: SimEvent in result.events:
				parts.append(F03Fixtures.event_line(event))
			for rejection: IntentRejection in result.rejections:
				parts.append("rej:%s:%s" % [rejection.actor.label(), rejection.code])
			log.append(" ; ".join(parts))
	)


func test_same_inputs_give_identical_outcomes_regardless_of_frame_cadence() -> void:
	var reference_host := SimulationHost.new()
	assert_true(reference_host.start(1, ValidationResult.new()))
	_scenario(reference_host)
	var reference: Array[String] = []
	_record(reference_host, reference)
	for index: int in SCENARIO_TICKS:
		reference_host.step()
	reference_host.stop()
	assert_eq(reference.size(), SCENARIO_TICKS)
	assert_true("hp" in reference[SCENARIO_TICKS - 1])
	var saw_hit: bool = false
	for line: String in reference:
		if "attack_hit" in line:
			saw_hit = true
	assert_true(saw_hit, "scenario actually fights")
	var cadences: Dictionary = {
		"60Hz": [1.0 / 60.0],
		"30Hz": [1.0 / 30.0],
		"120Hz": [1.0 / 120.0],
		"240Hz": [1.0 / 240.0],
		"15Hz": [1.0 / 15.0],
		"jittered": [1.0 / 60.0, 1.0 / 30.0, 1.0 / 120.0, 1.0 / 120.0, 1.0 / 15.0],
		"hitches": [1.0 / 60.0, 1.0, 1.0 / 60.0, 0.5, 1.0 / 30.0],
	}
	for label: String in cadences:
		var host := SimulationHost.new()
		assert_true(host.start(1, ValidationResult.new()))
		_scenario(host)
		var log: Array[String] = []
		_record(host, log)
		var adapter: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
		adapter.bind_host(host)
		var deltas: Array = cadences[label]
		var frame: int = 0
		while host.tick() < SCENARIO_TICKS and frame < 100000:
			adapter.advance_frame(deltas[frame % deltas.size()] as float)
			frame += 1
		assert_gte(log.size(), SCENARIO_TICKS, label)
		for tick: int in SCENARIO_TICKS:
			assert_eq(log[tick], reference[tick], "%s tick %d" % [label, tick])
		host.stop()


## V0.9 stabilization: presentation batching and global speed cannot
## change combat outcomes at equal simulation ticks. Use the existing
## real combat fixture and per-tick state/event/rejection fingerprint.
func test_combat_trace_is_identical_at_all_supported_speeds_and_pause() -> void:
	var reference_host := SimulationHost.new()
	assert_true(reference_host.start(1, ValidationResult.new()))
	_scenario(reference_host)
	var reference: Array[String] = []
	_record(reference_host, reference)
	for index: int in SCENARIO_TICKS:
		reference_host.step()
	reference_host.stop()
	assert_eq(reference.size(), SCENARIO_TICKS)
	var saw_hit := false
	for line: String in reference:
		if "attack_hit" in line:
			saw_hit = true
	assert_true(saw_hit, "exercise actual combat, not an empty trace")
	for rate: int in [1, 2, 4]:
		var host := SimulationHost.new()
		assert_true(host.start(1, ValidationResult.new()))
		_scenario(host)
		var trace: Array[String] = []
		_record(host, trace)
		var adapter: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
		adapter.bind_host(host)
		assert_true(adapter.set_time_scale(rate))
		var frame := 0
		var paused_once := false
		while host.tick() < SCENARIO_TICKS and frame < SCENARIO_TICKS * 4:
			adapter.advance_frame(1.0 / 60.0)
			if not paused_once and host.tick() >= 120:
				var held_tick := host.tick()
				var held_count := trace.size()
				adapter.set_manual_pause(true)
				assert_eq(adapter.advance_frame(2.0), 0, "pause executes no combat")
				assert_eq(host.tick(), held_tick)
				assert_eq(trace.size(), held_count, "pause emits no simulation events")
				adapter.set_manual_pause(false)
				paused_once = true
			frame += 1
		assert_true(paused_once, "pause exercised at %dx" % rate)
		assert_eq(host.tick(), SCENARIO_TICKS, "matched authoritative tick count at %dx" % rate)
		assert_eq(trace.size(), reference.size(), "matched trace length at %dx" % rate)
		for tick: int in mini(trace.size(), reference.size()):
			assert_eq(trace[tick], reference[tick], "%dx tick %d" % [rate, tick + 1])
		host.stop()


func test_frame_work_metrics_preserve_step_and_pause_policy() -> void:
	assert_true(_adapter.set_time_scale(4))
	_adapter.process_window_frame(1.0 / 60.0, false)
	assert_eq(_adapter.last_frame_steps(), 4)
	assert_eq(_host.tick(), 4)
	assert_gte(_adapter.last_frame_work_us(), 0)
	_adapter.process_window_frame(1.0, true)
	assert_eq(_adapter.last_frame_steps(), 0)
	assert_eq(_host.tick(), 4)
	_adapter.process_window_frame(1.0, false)
	assert_eq(_adapter.last_frame_steps(), 0, "restored frame still drops its delta")
	_adapter.process_window_frame(1.0 / 60.0, false)
	assert_eq(_adapter.last_frame_steps(), 4)
	assert_eq(_host.tick(), 8)


func test_foundation_platform_observation_is_injectable() -> void:
	var platform_state := {"minimized": true}
	var adapter := SimulationClockAdapter.new(func() -> bool: return bool(platform_state["minimized"]))
	adapter.bind_host(_host)
	var initial: int = _host.tick()
	adapter._process(1.0)
	assert_eq(_host.tick(), initial, "platform minimized freezes the authoritative clock")
	platform_state["minimized"] = false
	adapter._process(1.0)
	assert_eq(_host.tick(), initial, "restore discards the suspended delta")
	adapter._process(1.0 / 60.0)
	assert_eq(_host.tick(), initial + 1)
	adapter.free()


## P0-WP12: a wall-time budget only moves when ticks run; it must not change which ticks run.
func test_step_budget_defers_steps_without_changing_the_tick_sequence() -> void:
	var reference_host := SimulationHost.new()
	assert_true(reference_host.start(1, ValidationResult.new()))
	_scenario(reference_host)
	var reference: Array[String] = []
	_record(reference_host, reference)
	for index: int in SCENARIO_TICKS:
		reference_host.step()
	reference_host.stop()
	var scenarios: Dictionary = {
		"unlimited": [0, 1.0 / 15.0],
		"one_step_per_frame": [1, 1.0 / 15.0],
		"two_steps_per_frame_at_4x": [2, 1.0 / 15.0],
		"budget_with_hitch_frames": [1, 0.5],
	}
	for label: String in scenarios:
		var host := SimulationHost.new()
		assert_true(host.start(1, ValidationResult.new()))
		_scenario(host)
		var log: Array[String] = []
		_record(host, log)
		var adapter: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
		adapter.bind_host(host)
		assert_true(adapter.set_time_scale(4))
		# Fake monotonic clock: every call costs 10 ms, so budget 5 ms stops after each first step.
		var fake_us := [0]
		var now := func() -> int:
			fake_us[0] += 10000
			return fake_us[0]
		var spec: Array = scenarios[label]
		adapter.set_frame_step_budget_us(int(spec[0]) * 10000 if int(spec[0]) > 0 else 0, now)
		var frame: int = 0
		while host.tick() < SCENARIO_TICKS and frame < 100000:
			adapter.advance_frame(spec[1] as float, true)
			frame += 1
		assert_gte(log.size(), SCENARIO_TICKS, label)
		for tick: int in SCENARIO_TICKS:
			assert_eq(log[tick], reference[tick], "%s tick %d" % [label, tick])
		host.stop()


func test_step_budget_stops_after_budget_and_carries_a_bounded_backlog() -> void:
	var fake_us := [0]
	var now := func() -> int:
		fake_us[0] += 10000
		return fake_us[0]
	assert_true(_adapter.set_time_scale(4))
	_adapter.set_frame_step_budget_us(25000, now)
	# 0.25 s * 4 = 60 steps wanted, capped to 20 by the accumulator, then cut by the budget.
	var executed: int = _adapter.advance_frame(1.0, true)
	assert_between(executed, 1, 5, "budget cut the frame well before the 20-step cap")
	assert_eq(_adapter.last_frame_deferred_steps(), 20 - executed)
	assert_eq(_host.tick(), executed, "a begun step always completes; none is skipped")
	# Backlog is bounded to two frames of speed (8 steps), never the whole 20.
	var next: int = _adapter.advance_frame(0.0001, true)
	assert_lte(next + _adapter.last_frame_deferred_steps(), 8 + 1)


func test_budget_is_off_by_zero_and_never_starves_the_first_step() -> void:
	var fake_us := [0]
	var now := func() -> int:
		fake_us[0] += 1000000
		return fake_us[0]
	_adapter.set_frame_step_budget_us(1, now)
	assert_eq(_adapter.advance_frame(1.0 / 30.0, true), 1, "first step runs even when the budget is already spent")
	_adapter.set_frame_step_budget_us(0, now)
	assert_eq(_adapter.advance_frame(2.0, true), 5)
	assert_eq(_adapter.last_frame_deferred_steps(), 0)
