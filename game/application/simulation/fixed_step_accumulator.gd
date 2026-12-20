class_name FixedStepAccumulator
extends RefCounted
## D11-a/D16 frame-delta to fixed-step conversion, pure and engine-free.
## acc += min(frame_delta, 0.25) * time_scale; run whole dt steps up to 5 * time_scale per
## frame; discard any remaining whole-step backlog (acc = fmod(acc, dt)); never bank it.

const MAX_FRAME_DELTA: float = 0.25
const BASE_MAX_STEPS_PER_FRAME: int = 5
## Backlog carried across frames after a wall-time budget stop, in steps per unit of speed.
const MAX_CARRY_STEPS_PER_SPEED_UNIT: int = 2
const ALLOWED_TIME_SCALES: Array[int] = [1, 2, 4]
const W1_TIME_SCALES: Array[int] = [1, 2, 3, 4]

var _accumulator: float = 0.0
var _time_scale: int = 1


func time_scale() -> int:
	return _time_scale


## W1 has an additional 3× playback choice; stock clocks still use {1, 2, 4}.
static func supported_time_scales(w1: bool = false) -> Array[int]:
	return W1_TIME_SCALES.duplicate() if w1 else ALLOWED_TIME_SCALES.duplicate()


## Returns false (unchanged) when the selected playback policy does not allow the scale.
func set_time_scale(scale: int, w1: bool = false) -> bool:
	if not supported_time_scales(w1).has(scale):
		return false
	_time_scale = scale
	return true


func max_steps_per_frame() -> int:
	return BASE_MAX_STEPS_PER_FRAME * _time_scale


func accumulated() -> float:
	return _accumulator


func clear() -> void:
	_accumulator = 0.0


## Returns whole steps that were granted but not run (wall-time budget) to the accumulator so they
## run on the next frame. The carried backlog is bounded to one frame of steps at the current speed;
## anything beyond that is dropped so a machine that cannot keep up runs slower instead of spiralling.
func defer_steps(count: int) -> void:
	if count <= 0:
		return
	var carry_limit: float = float(_time_scale) * CombatConstants.DT * float(MAX_CARRY_STEPS_PER_SPEED_UNIT)
	_accumulator = minf(_accumulator + float(count) * CombatConstants.DT, maxf(carry_limit, _accumulator))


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
