class_name EncounterAttackPattern
extends RefCounted
## Chooses one authored action at the next available start. Only accepted starts
## move clocks, and a release-counted rotation keeps its index through interrupts.

var _normal_due: int = 0
var _periodic_start: int = -1
var _priority_start: int = -1
var _rotation_index: int = 0
var _followup: StringName = &""


func step(host: SimulationHost, result: StepResult, source: ActorRef, target: ActorRef,
		fight_start: int, record: Dictionary, phase: Dictionary) -> void:
	var periodic: Dictionary = phase.get("periodic", {})
	var priority: Dictionary = phase.get("priority", {})
	var rotation: Array = record["rotation"]
	var release_rotation: bool = record.get("release_rotation", false)
	for event: SimEvent in result.events:
		if not event.actor.equals(source):
			continue
		if event.type == SimEvent.ACTION_STARTED:
			if event.action_def_id == priority.get("action", &""):
				_priority_start = event.tick
			elif event.action_def_id == periodic.get("action", &""):
				_periodic_start = event.tick
			elif rotation.has(event.action_def_id) or event.action_def_id == _followup:
				_followup = &""
				var actor := host.actor_snapshot(source)
				_normal_due = event.tick + actor.attack_interval_ticks
				if not release_rotation:
					_rotation_index += 1
		elif (event.type == SimEvent.ACTION_CANCELLED and event.action_def_id == priority.get("action", &"")
				and int(priority.get("interval", 0)) == 0):
			_priority_start = -1
		elif event.type == SimEvent.AREA_UTILITY_RELEASED and event.action_def_id == periodic.get("action", &""):
			_followup = periodic.get("followup", &"")
		elif (release_rotation and rotation.has(event.action_def_id)
				and event.type in [SimEvent.AREA_UTILITY_RELEASED, SimEvent.PROJECTILE_RELEASED]):
			_rotation_index += 1
	if not host.scripted_action_ready(source):
		return
	var tick := result.tick + 1
	if not priority.is_empty() and (_priority_start < 0 or (int(priority["interval"]) > 0 and tick >= _priority_start + int(priority["interval"]))):
		if host.request_scripted_action(source, target, priority["action"]) != IntentRejection.OUT_OF_REACH:
			return
	var periodic_origin := fight_start if _periodic_start < 0 else _periodic_start
	if not periodic.is_empty():
		var interval: int = periodic["interval"]
		if _periodic_start < 0:
			interval = record.get("periodic_first_interval", interval)
		if tick >= periodic_origin + interval:
			if host.request_scripted_action(source, target, periodic["action"]) != IntentRejection.OUT_OF_REACH:
				return
	if _followup != &"":
		host.request_scripted_action(source, target, _followup)
		return
	if tick >= _normal_due and not rotation.is_empty():
		host.request_scripted_action(source, target, rotation[_rotation_index % rotation.size()])
