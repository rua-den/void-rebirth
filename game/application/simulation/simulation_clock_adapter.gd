class_name SimulationClockAdapter
extends Node
## Godot clock adapter: the sole normal step source for the SimulationHost (F03-AC03). It only
## converts frame deltas into fixed steps (FixedStepAccumulator, D16) and applies the pause
## policy: manual pause stays until cleared; focus loss or minimize auto-pauses and focus regain
## resumes without catch-up. Paused frames run no steps and clear the accumulator. Emits
## checkpoint_requested on focus loss and on a close request (D16; persistence is F13).

signal checkpoint_requested(reason: StringName)
signal frame_advanced(interpolation: float)

const REASON_FOCUS_LOST: StringName = &"focus_lost"
const REASON_QUIT_REQUESTED: StringName = &"quit_requested"

var _host: SimulationHost
var _accumulator := FixedStepAccumulator.new()
var _manual_pause: bool = false
var _auto_pause: bool = false
var _focus_flag_is_clear: bool = true
var _was_minimized: bool = false


func bind_host(host: SimulationHost) -> void:
	_host = host
	_accumulator.clear()


func is_paused() -> bool:
	return _manual_pause or _auto_pause


func set_manual_pause(paused: bool) -> void:
	_manual_pause = paused
	if is_paused():
		_accumulator.clear()


func set_time_scale(scale: int) -> bool:
	return _accumulator.set_time_scale(scale)


func time_scale() -> int:
	return _accumulator.time_scale()


## Window focus lost or minimized.
func notify_focus_lost() -> void:
	if not _auto_pause:
		checkpoint_requested.emit(REASON_FOCUS_LOST)
	_auto_pause = true
	_accumulator.clear()


## Focus regained: auto-pause ends; a manual pause stays.
func notify_focus_regained() -> void:
	_auto_pause = false
	_accumulator.clear()


## One rendered frame. Returns the number of host steps run (0 while paused or not running).
func advance_frame(frame_delta: float) -> int:
	if _host == null or not _host.is_running():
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
	var minimized: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
	if minimized and not _was_minimized:
		_was_minimized = true
		if not _auto_pause:
			notify_focus_lost()
	elif not minimized and _was_minimized:
		_was_minimized = false
		if _focus_flag_is_clear:
			notify_focus_regained()
	advance_frame(delta)
	if frame_advanced.has_connections():
		var interpolation := 1.0 if is_paused() else _accumulator.accumulated() / CombatConstants.DT
		frame_advanced.emit(interpolation)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_focus_flag_is_clear = false
			notify_focus_lost()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_focus_flag_is_clear = true
			if not _was_minimized:
				notify_focus_regained()
		NOTIFICATION_WM_CLOSE_REQUEST:
			checkpoint_requested.emit(REASON_QUIT_REQUESTED)
