extends RefCounted
## Observation-only adapter for the held Dagger's visual track. The frozen
## plan drives anticipation; only scoped authoritative events confirm contact.

const Looks = preload("res://game/presentation/characters/gear/v101_w2_weapon_visuals.gd")
const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const FAMILY: StringName = &"dagger"
const ACTIVE_CONTACTS := 3 # Pose-contact capacity, not a schedule.

var _generation := -1
var _attempt := -1
var _character: StringName = &""
var _player_id := -1
var _equipped := false
var _last_sequence := 0
var _action: Dictionary = {}
var _next_index := 0
var _plan: Array[int] = []


func clear_action() -> void:
	_action = {}
	_plan = []
	_next_index = 0


func bind(player: ActorRef, attempt: int, character: StringName, look: Looks.Look) -> void:
	var generation := player.generation if player != null else -1
	var actor_id := player.actor_id if player != null else -1
	if [generation, attempt, character, actor_id] != [_generation, _attempt, _character, _player_id]:
		_generation = generation
		_attempt = attempt
		_character = character
		_player_id = actor_id
		_last_sequence = 0
		clear_action()
	_equipped = (player != null and not player.is_none() and attempt > 0 and character != &""
		and look != null and look.family_id == FAMILY and look.slot_id == &"weapon"
		and Looks.is_exact_template(look.template_id, FAMILY))
	if not _equipped:
		clear_action()


## Current-state admission is not an event. Keep only the authoritative
## next expected contact ordinal; earlier planned impacts are never confirmed.
func hydrate_current(row: Dictionary, scope: Dictionary, tick: int) -> bool:
	if (not _equipped or not row.is_read_only() or not scope.is_read_only()
			or scope.get("status") != &"ok" or scope.get("generation") != _generation
			or scope.get("attempt_id") != _attempt or scope.get("character_id") != _character
			or scope.get("resolved_tick") != tick or scope.get("next_tick") != tick + 1
			or not row in scope.get("actions", []) or row.has("event_id") or row.has("type")
			or row.get("actor_id") != _player_id or row.get("origin_family_id") != FAMILY):
		return false
	var id: StringName = row.get("action_def_id", &"")
	var class_cast: bool = row.get("action_category") == ActionDef.CLASS_ACTIVE
	var active := id == Definitions.active_id(FAMILY)
	if not class_cast and (row.get("delivery_kind") != ActionDef.MELEE
			or (not active and id != Definitions.normal_id(FAMILY))):
		return false
	var sequence := int(row.get("action_instance_id", 0))
	var start := int(row.get("start_tick", -1))
	var release := int(row.get("release_tick", -1))
	var end := int(row.get("end_tick", -1))
	var next := int(row.get("next_impact_index", -1))
	if (sequence <= _last_sequence or int(row.get("target_id", -1)) <= 0
			or start > tick or release < start or end <= tick or end <= release):
		return false
	var planned: Array[int] = [release]
	if active and not class_cast:
		var incoming: Variant = row.get("planned_impact_ticks")
		if (not incoming is Array or not incoming.is_read_only() or incoming.size() != ACTIVE_CONTACTS
				or incoming[0] != release or int(incoming[1]) <= release
				or int(incoming[2]) <= int(incoming[1]) or int(incoming[2]) >= end):
			return false
		planned.assign(incoming)
	# Single impacts do not increment the multi-impact index. The live
	# next_release_tick is authoritative; a released action has no next hit.
	if planned.size() == 1:
		next = 1 if int(row.get("next_release_tick", -1)) < 0 else 0
	if next < 0 or next > planned.size():
		return false
	for i: int in planned.size():
		if (i < next) != (planned[i] <= tick):
			return false
	if next < planned.size() and int(row.get("next_release_tick", -1)) != planned[next]:
		return false
	planned.make_read_only()
	_last_sequence = sequence
	_action = row
	_next_index = next
	_plan = planned
	return true


