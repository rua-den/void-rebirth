class_name WarriorControllerParams
extends Resource
## Authored Warrior controller parameters (D15-e, D12). Fixture values are TEMPORARY BALANCE
## (fixture-v1-delegated-2026-12-13); rules read these numbers and never embed them.

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"

## Position clamp disc |pos| <= patrol_radius after every move.
@export var patrol_radius: float = 220.0
## Target eligibility: |target.pos - center| <= patrol_radius + leash_margin.
@export var leash_margin: float = 60.0
## With no eligible target the Warrior returns toward center and stops at this distance.
@export var home_idle_radius: float = 10.0


static func fixture() -> WarriorControllerParams:
	return WarriorControllerParams.new()


func leash_limit() -> float:
	return patrol_radius + leash_margin


func duplicate_params() -> WarriorControllerParams:
	var copy := WarriorControllerParams.new()
	copy.patrol_radius = patrol_radius
	copy.leash_margin = leash_margin
	copy.home_idle_radius = home_idle_radius
	return copy


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	for entry: Array in [
		["patrol_radius", patrol_radius], ["leash_margin", leash_margin], ["home_idle_radius", home_idle_radius]
	]:
		var value: float = entry[1]
		if not is_finite(value):
			result.add(ValidationResult.CODE_NOT_FINITE, "warrior_controller_params", entry[0], "Must be finite.")
		elif value < 0.0:
			result.add(ValidationResult.CODE_NEGATIVE, "warrior_controller_params", entry[0], "Must be nonnegative.")
	if is_finite(patrol_radius) and is_finite(home_idle_radius) and home_idle_radius > patrol_radius:
		result.add(
			ValidationResult.CODE_OUT_OF_RANGE,
			"warrior_controller_params",
			"home_idle_radius",
			"Home idle radius must not exceed the patrol radius."
		)
	return result
