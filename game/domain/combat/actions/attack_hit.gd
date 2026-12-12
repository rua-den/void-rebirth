class_name AttackHit
extends RefCounted
## One delivered hit. Identity is (generation, attacker id, tick): an actor attacks at most
## once per tick, so a repeated delivery of the same key is a duplicate and is ignored.

var attacker: ActorRef = ActorRef.none()
var target: ActorRef = ActorRef.none()
var tick: int = 0
var damage: int = 0
var applied: int = 0
var killed: bool = false


func key() -> String:
	return "%d/%d@%d" % [attacker.generation, attacker.actor_id, tick]
