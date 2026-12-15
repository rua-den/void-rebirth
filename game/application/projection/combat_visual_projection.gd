class_name CombatVisualProjection
extends RefCounted
## Presentation-only value projection of ordered resolved combat events.
## The application owns attempt validation; this object has no simulation host,
## scene nodes, gameplay mutations or presentation timing authority.

var _positions: Dictionary = {}
var _last_tick: int = -1


func prime(snapshot: SimulationSnapshot) -> void:
	_positions = actor_positions(snapshot)


func clear() -> void:
	_positions.clear()
	_last_tick = -1


func clear_positions() -> void:
	_positions.clear()


func positions_empty() -> bool:
	return _positions.is_empty()


func prepare(result: StepResult, terminal: bool, snapshot: SimulationSnapshot) -> Array[Dictionary]:
	if result.tick <= _last_tick:
		return []
	_last_tick = result.tick
	var positions: Dictionary = actor_positions(snapshot)
	var rows: Array[Dictionary] = resolved_events(result, positions, _positions)
	_positions = {} if terminal else positions
	return rows


static func actor_positions(snapshot: SimulationSnapshot) -> Dictionary:
	var positions: Dictionary = {}
	for entry: CombatantSnapshot in snapshot.actors:
		positions[entry.actor.actor.actor_id] = entry.actor.position
	return positions


## Projection only: no mutable ActorRef, SimEvent or domain state escapes through this signal.
static func resolved_events(result: StepResult, positions: Dictionary = {}, previous_positions: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if result == null:
		return rows
	for event: SimEvent in result.events:
		if event == null or event.actor == null or event.actor.is_none():
			continue
		if event.attempt_id != result.attempt_id or event.character_id != result.character_id or event.actor.generation != result.generation:
			continue
		if event.type != SimEvent.ATTACK_HIT and event.type != SimEvent.ACTOR_DIED:
			continue
		if event.type == SimEvent.ATTACK_HIT and (event.other_actor == null or event.other_actor.is_none() or event.other_actor.generation != result.generation):
			continue
		var row: Dictionary = {
			"type": event.type,
			"generation": result.generation,
			"attempt_id": event.attempt_id,
			"character_id": event.character_id,
			"event_id": event.event_id,
			"tick": event.tick,
			"actor_id": event.actor.actor_id,
		}
		_add_visual_anchor(row, "actor", event.actor.actor_id, positions, previous_positions)
		if event.type == SimEvent.ATTACK_HIT:
			row["target_id"] = event.other_actor.actor_id
			row["formula_damage"] = event.amount
			_add_visual_anchor(row, "target", event.other_actor.actor_id, positions, previous_positions)
		row.make_read_only()
		rows.append(row)
	rows.make_read_only()
	return rows


static func _add_visual_anchor(row: Dictionary, subject: String, actor_id: int, positions: Dictionary, previous_positions: Dictionary) -> void:
	if positions.has(actor_id):
		row[subject + "_position"] = positions[actor_id]
		row[subject + "_position_source"] = &"resolved_snapshot"
	elif previous_positions.has(actor_id):
		row[subject + "_position"] = previous_positions[actor_id]
		row[subject + "_position_source"] = &"last_known_snapshot"

