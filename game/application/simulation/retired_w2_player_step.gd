class_name RetiredW2PlayerStep
extends RefCounted
## Scalar proof of a typed, equipped player erased by an actual death in an
## exact Host step. Not an actor reference, HP authority or persistent record.

var _actor_id: int = 0
var _generation: int = -1
var _attempt_id: int = 0
var _character_id: StringName = &""
var _tick: int = -1
var _death_event_id: int = 0
var _level: int = 0
var _family: StringName = &""


static func from_typed_death(event: SimEvent, level: int, family: StringName) -> RetiredW2PlayerStep:
	if (event == null or event.type != SimEvent.ACTOR_DIED or not event.typed or event.actor == null
			or event.actor.is_none() or event.attempt_id < 1 or event.character_id == &""
			or event.tick < 0 or event.event_id < 1 or level < 1 or family == &""):
		return null
	var witness := RetiredW2PlayerStep.new()
	witness._actor_id = event.actor.actor_id
	witness._generation = event.actor.generation
	witness._attempt_id = event.attempt_id
	witness._character_id = event.character_id
	witness._tick = event.tick
	witness._death_event_id = event.event_id
	witness._level = level
	witness._family = family
	return witness


func family_id() -> StringName:
	return _family


func level() -> int:
	return _level


func death_event_id() -> int:
	return _death_event_id


func matches(step: StepResult, actor: ActorRef) -> bool:
	if (step == null or not step.ran or actor == null or actor.is_none()
			or actor.actor_id != _actor_id or actor.generation != _generation
			or step.generation != _generation or step.attempt_id != _attempt_id
			or step.character_id != _character_id or step.tick != _tick):
		return false
	for event: SimEvent in step.events:
		if (event != null and event.type == SimEvent.ACTOR_DIED and event.typed and event.event_id == _death_event_id
				and event.actor != null and event.actor.equals(actor) and event.tick == _tick
				and event.character_id == _character_id and event.attempt_id == _attempt_id):
			return true
	return false


func duplicate_witness() -> RetiredW2PlayerStep:
	var copy := RetiredW2PlayerStep.new()
	copy._actor_id = _actor_id
	copy._generation = _generation
	copy._attempt_id = _attempt_id
	copy._character_id = _character_id
	copy._tick = _tick
	copy._death_event_id = _death_event_id
	copy._level = _level
	copy._family = _family
	return copy