func current_plan() -> Array[int]:
	return _plan.duplicate()


## Consume authoritative read-only projection at its resolved tick. No cue is
## emitted for planned contacts, late replays, secondary hits, or another aim.
func observe(row: Dictionary, tick: int) -> Dictionary:
	if (not _equipped or not row.is_read_only() or row.get("typed", false) != true
			or row.get("generation") != _generation or row.get("attempt_id") != _attempt
			or row.get("character_id") != _character or row.get("actor_id") != _player_id
			or row.get("tick") != tick or row.get("origin_family_id") != FAMILY):
		return {}
	var kind: StringName = row.get("type", &"")
	var id: StringName = row.get("action_def_id", &"")
	var sequence: int = row.get("action_instance_id", 0)
	var active := id == Definitions.active_id(FAMILY)
	var class_cast: bool = (row.get("action_category") == ActionDef.CLASS_ACTIVE if kind == SimEvent.ACTION_STARTED
		else _action.get("action_category") == ActionDef.CLASS_ACTIVE)
	if not class_cast and (row.get("delivery_kind") != ActionDef.MELEE
			or (not active and id != Definitions.normal_id(FAMILY))):
		return {}
	if kind == SimEvent.ACTION_STARTED:
		var target_id: int = row.get("target_id", -1)
		var end: int = row.get("end_tick", -1)
		var release: int = row.get("release_tick", -1)
		if (sequence <= _last_sequence or target_id <= 0 or row.get("start_tick") != tick
				or release < tick or end <= release):
			return {}
		var planned: Array[int] = [release]
		if active and not class_cast:
			var incoming: Variant = row.get("planned_impact_ticks")
			if (not incoming is Array or not incoming.is_read_only() or incoming.size() != ACTIVE_CONTACTS
					or incoming[0] != release or int(incoming[1]) <= release
					or int(incoming[2]) <= int(incoming[1]) or int(incoming[2]) >= end):
				return {}
			planned.assign(incoming)
		planned.make_read_only()
		_last_sequence = sequence
		_action = row
		_next_index = 0
		_plan = planned
		return _cue(&"start", tick, -1)
	if (_action.is_empty() or sequence != _last_sequence or id != _action.action_def_id
			or (not class_cast and row.get("target_id") != _action.target_id) or row.get("start_tick") != _action.start_tick
			or row.get("end_tick") != _action.end_tick or tick < int(_action.start_tick)
			or tick > int(_action.end_tick)):
		return {}
	if kind == SimEvent.ACTION_CANCELLED:
		var cancelled := _cue(&"cancel", tick, -1)
		clear_action()
		return cancelled
	if kind not in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED]:
		return {}
	if class_cast and (row.get("burn_pulse", false) or tick != int(_action.release_tick)):
		return {}
	var index: int = row.get("impact_index", -1 if active and not class_cast else 0)
	if (index < 0 or index != _next_index or index >= _plan.size() or _plan[index] != tick
			or row.get("release_tick") != tick or row.get("mastery_secondary", false)):
		return {}
	_next_index += 1
	if kind == SimEvent.ACTION_MISSED:
		var halted := _cue(&"miss", tick, index)
		clear_action()
		return halted
	if int(row.get("applied_damage", 0)) <= 0:
		var empty_contact := _cue(&"spent", tick, index)
		clear_action()
		return empty_contact
	return _cue(&"contact", tick, index)


func _cue(phase: StringName, tick: int, index: int) -> Dictionary:
	var event := {"phase": phase, "tick": tick, "impact_index": index, "action_instance_id": _last_sequence,
		"action_def_id": _action.action_def_id, "target_id": _action.target_id,
		"actor_id": _player_id, "generation": _generation, "attempt_id": _attempt,
		"character_id": _character}
	if phase == &"start":
		event["planned_impact_ticks"] = _plan
	event.make_read_only()
	return event
