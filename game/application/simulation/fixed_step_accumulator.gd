class_name FixedStepAccumulator
extends RefCounted
## D11-a/D16 frame-delta to fixed-step conversion, pure and engine-free.
## acc += min(frame_delta, 0.25) * time_scale; run whole dt steps up to 5 * time_scale per
## frame; discard any remaining whole-step backlog (acc = fmod(acc, dt)); never bank it.

const MAX_FRAME_DELTA: float = 0.25
const BASE_MAX_STEPS_PER_FRAME: int = 5
const ALLOWED_TIME_SCALES: Array[int] = [1, 2, 4]

var _accumulator: float = 0.0
var _time_scale: int = 1


func time_scale() -> int:
	return _time_scale


## Returns false (unchanged) when the scale is not one of {1, 2, 4}.
func set_time_scale(scale: int) -> bool:
	if not ALLOWED_TIME_SCALES.has(scale):
		return false
	_time_scale = scale
	return true


func max_steps_per_frame() -> int:
	return BASE_MAX_STEPS_PER_FRAME * _time_scale


func accumulated() -> float:
	return _accumulator


func clear() -> void:
	_accumulator = 0.0


## Number of fixed steps to run for this frame. Non-finite or non-positive deltas add nothing.
func advance(frame_delta: float) -> int:
	if not is_finite(frame_delta) or frame_delta <= 0.0:
		return 0
	_accumulator += minf(frame_delta, MAX_FRAME_DELTA) * float(_time_scale)
	var steps: int = 0
	var limit: int = max_steps_per_frame()
	while _accumulator >= CombatConstants.DT and steps < limit:
		_accumulator -= CombatConstants.DT
		steps += 1
	if _accumulator >= CombatConstants.DT:
		_accumulator = fmod(_accumulator, CombatConstants.DT)
	return steps
