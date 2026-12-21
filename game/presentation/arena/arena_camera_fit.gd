class_name ArenaCameraFit
extends RefCounted
## Presentation-only camera for the arena view: holds the scale and position that the view should
## show and eases between fits instead of snapping. MvpMain computes the target fit (it depends on
## the layout and on the boss-safe envelope) and feeds it here; this class only interpolates.
##
## - The first fit, a fit after reset() and any fit requested without `animate` while idle snap.
## - A fit requested with `animate` starts an ease-in-out tween from whatever is currently shown, so
##   a change that arrives mid-tween never jumps.
## - A fit requested without `animate` while a tween runs (a window resize, a layout rebuild) only
##   re-aims the running tween at the new target and keeps its remaining time.
## - reset() forgets the shown fit, so the next fit snaps (leaving combat, a new run).
## It never reads or writes simulation state and uses wall-clock deltas only.

const DURATION: float = 0.7
## Frames longer than this (a hitch) advance the tween by this much only.
const MAX_STEP: float = 0.1

var _has_value: bool = false
var _scale: float = 1.0
var _position: Vector2 = Vector2.ZERO
var _from_scale: float = 1.0
var _from_position: Vector2 = Vector2.ZERO
var _target_scale: float = 1.0
var _target_position: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _duration: float = 0.0


func has_value() -> bool:
	return _has_value


func is_animating() -> bool:
	return _duration > 0.0


func current_scale() -> float:
	return _scale


func current_position() -> Vector2:
	return _position


func target_scale() -> float:
	return _target_scale


func target_position() -> Vector2:
	return _target_position


## Forgets the shown fit: the next retarget() snaps, whatever `animate` says.
func reset() -> void:
	_has_value = false
	_duration = 0.0
	_elapsed = 0.0


## Aims at a new fit. Returns true when what is shown changed in this call (a snap).
func retarget(new_scale: float, new_position: Vector2, animate: bool) -> bool:
	if not _has_value:
		return _snap(new_scale, new_position)
	var same_target: bool = is_equal_approx(new_scale, _target_scale) and new_position.is_equal_approx(_target_position)
	if is_animating():
		if same_target:
			return false
		_begin(new_scale, new_position, DURATION if animate else maxf(DURATION - _elapsed, 0.05))
		return false
	if same_target:
		return false
	if not animate:
		return _snap(new_scale, new_position)
	_begin(new_scale, new_position, DURATION)
	return false


## Moves the shown fit along its tween. Returns true while something changed.
func advance(delta: float) -> bool:
	if not is_animating():
		return false
	_elapsed += clampf(delta, 0.0, MAX_STEP)
	if _elapsed >= _duration:
		_snap(_target_scale, _target_position)
		return true
	var weight: float = ease_in_out(_elapsed / _duration)
	_scale = lerpf(_from_scale, _target_scale, weight)
	_position = _from_position.lerp(_target_position, weight)
	return true


## Scale that fits `bounds` (arena-local) inside `zone` (screen), never above native size 1.0.
static func fit_scale(zone: Rect2, bounds: Rect2, min_scale: float) -> float:
	var fitted: float = minf(zone.size.x / bounds.size.x, zone.size.y / bounds.size.y)
	return clampf(fitted, min_scale, 1.0)


## View position that centres `bounds` in `zone` at `view_scale`.
static func fit_position(zone: Rect2, bounds: Rect2, view_scale: float) -> Vector2:
	return zone.get_center() - bounds.get_center() * view_scale


## Cubic ease-in-out on 0..1.
static func ease_in_out(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	if x < 0.5:
		return 4.0 * x * x * x
	var y: float = -2.0 * x + 2.0
	return 1.0 - y * y * y * 0.5


func _begin(new_scale: float, new_position: Vector2, duration: float) -> void:
	_from_scale = _scale
	_from_position = _position
	_target_scale = new_scale
	_target_position = new_position
	_elapsed = 0.0
	_duration = duration


func _snap(new_scale: float, new_position: Vector2) -> bool:
	_has_value = true
	_scale = new_scale
	_position = new_position
	_from_scale = new_scale
	_from_position = new_position
	_target_scale = new_scale
	_target_position = new_position
	_elapsed = 0.0
	_duration = 0.0
	return true
