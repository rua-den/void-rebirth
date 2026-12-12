class_name IntentRejection
extends RefCounted
## Why an intent was not executed. A rejection never mutates simulation state (no cooldown
## consumed, no damage, no movement).

const GENERATION_MISMATCH: StringName = &"generation_mismatch"
const NOT_RUNNING: StringName = &"not_running"
const INVALID_HEADER: StringName = &"invalid_header"
const KIND_MISMATCH: StringName = &"kind_mismatch"
const INVALID_PAYLOAD: StringName = &"invalid_payload"
const UNKNOWN_ACTOR: StringName = &"unknown_actor"
const ACTOR_DEAD: StringName = &"actor_dead"
const DUPLICATE_SEQUENCE: StringName = &"duplicate_sequence"
const DUPLICATE_INTENT: StringName = &"duplicate_intent"
const TARGET_MISSING: StringName = &"target_missing"
const TARGET_STALE: StringName = &"target_stale"
const TARGET_DEAD: StringName = &"target_dead"
const TARGET_FRIENDLY: StringName = &"target_friendly"
const NO_TARGET: StringName = &"no_target"
const OUT_OF_REACH: StringName = &"out_of_reach"
const ON_COOLDOWN: StringName = &"on_cooldown"

var sequence: int = 0
var actor: ActorRef = ActorRef.none()
var code: StringName = &""
## Underlying cause when one exists (for example a failed stat change); otherwise empty.
var diagnostics: ValidationResult = ValidationResult.new()


static func create(p_sequence: int, p_actor: ActorRef, p_code: StringName) -> IntentRejection:
	var rejection := IntentRejection.new()
	rejection.sequence = p_sequence
	rejection.actor = p_actor.duplicate_ref()
	rejection.code = p_code
	return rejection
