class_name SimulationClockAdapter
extends Node
## Godot clock adapter: the sole normal step source for the SimulationHost (F03-AC03). It only
## converts frame deltas into fixed steps (FixedStepAccumulator, D16) and applies the pause
## policy: manual pause stays until cleared; ordinary focus loss checkpoints but keeps simulation
## running. OS minimize auto-pauses and restores without catch-up. Paused frames run no steps and clear the accumulator. Emits
## checkpoint_requested on focus loss and on a close request (D16; persistence is F13).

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


## The platform may supply its own window/suspend observation. The default
## preserves desktop behavior; no OS state is required by explicit-step tests.
func _init(minimized_query: Callable = Callable()) -> void:
	_minimized_query = minimized_query


func last_frame_steps() -> int:
	return _last_frame_steps


func last_frame_work_us() -> int:
	return _last_frame_work_us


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
func advance_frame(frame_delta: float) -> int:
	if _host == null or not _host.is_running() or _weapon_writer_holds_clock():
		return 0
	if is_paused():
		_accumulator.clear()
		return 0
	var steps: int = _accumulator.advance(frame_delta)
	var executed: int = 0
	for index: int in steps:
		if is_paused() or _host == null or not _host.is_running():
			_accumulator.clear()
			break
		_host.step()
		executed += 1
	return executed


func _process(delta: float) -> void:
	var minimized: bool = bool(_minimized_query.call()) if _minimized_query.is_valid() else DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	process_window_frame(delta, minimized)


## Processes one window state transition. Kept explicit so restore-frame backlog policy is testable.
func process_window_frame(delta: float, minimized: bool) -> void:
	if _weapon_writer_holds_clock():
		return
	var restored_this_frame := false
	if minimized and not _minimized:
		notify_minimized()
	elif not minimized and _minimized:
		notify_window_restored()
		restored_this_frame = true
	var start_us: int = Time.get_ticks_usec()
	_last_frame_steps = advance_frame(0.0 if restored_this_frame else delta)
	_last_frame_work_us = Time.get_ticks_usec() - start_us
	if frame_advanced.has_connections():
		var interpolation := 1.0 if is_paused() else _accumulator.accumulated() / CombatConstants.DT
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
