class_name TelegraphedImpact
extends RefCounted
## N1 schedule/read-model primitive. Querying a telegraph is detached from damage;
## only the fixed impact tick can be consumed, and it can be consumed once.

const MIN_WARNING_TICKS := 30
const MIN_BOSS_WARNING_TICKS := 45

var identity: StringName = &""
var shape: ImpactShape
var source: ActorRef = ActorRef.none()
var attempt_id: int = 0
var warning_tick: int = 0
var impact_tick: int = 0
var boss: bool = false
var canceled: bool = false
var _emitted := false

static func create(p_identity: StringName, p_shape: ImpactShape, p_source: ActorRef, p_attempt_id: int,
		p_warning_tick: int, p_impact_tick: int, p_boss: bool = false) -> TelegraphedImpact:
	if p_shape == null or p_source == null or p_source.is_none() or p_identity == &"":
		return null
	var result := TelegraphedImpact.new()
	result.identity = p_identity
	result.shape = p_shape.duplicate_shape()
	result.source = p_source.duplicate_ref()
	result.attempt_id = p_attempt_id
	result.warning_tick = p_warning_tick
	result.impact_tick = p_impact_tick
	result.boss = p_boss
	return result if result.is_valid() else null

func is_valid() -> bool:
	var minimum := MIN_BOSS_WARNING_TICKS if boss else MIN_WARNING_TICKS
	return warning_tick >= 0 and impact_tick > warning_tick and impact_tick - warning_tick >= minimum \
		and attempt_id >= 0 and source != null and not source.is_none() and shape != null and shape.is_valid()

func warning_is_due(tick: int) -> bool:
	return is_valid() and not canceled and tick == warning_tick

func impact_is_due_once(tick: int) -> bool:
	if not is_valid() or canceled or _emitted or tick != impact_tick:
		return false
	_emitted = true
	return true

func cancel() -> void:
	canceled = true

func matches_attempt(p_attempt_id: int) -> bool:
	return is_valid() and not canceled and attempt_id == p_attempt_id

func query_targets(candidates: Array, source_team: int, max_targets: int, generation: int = -1) -> Array[ActorRef]:
	if not is_valid() or canceled:
		return []
	return shape.select_targets(candidates, source_team, max_targets, generation)
