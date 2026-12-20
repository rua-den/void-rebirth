class_name GroundZone
extends RefCounted
## N6 detached lingering-area schedule. Membership is recomputed on every pulse;
## this class schedules/query targets but never mutates HP, status or resources.

var identity: StringName = &""
var shape: ImpactShape
var source: ActorRef = ActorRef.none()
var attempt_id: int = 0
var start_tick: int = 0
var duration_ticks: int = 0
var pulse_interval_ticks: int = 0
var canceled := false
var _pulses: Dictionary = {}

static func create(p_identity: StringName, p_shape: ImpactShape, p_source: ActorRef, p_attempt_id: int,
		p_start_tick: int, p_duration_ticks: int, p_pulse_interval_ticks: int) -> GroundZone:
	if p_shape == null or p_source == null or p_source.is_none() or p_identity == &"":
		return null
	var result := GroundZone.new()
	result.identity = p_identity
	result.shape = p_shape.duplicate_shape()
	result.source = p_source.duplicate_ref()
	result.attempt_id = p_attempt_id
	result.start_tick = p_start_tick
	result.duration_ticks = p_duration_ticks
	result.pulse_interval_ticks = p_pulse_interval_ticks
	return result if result.is_valid() else null

func is_valid() -> bool:
	return start_tick >= 0 and duration_ticks > 0 and pulse_interval_ticks > 0 \
		and duration_ticks <= ActionTiming.MAX_BASE_TICKS and attempt_id >= 0 \
		and source != null and not source.is_none() and shape != null and shape.is_valid()

func pulse_due(tick: int) -> bool:
	if not is_valid() or canceled or tick <= start_tick or tick > start_tick + duration_ticks:
		return false
	if (tick - start_tick) % pulse_interval_ticks != 0 or _pulses.has(tick):
		return false
	return true

func pulse_targets(tick: int, candidates: Array, source_team: int, max_targets: int, generation: int = -1) -> Array[ActorRef]:
	if not pulse_due(tick):
		return []
	_pulses[tick] = true
	return shape.select_targets(candidates, source_team, max_targets, generation)

func cancel() -> void:
	canceled = true

func matches_attempt(p_attempt_id: int) -> bool:
	return is_valid() and not canceled and attempt_id == p_attempt_id

func pulse_count() -> int:
	return _pulses.size()
