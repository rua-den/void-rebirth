class_name ActorDefinition
extends Resource
## Authored actor definition (content boundary). Shared and read-only by contract: holds no
## current HP, cooldown or runtime owner. Runtime state lives in ActorSnapshot values.
## An empty class_id is the documented "no class reference" sentinel (non-player fixture).

@export var definition_id: StringName = &""
@export var class_id: StringName = &""
## Fixture maximum HP: finite and positive. Not a balance value.
@export var max_hp: float = 1.0
## Fixture speed in logical units per second: finite and nonnegative.
@export var move_speed_units_per_second: float = 0.0


func has_class_reference() -> bool:
	return class_id != &""


## Reports field problems with the definition id as source; never repairs values.
func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(definition_id)
	if definition_id == &"":
		result.add(
			ValidationResult.CODE_EMPTY_ID, source, "definition_id", "Definition id must be nonempty."
		)
	if has_class_reference() and not CharacterIdentity.KNOWN_CLASS_IDS.has(class_id):
		result.add(
			ValidationResult.CODE_UNKNOWN_CLASS,
			source,
			"class_id",
			"Class reference must be an approved class (warrior or mage) or empty."
		)
	if not is_finite(max_hp):
		result.add(ValidationResult.CODE_NOT_FINITE, source, "max_hp", "Max HP must be finite.")
	elif max_hp <= 0.0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, source, "max_hp", "Max HP must be positive.")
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
