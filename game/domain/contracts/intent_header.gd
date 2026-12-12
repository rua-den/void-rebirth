class_name IntentHeader
extends RefCounted
## Small metadata header for one caller intent. Move/Attack/Cast are reserved kinds and carry
## no payload: destination, direction, range, delivery and outcomes are deferred (D15).
## Validation never executes or resolves an intent.

enum Kind { MOVE, ATTACK, CAST }

var sequence: int = 0
var actor: ActorRef = ActorRef.none()
var kind: Kind = Kind.MOVE
## ActorRef.none() means "no target".
var target: ActorRef = ActorRef.none()


static func create(
	p_sequence: int, p_actor: ActorRef, p_kind: Kind, p_target: ActorRef = null
) -> IntentHeader:
	var header := IntentHeader.new()
	header.sequence = p_sequence
	header.actor = p_actor.duplicate_ref()
	header.kind = p_kind
	header.target = ActorRef.none() if p_target == null else p_target.duplicate_ref()
	return header


func duplicate_header() -> IntentHeader:
	return IntentHeader.create(sequence, actor, kind, target)


func equals(other: IntentHeader) -> bool:
	return (
		other != null
		and sequence == other.sequence
		and actor.equals(other.actor)
		and kind == other.kind
		and target.equals(other.target)
	)


func validate(source_id: String, field_path: String) -> ValidationResult:
	var result := ValidationResult.new()
	if sequence < 0:
		result.add(
			ValidationResult.CODE_NEGATIVE,
			source_id,
			field_path + ".sequence",
			"Caller sequence must be nonnegative."
		)
	result.merge(actor.validate(source_id, field_path + ".actor"))
	if not Kind.values().has(int(kind)):
		result.add(
			ValidationResult.CODE_UNKNOWN_KIND,
			source_id,
			field_path + ".kind",
			"Intent kind must be a reserved kind."
		)
	result.merge(target.validate_optional(source_id, field_path + ".target"))
	return result
