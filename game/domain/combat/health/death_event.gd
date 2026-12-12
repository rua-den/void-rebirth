class_name DeathEvent
extends RefCounted
## Immutable-by-convention `actor_died` record (D11-c subset). attempt_id is the actor
## generation. event_id is assigned in emission order by the caller-supplied counter.

const TYPE: StringName = &"actor_died"

var attempt_id: int = 0
var event_id: int = 0
var tick: int = 0
var type: StringName = TYPE
var actor: ActorRef = ActorRef.none()


static func create(p_actor: ActorRef, p_tick: int, p_event_id: int) -> DeathEvent:
	var event := DeathEvent.new()
	event.actor = p_actor.duplicate_ref()
	event.attempt_id = p_actor.generation
	event.tick = p_tick
	event.event_id = p_event_id
	return event
