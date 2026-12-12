class_name DamageRequest
extends RefCounted
## One validated-attack's damage input (D15-a/b): the attacker's attack stat frozen at phase 3
## start, aimed at one target actor reference (generation + id). Target defense is read from the
## target's own final stats at resolution time. Attack validation (range, cooldown, liveness
## at phase start) belongs to F03/F05/F06, not here.

var source: ActorRef = ActorRef.none()
var target: ActorRef = ActorRef.none()
var attack: int = 0


static func create(p_source: ActorRef, p_target: ActorRef, p_attack: int) -> DamageRequest:
	var request := DamageRequest.new()
	request.source = p_source.duplicate_ref()
	request.target = p_target.duplicate_ref()
	request.attack = p_attack
	return request


func validate() -> ValidationResult:
	var result: ValidationResult = source.validate("damage_request", "source")
	result.merge(target.validate("damage_request", "target"))
	if attack < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "damage_request", "attack", "Attack must be >= 1.")
	return result
