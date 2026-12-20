class_name SimulationClockAdapter
extends Node
## Godot clock adapter: the sole normal step source for the SimulationHost (F03-AC03). It only
## converts frame deltas into fixed steps (FixedStepAccumulator, D16) and applies the pause
## policy: manual pause stays until cleared; ordinary focus loss checkpoints but keeps simulation
## running. OS minimize auto-pauses and restores without catch-up. Paused frames run no steps and clear the accumulator. Emits
## checkpoint_requested on focus loss and on a close request (D16; persistence is F13).

const DEFAULT_FRAME_STEP_BUDGET_US: int = 24000

signal checkpoint_requested(reason: StringName)
signal frame_advanced(interpolation: float)

const REASON_FOCUS_LOST: StringName = &"focus_lost"
const REASON_QUIT_REQUESTED: StringName = &"quit_requested"

var _host: SimulationHost
var _accumulator := FixedStepAccumulator.new()
var _manual_pause: bool = false
var _minimized: bool = false
var _focus_loss_active: bool = false
# Measurements from the last process_window_frame call. Includes synchronous
# stepped observers, not just the pure combat core. Never changes step policy.
var _last_frame_steps: int = 0
var _last_frame_work_us: int = 0
var _minimized_query: Callable
# Wall-time guard (P0-WP12): once the steps already run in one rendered frame used this much wall
# time, the rest of that frame's steps wait for the next frame. The tick sequence never changes,
# only when ticks run. 0 disables the guard. A step that has begun always completes.
var _frame_step_budget_us: int = DEFAULT_FRAME_STEP_BUDGET_US
var _now_us: Callable = Callable()
var _last_frame_deferred: int = 0


## The platform may supply its own window/suspend observation. The default
## preserves desktop behavior; no OS state is required by explicit-step tests.
func _init(minimized_query: Callable = Callable()) -> void:
	_minimized_query = minimized_query


func last_frame_steps() -> int:
	return _last_frame_steps


func last_frame_work_us() -> int:
	return _last_frame_work_us


## Steps granted to the last frame but postponed by the wall-time budget.
func last_frame_deferred_steps() -> int:
	return _last_frame_deferred


## `now_us` is an optional monotonic microsecond source (tests); default is the engine clock.
func set_frame_step_budget_us(budget_us: int, now_us: Callable = Callable()) -> void:
	_frame_step_budget_us = maxi(0, budget_us)
	_now_us = now_us


func _ticks_us() -> int:
	return int(_now_us.call()) if _now_us.is_valid() else Time.get_ticks_usec()


func _weapon_writer_holds_clock() -> bool:
	return _host != null and _host.weapon_rebind_in_progress()


func bind_host(host: SimulationHost) -> void:
	if _weapon_writer_holds_clock():
		return
	_host = host
	_accumulator.clear()


func is_paused() -> bool:
	return _manual_pause or _minimized


func set_manual_pause(paused: bool) -> void:
	if _weapon_writer_holds_clock():
		return
	_manual_pause = paused
	if is_paused():
		_accumulator.clear()


func set_time_scale(scale: int, w1: bool = false) -> bool:
	if _weapon_writer_holds_clock():
		return false
	return _accumulator.set_time_scale(scale, w1)


func time_scale() -> int:
	return _accumulator.time_scale()


## Ordinary window focus loss: checkpoint once for the loss, but keep simulation running.
func notify_focus_lost() -> void:
	if not _focus_loss_active and not _weapon_writer_holds_clock():
		checkpoint_requested.emit(REASON_FOCUS_LOST)
		_focus_loss_active = true


## Focus regained: focus bookkeeping only; minimized state controls auto-pause.
func notify_focus_regained() -> void:
	if not _weapon_writer_holds_clock():
		_focus_loss_active = false


## OS minimize: auto-pause. A real focus-out notification owns the checkpoint.
func notify_minimized() -> void:
	if _weapon_writer_holds_clock():
		return
	_minimized = true
	_accumulator.clear()


## OS restore: clear minimize pause regardless of which window currently has focus.
func notify_window_restored() -> void:
	if _weapon_writer_holds_clock():
		return
	_minimized = false
	_accumulator.clear()


## One rendered frame. Returns the number of host steps run (0 while paused or not running).
## `use_budget` applies the wall-time guard; only the engine frame callback (_process) sets it,
## so explicit-step callers and tests keep exact steps-per-delta semantics.
func advance_frame(frame_delta: float, use_budget: bool = false) -> int:
	if _host == null or not _host.is_running() or _weapon_writer_holds_clock():
		return 0
	if is_paused():
		_accumulator.clear()
		return 0
	_last_frame_deferred = 0
	var steps: int = _accumulator.advance(frame_delta)
	var executed: int = 0
	var budget_us: int = _frame_step_budget_us if use_budget else 0
	var begin_us: int = _ticks_us() if budget_us > 0 else 0
	for index: int in steps:
		if is_paused() or _host == null or not _host.is_running():
			_accumulator.clear()
			break
		if executed > 0 and budget_us > 0 and _ticks_us() - begin_us >= budget_us:
			_last_frame_deferred = steps - executed
			_accumulator.defer_steps(_last_frame_deferred)
			break
		_host.step()
		executed += 1
	return executed


func _process(delta: float) -> void:
	var minimized: bool = bool(_minimized_query.call()) if _minimized_query.is_valid() else DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	process_window_frame(delta, minimized, true)


## Processes one window state transition. Kept explicit so restore-frame backlog policy is testable.
## `use_budget` is set only by the engine frame callback (_process); explicit callers and tests that
## drive frames by hand stay independent of wall-clock speed.
func process_window_frame(delta: float, minimized: bool, use_budget: bool = false) -> void:
	if _weapon_writer_holds_clock():
		return
	var restored_this_frame := false
	if minimized and not _minimized:
		notify_minimized()
	elif not minimized and _minimized:
		notify_window_restored()
		restored_this_frame = true
	var start_us: int = Time.get_ticks_usec()
	_last_frame_steps = advance_frame(0.0 if restored_this_frame else delta, use_budget)
	_last_frame_work_us = Time.get_ticks_usec() - start_us
	if frame_advanced.has_connections():
		var interpolation := 1.0 if is_paused() else clampf(_accumulator.accumulated() / CombatConstants.DT, 0.0, 1.0)
		frame_advanced.emit(interpolation)


## Semantic close request; platform adapters do not touch the save store directly.
func notify_close_requested() -> void:
	if not _weapon_writer_holds_clock():
		checkpoint_requested.emit(REASON_QUIT_REQUESTED)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			notify_focus_lost()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			notify_focus_regained()
		NOTIFICATION_WM_CLOSE_REQUEST:
			notify_close_requested()
