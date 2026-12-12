class_name MoveIntent
extends RefCounted
## Typed payload for a Move intent (D15-a). Header kind MOVE.
## TOWARD_TARGET: approach header.target until within reach (attack_range + target.radius),
## using the target's phase-start position. TOWARD_POINT: approach `point` and stop at
## `stop_distance`. An optional disc clamp (Warrior patrol) is applied after the move.

enum Mode { TOWARD_TARGET, TOWARD_POINT }

var header: IntentHeader = IntentHeader.create(0, ActorRef.none(), IntentHeader.Kind.MOVE)
var mode: Mode = Mode.TOWARD_TARGET
var point: Vector2 = Vector2.ZERO
var stop_distance: float = 0.0
var has_clamp: bool = false
var clamp_radius: float = 0.0


static func toward_target(
	p_sequence: int, p_actor: ActorRef, p_target: ActorRef, p_clamp_radius: float = -1.0
) -> MoveIntent:
	var intent := MoveIntent.new()
	intent.header = IntentHeader.create(p_sequence, p_actor, IntentHeader.Kind.MOVE, p_target)
	intent.mode = Mode.TOWARD_TARGET
	intent._set_clamp(p_clamp_radius)
	return intent


static func toward_point(
	p_sequence: int, p_actor: ActorRef, p_point: Vector2, p_stop_distance: float, p_clamp_radius: float = -1.0
) -> MoveIntent:
	var intent := MoveIntent.new()
	intent.header = IntentHeader.create(p_sequence, p_actor, IntentHeader.Kind.MOVE)
	intent.mode = Mode.TOWARD_POINT
	intent.point = p_point
	intent.stop_distance = p_stop_distance
	intent._set_clamp(p_clamp_radius)
	return intent


func validate() -> ValidationResult:
	var result: ValidationResult = header.validate("move_intent", "header")
	if header.kind != IntentHeader.Kind.MOVE:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, "move_intent", "header.kind", "Header kind must be MOVE.")
	if mode == Mode.TOWARD_TARGET:
		if header.target.is_none():
			result.add(ValidationResult.CODE_NULL_VALUE, "move_intent", "header.target", "Target required.")
	else:
		if not point.is_finite():
			result.add(ValidationResult.CODE_NOT_FINITE, "move_intent", "point", "Point must be finite.")
		if not is_finite(stop_distance) or stop_distance < 0.0:
			result.add(ValidationResult.CODE_NEGATIVE, "move_intent", "stop_distance", "Stop distance must be finite and >= 0.")
	if has_clamp and (not is_finite(clamp_radius) or clamp_radius < 0.0):
		result.add(ValidationResult.CODE_NEGATIVE, "move_intent", "clamp_radius", "Clamp radius must be finite and >= 0.")
	return result


func _set_clamp(radius: float) -> void:
	has_clamp = radius >= 0.0
	clamp_radius = maxf(radius, 0.0) if has_clamp else 0.0
