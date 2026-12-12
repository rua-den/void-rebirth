class_name ActorSnapshot
extends RefCounted
## Runtime value snapshot of one actor. Construction, copy and validation only: no damage,
## healing, movement or stat calculation. Values are explicit fixture inputs.
## Positions use Godot 2D logical coordinates (+X right, +Y down); time is in seconds.
## character_id uses the empty StringName as the documented "no character" sentinel, which
## can never equal a valid (nonempty) id.

const NO_CHARACTER: StringName = &""

var actor: ActorRef = ActorRef.none()
var definition_id: StringName = &""
var character_id: StringName = NO_CHARACTER
var position: Vector2 = Vector2.ZERO
var hp: float = 0.0
var max_hp: float = 0.0
var move_speed_units_per_second: float = 0.0


static func create(
	p_actor: ActorRef,
	p_definition_id: StringName,
	p_character_id: StringName,
	p_position: Vector2,
	p_hp: float,
	p_max_hp: float,
	p_move_speed: float
) -> ActorSnapshot:
	var snapshot := ActorSnapshot.new()
	snapshot.actor = p_actor.duplicate_ref()
	snapshot.definition_id = p_definition_id
	snapshot.character_id = p_character_id
	snapshot.position = p_position
	snapshot.hp = p_hp
	snapshot.max_hp = p_max_hp
	snapshot.move_speed_units_per_second = p_move_speed
	return snapshot


## Independent deep copy; mutating the copy never affects this snapshot.
func duplicate_snapshot() -> ActorSnapshot:
	return ActorSnapshot.create(
		actor, definition_id, character_id, position, hp, max_hp, move_speed_units_per_second
	)


func has_character() -> bool:
	return character_id != NO_CHARACTER


func equals(other: ActorSnapshot) -> bool:
	return (
		other != null
		and actor.equals(other.actor)
		and definition_id == other.definition_id
		and character_id == other.character_id
		and position == other.position
		and hp == other.hp
		and max_hp == other.max_hp
		and move_speed_units_per_second == other.move_speed_units_per_second
	)


func source_label() -> String:
	return "actor:" + actor.label()


func validate() -> ValidationResult:
	var source: String = source_label()
	var result: ValidationResult = actor.validate(source, "actor")
	if definition_id == &"":
		result.add(
			ValidationResult.CODE_EMPTY_ID, source, "definition_id", "Definition id must be nonempty."
		)
	if not position.is_finite():
		result.add(
			ValidationResult.CODE_NOT_FINITE, source, "position", "Position must be finite."
		)
	var max_hp_finite: bool = is_finite(max_hp)
	if not max_hp_finite:
		result.add(ValidationResult.CODE_NOT_FINITE, source, "max_hp", "Max HP must be finite.")
	elif max_hp <= 0.0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, source, "max_hp", "Max HP must be positive.")
	if not is_finite(hp):
		result.add(ValidationResult.CODE_NOT_FINITE, source, "hp", "HP must be finite.")
	elif max_hp_finite and (hp < 0.0 or hp > max_hp):
		result.add(
			ValidationResult.CODE_OUT_OF_RANGE, source, "hp", "HP must be within [0, max_hp]."
		)
	if not is_finite(move_speed_units_per_second):
		result.add(
			ValidationResult.CODE_NOT_FINITE,
			source,
			"move_speed_units_per_second",
			"Move speed must be finite."
		)
	elif move_speed_units_per_second < 0.0:
		result.add(
			ValidationResult.CODE_NEGATIVE,
			source,
			"move_speed_units_per_second",
			"Move speed must be nonnegative."
		)
	return result
