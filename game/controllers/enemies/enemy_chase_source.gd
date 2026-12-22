class_name EnemyChaseSource
extends IntentSource
## Enemy controller (D15-d/g): every living enemy acquires a living player-team target with
## TargetPolicy.any() (sticky, host-owned), moves toward it and attacks once cooldown is 0.
## Movement stop distance, reach, cooldown and damage are all resolved by the F03 host; this
## class only emits intents. Out-of-reach attack intents are rejected by the host without side
## effect, so submitting while still approaching is harmless. No target: Idle (no intent).
## Per-actor sequences strictly increase through one counter owned by this source instance.
##
## A definition with authored hold_range data (N12) keeps its preferred band instead of
## chasing. Closing inside `retreat_below` holds its fire while it backs off, for at most
## `retreat_limit_ticks`; then it stands and fires. The episode ends once the target is back
## at `preferred_min` or farther.

var _sequence: int = 0
var _target_policy := TargetPolicy.any()
var _hold_ranges: Dictionary
var _arena_half_extents: Vector2 = ArenaDefinition.fixture().half_extents
## actor id -> ticks spent in the current retreat episode; rebuilt each step.
var _retreats: Dictionary[int, int] = {}


func _init(hold_ranges: Dictionary = EnemyArchetypeContent.hold_ranges()) -> void:
	_hold_ranges = hold_ranges.duplicate(true)


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	var retreats: Dictionary[int, int] = {}
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team != Combatant.Team.ENEMY or entry.actor.hp <= 0:
			continue
		var self_ref: ActorRef = entry.actor.actor
		var target: ActorRef = query.acquire_target(self_ref, _target_policy)
		if target.is_none():
			continue
		if _hold_ranges.has(entry.actor.definition_id):
			_hold(batch, entry, snapshot.find(target), _hold_ranges[entry.actor.definition_id], retreats)
			continue
		_sequence += 1
		batch.moves.append(MoveIntent.toward_target(_sequence, self_ref, target))
		if entry.cooldown_ticks == 0:
			_sequence += 1
			batch.attacks.append(AttackIntent.create(_sequence, self_ref, target))
	_retreats = retreats
	return batch


func _hold(batch: IntentBatch, entry: CombatantSnapshot, target: CombatantSnapshot,
		data: Dictionary, retreats: Dictionary[int, int]) -> void:
	if target == null:
		return
	var self_ref: ActorRef = entry.actor.actor
	var distance := entry.actor.position.distance_to(target.actor.position)
	var limit: int = data["retreat_limit_ticks"]
	var used: int = _retreats.get(self_ref.actor_id, -1)
	if used >= 0 and distance >= float(data["preferred_min"]) - HoldRange.EPS:
		used = -1
	if used < 0 and distance < float(data["retreat_below"]):
		used = 0
	if used < limit:
		var move := HoldRange.plan(_sequence + 1, self_ref, entry.actor.position, target.actor.actor,
			target.actor.position, data["preferred_min"], data["preferred_max"], _arena_half_extents,
			Vector2.ZERO, _arena_half_extents.length(), entry.actor.move_speed_units_per_second)
		if move != null:
			_sequence += 1
			batch.moves.append(move)
	var retreating := used >= 0 and used < limit
	if retreating:
		used += 1
	elif entry.cooldown_ticks == 0 and TargetSelector.within_reach(entry.actor.position,
			target.actor.position, entry.attack_range):
		_sequence += 1
		batch.attacks.append(AttackIntent.create(_sequence, self_ref, target.actor.actor))
	if used >= 0:
		retreats[self_ref.actor_id] = used
