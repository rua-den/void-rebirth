class_name MageClassContent
extends Resource
## Authored Mage controller parameters (content boundary, D15-f / D08). Read-only by contract:
## the controller copies the numbers it needs and never aliases this Resource.
## Values are fixture-v1-delegated-2026-12-13 temporary balance, not production tuning.

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"

@export var class_id: StringName = &"mage"
## Mage holds center: it recovers toward (0,0) only while |pos - center| > center_tolerance.
@export var center_tolerance: float = 30.0


static func fixture() -> MageClassContent:
	return MageClassContent.new()


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(class_id)
	if class_id != &"mage":
		result.add(ValidationResult.CODE_UNKNOWN_CLASS, source, "class_id", "Mage content must use class id mage.")
	if not is_finite(center_tolerance):
		result.add(ValidationResult.CODE_NOT_FINITE, source, "center_tolerance", "Must be finite.")
	elif center_tolerance < 0.0:
		result.add(ValidationResult.CODE_NEGATIVE, source, "center_tolerance", "Must be nonnegative.")
	return result


func duplicate_content() -> MageClassContent:
	var copy := MageClassContent.new()
	copy.class_id = class_id
	copy.center_tolerance = center_tolerance
	return copy
