extends RefCounted
## Editor diagnostic consumer of the immutable, authoritative combat projection.
## No rendering state, simulation ownership, timestamps or save dependencies.

# The previous action's final owed release and a new zero-windup release
# may both be projected before the same-tick terminal rows free their slots.
const MAX_PENDING: int = ActionDelivery.MAX_FLIGHTS + 2

var _write: Callable
var _generation: int = -1
var _attempt: int = -1
var _last_tick: int = -1
var _player_id: int = -1
var _equipped: String = ""
var _failed: bool = false
# Retain only outstanding admitted player flights, never past hits or windups.
var _pending: Dictionary[String, Dictionary] = {}


func _init(write: Callable) -> void:
	_write = write


func observe_model(model: Dictionary) -> void:
	var state := String(model.get("app_state", ""))
	var active := bool(model.get("v101", false)) and state in ["RUNNING", "PAUSED", "FAILED"]
	var generation: int = int(model.get("generation", -1)) if active else -1
	var attempt: int = int(model.get("attempt_id", -1)) if active else -1
	if generation != _generation or attempt != _attempt:
		clear(&"attempt_reset" if active else &"return_to_menu")
		_generation = generation
		_attempt = attempt
		_player_id = -1
		_last_tick = -1
	var player: Dictionary = model.get("player", {})
	if active and player.has("actor_id"):
		_player_id = int(player["actor_id"])
	_equipped = String(model.get("weapon_family", ""))
	# A defeat state is published before its same-tick final combat batch.
	_failed = active and state == "FAILED"


func observe_events(events: Array[Dictionary]) -> void:
	if _player_id <= 0 or _generation < 0 or _attempt < 0:
		return
	var last_tick := _last_tick
	for event: Dictionary in events:
		var tick := int(event.get("tick", -1))
		if (not bool(event.get("typed", false)) or tick <= _last_tick
				or int(event.get("generation", -1)) != _generation
				or int(event.get("attempt_id", -1)) != _attempt):
			continue
		last_tick = maxi(last_tick, tick)
		if (int(event.get("actor_id", -1)) == _player_id and event.get("delivery_kind") == ActionDef.PROJECTILE):
			_observe_projectile(event, tick)
	_last_tick = last_tick
	if _failed:
		clear(&"run_failed")


func _observe_projectile(event: Dictionary, tick: int) -> void:
	var sequence := int(event.get("action_instance_id", 0))
	var index := int(event.get("impact_index", 0))
	var kind := StringName(event.get("type", ""))
	if sequence <= 0 or index < 0 or index >= ActionDef.MAX_IMPACTS:
		return
	# Do not narrow the attempt or action sequence to a vector's 32-bit fields.
	var key := "%d/%d/%d/%d" % [_generation, _attempt, sequence, index]
	if kind == SimEvent.PROJECTILE_RELEASED:
		_observe_launch(event, tick, sequence, index, key)
	elif kind in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED] and _pending.has(key):
		_observe_terminal(event, tick, sequence, key, kind == SimEvent.ATTACK_HIT)


