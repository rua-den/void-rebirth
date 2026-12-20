class_name GroundZone
extends RefCounted
## N6 detached lingering-area schedule. Membership is recomputed on every pulse;
## this class schedules/query targets but never mutates HP, status or resources.

var _identity: StringName = &""
var _shape: ImpactShape
var _source: ActorRef = ActorRef.none()
var _attempt_id: int = 0
var _start_tick: int = 0
var _duration_ticks: int = 0
var _pulse_interval_ticks: int = 0
var _canceled := false
var _pulses: Dictionary = {}

static func create(p_identity: StringName, p_shape: ImpactShape, p_source: ActorRef, p_attempt_id: int,
		p_start_tick: int, p_duration_ticks: int, p_pulse_interval_ticks: int) -> GroundZone:
	if p_shape == null or p_source == null or p_source.is_none() or p_identity == &"":
		return null
	var result := GroundZone.new()
	result._identity = p_identity
	result._shape = p_shape.duplicate_shape()
	result._source = p_source.duplicate_ref()
	result._attempt_id = p_attempt_id
	result._start_tick = p_start_tick
	result._duration_ticks = p_duration_ticks
	result._pulse_interval_ticks = p_pulse_interval_ticks
	return result if result.is_valid() else null

func is_valid() -> bool:
	return _start_tick >= 0 and _duration_ticks > 0 and _pulse_interval_ticks > 0 \
		and _duration_ticks <= ActionTiming.MAX_BASE_TICKS and _attempt_id >= 0 \
		and _source != null and not _source.is_none() and _shape != null and _shape.is_valid()

func pulse_due(tick: int, p_attempt_id: int = -1) -> bool:
	if not is_valid() or _canceled or (p_attempt_id >= 0 and not matches_attempt(p_attempt_id)) \
		or tick <= _start_tick or tick > _start_tick + _duration_ticks:
		return false
	if (tick - _start_tick) % _pulse_interval_ticks != 0 or _pulses.has(tick):
		return false
	return true

func pulse_targets(tick: int, candidates: Array, source_team: int, max_targets: int, generation: int = -1,
		p_attempt_id: int = -1) -> Array[ActorRef]:
	if generation >= 0 and generation != _source.generation:
		return []
	if not pulse_due(tick, p_attempt_id):
		return []
	_pulses[tick] = true
	return _shape.select_targets(candidates, source_team, max_targets, _source.generation)

func cancel() -> void:
	_canceled = true

func matches_attempt(p_attempt_id: int) -> bool:
	return is_valid() and not _canceled and _attempt_id == p_attempt_id

func pulse_count() -> int:
	return _pulses.size()

func get_identity() -> StringName:
	return _identity

func get_shape() -> ImpactShape:
	return _shape.duplicate_shape()

func duplicate_zone() -> GroundZone:
	var copy := GroundZone.create(_identity, _shape, _source, _attempt_id, _start_tick, _duration_ticks, _pulse_interval_ticks)
	if copy != null:
		copy._pulses = _pulses.duplicate()
		if _canceled:
			copy.cancel()
	return copy

func get_source() -> ActorRef:
	return _source.duplicate_ref()

func get_attempt_id() -> int:
	return _attempt_id

func get_start_tick() -> int:
	return _start_tick

func get_duration_ticks() -> int:
	return _duration_ticks

func get_pulse_interval_ticks() -> int:
	return _pulse_interval_ticks

func is_canceled() -> bool:
	return _canceled
