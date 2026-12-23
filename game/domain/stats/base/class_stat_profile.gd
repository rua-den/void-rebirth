class_name ClassStatProfile
extends RefCounted
## Authored/fixture base stats at level 1 plus per-level growth for one class or enemy type
## (D08, D15-h). Numbers are data supplied by a table, not embedded in rules.

var profile_id: StringName = &""
var fixture_label: StringName = &""
var base: StatBlock = StatBlock.new()
var growth: StatBlock = StatBlock.new()
## Optional class growth (V101-D48). `promoted_growth_x2` is twice the per-level value, so half
## points stay integers. It applies from `promoted_from_level`; `growth` applies below it.
## Both unset (null and 0) for every profile that is not promoted.
var promoted_growth_x2: StatBlock = null
var promoted_from_level: int = 0


static func create(
	p_profile_id: StringName, p_fixture_label: StringName, p_base: StatBlock, p_growth: StatBlock
) -> ClassStatProfile:
	var profile := ClassStatProfile.new()
	profile.profile_id = p_profile_id
	profile.fixture_label = p_fixture_label
	profile.base = p_base.duplicate_block()
	profile.growth = p_growth.duplicate_block()
	return profile


func duplicate_profile() -> ClassStatProfile:
	return _keep_promotion(ClassStatProfile.create(profile_id, fixture_label, base, growth))


func validate() -> ValidationResult:
	var source: String = String(profile_id)
	var result := ValidationResult.new()
	if profile_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "profile_id", "Profile id must be nonempty.")
	result.merge(base.validate_nonnegative(source, "base"))
	result.merge(growth.validate_nonnegative(source, "growth"))
	if base.max_hp < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, source, "base.max_hp", "Base max HP must be positive.")
	if promoted_growth_x2 == null:
		if promoted_from_level != 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "promoted_from_level",
				"A promotion level needs promoted growth.")
		return result
	result.merge(promoted_growth_x2.validate_nonnegative(source, "promoted_growth_x2"))
	if promoted_growth_x2.move_speed != 0.0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "promoted_growth_x2.move_speed",
			"Promoted growth holds integer stats only.")
	if promoted_from_level < 2:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "promoted_from_level",
			"Promoted growth starts above level 1.")
	return result


## Detached copy of this profile with the supplied per-level growth (base stays unchanged).
func with_growth(p_growth: StatBlock) -> ClassStatProfile:
	return _keep_promotion(ClassStatProfile.create(profile_id, fixture_label, base, p_growth))


## Detached copy of this profile with class growth from `p_from_level` on.
func with_promoted_growth(p_growth_x2: StatBlock, p_from_level: int) -> ClassStatProfile:
	var copy := duplicate_profile()
	copy.promoted_growth_x2 = p_growth_x2.duplicate_block() if p_growth_x2 != null else null
	copy.promoted_from_level = p_from_level
	return copy


func _keep_promotion(copy: ClassStatProfile) -> ClassStatProfile:
	if promoted_growth_x2 != null:
		copy.promoted_growth_x2 = promoted_growth_x2.duplicate_block()
	copy.promoted_from_level = promoted_from_level
	return copy
