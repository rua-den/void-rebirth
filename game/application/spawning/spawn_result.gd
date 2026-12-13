class_name SpawnResult
extends RefCounted
## Explicit outcome of a spawn request. ACCEPTED without an actor = queued as pending;
## ACCEPTED with an actor = placed on the host. DEFERRED = due but blocked by the enemy cap
## (still pending). REJECTED = never queued, or the host refused the placement (then counted as
## failed). CANCELLED = removed from pending by cancel/stop.

enum Outcome { ACCEPTED, DEFERRED, REJECTED, CANCELLED }

const REASON_NONE: StringName = &""
const REASON_NOT_ACTIVE: StringName = &"not_active"
const REASON_STALE_GENERATION: StringName = &"stale_generation"
const REASON_DUPLICATE_SPAWN_ID: StringName = &"duplicate_spawn_id"
const REASON_UNKNOWN_PROFILE: StringName = &"unknown_profile"
const REASON_INVALID_PLACEMENT: StringName = &"invalid_placement"
const REASON_INVALID_REQUEST: StringName = &"invalid_request"
const REASON_HOST_REJECTED: StringName = &"host_rejected"
const REASON_CAP_REACHED: StringName = &"cap_reached"
const REASON_NOT_PENDING: StringName = &"not_pending"
const REASON_CANCELLED: StringName = &"cancelled"

var spawn_id: StringName = &""
var outcome: Outcome = Outcome.REJECTED
var reason: StringName = REASON_NONE
var actor: ActorRef = ActorRef.none()
var diagnostics: ValidationResult = ValidationResult.new()


static func create(p_spawn_id: StringName, p_outcome: Outcome, p_reason: StringName = REASON_NONE) -> SpawnResult:
	var result := SpawnResult.new()
	result.spawn_id = p_spawn_id
	result.outcome = p_outcome
	result.reason = p_reason
	return result


func is_placed() -> bool:
	return outcome == Outcome.ACCEPTED and not actor.is_none()