func _observe_launch(event: Dictionary, tick: int, sequence: int, index: int, key: String) -> void:
	if _pending.has(key) or _pending.size() >= MAX_PENDING or event["release_tick"] != tick:
		return
	# The projector guarantees that this is an admitted, validated trajectory.
	var path: Dictionary = event["trajectory"]
	var origin: Vector2 = path["origin"]
	var endpoint: Vector2 = path["endpoint"]
	var first_contact: bool = path.get("contact_policy", &"") == ActionDef.FIRST_ELIGIBLE_CONTACT
	var extended: bool = event["origin_family_id"] != &"wand" or event.has("impact_index") or first_contact
	_pending[key] = {
		"sequence": sequence, "index": index, "aim": event["target_id"], "release_tick": tick,
		"family": event["origin_family_id"], "action": event["action_def_id"],
		"first_contact": first_contact, "extended": extended,
	}
	var row := _row(&"launch", event, tick, sequence)
	row["release_distance"] = origin.distance_to(endpoint)
	row["release_origin"] = [origin.x, origin.y]
	if extended:
		row["impact_index"] = index
		row["aim_target_id"] = event["target_id"]
	if path.get("guidance", &"") == ActionDef.TRACK_LOCKED_TARGET:
		row["guidance"] = ActionDef.TRACK_LOCKED_TARGET
		row["target_position_at_release"] = [endpoint.x, endpoint.y]
		row["estimated_straight_arrival_tick"] = path["arrival_tick"]
	elif first_contact:
		# The endpoint and distance describe the flight cap, not the aim or victim.
		row["contact_policy"] = ActionDef.FIRST_ELIGIBLE_CONTACT
		row["flight_cap_endpoint"] = [endpoint.x, endpoint.y]
		row["travel_ticks_exact"] = path["travel_ticks_exact"]
		row["scheduled_arrival_tick"] = path["arrival_tick"]
	else:
		row["locked_endpoint"] = [endpoint.x, endpoint.y]
		row["scheduled_arrival_tick"] = path["arrival_tick"]
	row["scheduled_expiry_tick"] = path["expiry_tick"]
	_write.call(row)


func _observe_terminal(event: Dictionary, tick: int, sequence: int, key: String, hit: bool) -> void:
	var launch: Dictionary = _pending[key]
	if (event["release_tick"] != launch.release_tick or tick <= launch.release_tick
			or event["origin_family_id"] != launch.family or event["action_def_id"] != launch.action):
		return
	# A straight flight's real first hostile contact is independent of its aim.
	# All other terminals must still match the original target.
	if event["target_id"] != launch.aim and not (hit and launch.first_contact):
		return
	_pending.erase(key)
	var reason := StringName(event.get("miss_reason", ""))
	var outcome := &"impact" if hit else (&"expired" if reason == ActionDelivery.FLIGHT_EXPIRED else &"miss")
	var row := _row(outcome, event, tick, sequence)
	row["release_tick"] = launch.release_tick
	if launch.extended:
		row["impact_index"] = launch.index
		row["aim_target_id"] = launch.aim
		if hit:
			row["impact_target_id"] = event["target_id"]
	if hit:
		row["applied_damage"] = event["applied_damage"]
		row["killed"] = event["killed"]
		if event.get("target_position_source") == &"resolved_swept_contact":
			var center: Vector2 = event["target_position"]
			row["target_center_at_contact"] = [center.x, center.y]
		var point: Vector2 = event.get("projectile_contact_point", Vector2.INF)
		if launch.first_contact and point.is_finite():
			row["projectile_contact_point"] = [point.x, point.y]
	else:
		row["reason"] = reason
	_write.call(row)


func _row(outcome: StringName, event: Dictionary, tick: int, sequence: int) -> Dictionary:
	return {
		"event": outcome, "logical_tick": tick, "generation": _generation, "attempt": _attempt,
		"flight_sequence": sequence, "actor_id": _player_id, "target_id": event["target_id"],
		"action_id": event["action_def_id"], "origin_family": event["origin_family_id"], "equipped_family": _equipped,
	}


## Discarded scope is not an authoritative impact or miss.
func clear(reason: StringName) -> void:
	if _pending.is_empty():
		return
	var flights := _pending.values()
	flights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.index < b.index if a.sequence == b.sequence else a.sequence < b.sequence)
	_pending.clear()
	var sequences: Array[int] = []
	var children: Array[Dictionary] = []
	for flight: Dictionary in flights:
		if sequences.is_empty() or sequences[-1] != flight.sequence:
			sequences.append(flight.sequence)
		if flight.extended:
			children.append({"flight_sequence": flight.sequence, "impact_index": flight.index})
	var row := {"event": &"clear", "reason": reason, "generation": _generation, "attempt": _attempt,
		"actor_id": _player_id, "last_event_logical_tick": _last_tick, "unresolved_sequences": sequences}
	if not children.is_empty():
		row["unresolved_flights"] = children
	_write.call(row)
