class_name TargetCandidate
extends RefCounted
## Value view of one potential target for a selection query.

var actor: ActorRef = ActorRef.none()
var position: Vector2 = Vector2.ZERO
var radius: float = 0.0
var alive: bool = true


static func create(p_actor: ActorRef, p_position: Vector2, p_radius: float, p_alive: bool = true) -> TargetCandidate:
	var candidate := TargetCandidate.new()
	candidate.actor = p_actor.duplicate_ref()
	candidate.position = p_position
	candidate.radius = p_radius
	candidate.alive = p_alive
	return candidate
