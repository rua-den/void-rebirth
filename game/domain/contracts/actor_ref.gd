class_name ActorRef
extends RefCounted
## Runtime actor reference: positive actor number scoped by a nonnegative generation.
## Equality includes both fields. The "none" sentinel has actor_id 0, which no valid
## reference can have. The generation is a technical scope token, not a run/retry economy.

const NONE_ACTOR_ID: int = 0

var generation: int = 0
var actor_id: int = NONE_ACTOR_ID


static func create(p_generation: int, p_actor_id: int) -> ActorRef:
	var ref := ActorRef.new()
	ref.generation = p_generation
	ref.actor_id = p_actor_id
	return ref


static func none() -> ActorRef:
	return ActorRef.new()


func is_none() -> bool:
	return actor_id == NONE_ACTOR_ID and generation == 0


func equals(other: ActorRef) -> bool:
	return other != null and generation == other.generation and actor_id == other.actor_id


func duplicate_ref() -> ActorRef:
	return ActorRef.create(generation, actor_id)


func label() -> String:
	return "%d/%d" % [generation, actor_id]


## Validates a required reference. The sentinel is invalid here.
func validate(source_id: String, field_path: String) -> ValidationResult:
	var result := ValidationResult.new()
	if generation < 0:
		result.add(
			ValidationResult.CODE_NEGATIVE,
			source_id,
			field_path + ".generation",
			"Generation must be nonnegative."
		)
	if actor_id <= 0:
		result.add(
			ValidationResult.CODE_NOT_POSITIVE,
			source_id,
			field_path + ".actor_id",
			"Actor id must be a positive integer."
		)
	return result


## Validates an optional reference: either the exact none sentinel or a valid reference.
func validate_optional(source_id: String, field_path: String) -> ValidationResult:
	if is_none():
		return ValidationResult.new()
	return validate(source_id, field_path)
