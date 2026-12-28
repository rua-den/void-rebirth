class_name TelegraphedImpact
extends RefCounted
## N1 schedule/read-model primitive. Querying a telegraph is detached from damage;
## only the fixed impact tick can be consumed, and it can be consumed once.

const MIN_WARNING_TICKS := 30
const MIN_BOSS_WARNING_TICKS := 45
## V101-D52: the warning minimums protect the player; a player source only needs one tick.
const MIN_PLAYER_WARNING_TICKS := 1

var _identity: StringName = &""
var _shape: ImpactShape
var _source: ActorRef = ActorRef.none()
var _attempt_id: int = 0
var _warning_tick: int = 0
var _impact_tick: int = 0
var _boss: bool = false
var _harmless_move: bool = false
var _source_team: Combatant.Team = Combatant.Team.ENEMY
var _canceled: bool = false
var _emitted := false

static func create(p_identity: StringName, p_shape: ImpactShape, p_source: ActorRef, p_attempt_id: int,
		p_warning_tick: int, p_impact_tick: int, p_boss: bool = false,
		p_source_team: Combatant.Team = Combatant.Team.ENEMY, harmless_move: bool = false) -> TelegraphedImpact:
	if p_shape == null or p_source == null or p_source.is_none() or p_identity == &"":
		return null
	var result := TelegraphedImpact.new()
	result._identity = p_identity
	result._shape = p_shape.duplicate_shape()
	result._source = p_source.duplicate_ref()
	result._attempt_id = p_attempt_id
	result._warning_tick = p_warning_tick
	result._impact_tick = p_impact_tick
	result._boss = p_boss
	result._harmless_move = harmless_move
	result._source_team = p_source_team
	return result if result.is_valid() else null

static func minimum_warning_ticks(source_team: Combatant.Team, boss: bool) -> int:
	if source_team == Combatant.Team.PLAYER:
		return MIN_PLAYER_WARNING_TICKS
	return MIN_BOSS_WARNING_TICKS if boss else MIN_WARNING_TICKS

func is_valid() -> bool:
	var minimum := 20 if _harmless_move and not _boss else minimum_warning_ticks(_source_team, _boss)
	return _warning_tick >= 0 and _impact_tick > _warning_tick and _impact_tick - _warning_tick >= minimum \
		and _attempt_id >= 0 and _source != null and not _source.is_none() and _shape != null and _shape.is_valid()

func warning_is_due(tick: int) -> bool:
	return is_valid() and not _canceled and tick == _warning_tick

func impact_is_due_once(tick: int) -> bool:
	if not is_valid() or _canceled or _emitted or tick != _impact_tick:
		return false
	_emitted = true
	return true

func cancel() -> void:
	_canceled = true

func matches_attempt(p_attempt_id: int) -> bool:
	return is_valid() and not _canceled and _attempt_id == p_attempt_id

func query_targets(candidates: Array, source_team: int, max_targets: int, generation: int = -1,
		p_attempt_id: int = -1) -> Array[ActorRef]:
	if not is_valid() or _canceled or (p_attempt_id >= 0 and not matches_attempt(p_attempt_id)):
		return []
	if generation >= 0 and generation != _source.generation:
		return []
	return _shape.select_targets(candidates, source_team, max_targets, _source.generation)

func get_identity() -> StringName:
	return _identity

## A newly occupied dash landing may only shorten the original segment.
func shorten_line(distance: float) -> void:
	if not _emitted and not _canceled and _shape.kind == ImpactShape.Kind.LINE \
			and distance > 0.0 and distance < _shape.range_units:
		_shape.range_units = distance


func get_shape() -> ImpactShape:
	return _shape.duplicate_shape()

## V101-D52: a later impact of the same cast. Identity, warning and frozen shape are kept;
## the new fixed tick is unconsumed. Null for a canceled schedule or a tick that is not later.
## V101-D79: a following action hands in the shape it placed for this impact.
func repeat_at(tick: int, placed: ImpactShape = null) -> TelegraphedImpact:
	if _canceled or tick <= _impact_tick:
		return null
	return TelegraphedImpact.create(_identity, _shape if placed == null else placed, _source, _attempt_id,
		_warning_tick, tick, _boss, _source_team, _harmless_move)

func duplicate_impact() -> TelegraphedImpact:
	var copy := TelegraphedImpact.create(_identity, _shape, _source, _attempt_id, _warning_tick, _impact_tick, _boss,
		_source_team, _harmless_move)
	if copy != null:
		copy._emitted = _emitted
		if _canceled:
			copy.cancel()
	return copy

func get_source() -> ActorRef:
	return _source.duplicate_ref()

func get_attempt_id() -> int:
	return _attempt_id

func get_warning_tick() -> int:
	return _warning_tick

func get_impact_tick() -> int:
	return _impact_tick

func is_boss() -> bool:
	return _boss

func is_canceled() -> bool:
	return _canceled
