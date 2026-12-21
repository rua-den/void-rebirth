class_name ClassStatProfile
extends RefCounted
## Authored/fixture base stats at level 1 plus per-level growth for one class or enemy type
## (D08, D15-h). Numbers are data supplied by a table, not embedded in rules.

var profile_id: StringName = &""
var fixture_label: StringName = &""
var base: StatBlock = StatBlock.new()
var growth: StatBlock = StatBlock.new()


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
	return ClassStatProfile.create(profile_id, fixture_label, base, growth)


func validate() -> ValidationResult:
	var source: String = String(profile_id)
	var result := ValidationResult.new()
	if profile_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "profile_id", "Profile id must be nonempty.")
	result.merge(base.validate_nonnegative(source, "base"))
	result.merge(growth.validate_nonnegative(source, "growth"))
	if base.max_hp < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, source, "base.max_hp", "Base max HP must be positive.")
	return result


## Detached copy of this profile with the supplied per-level growth (base stays unchanged).
func with_growth(p_growth: StatBlock) -> ClassStatProfile:
	return ClassStatProfile.create(profile_id, fixture_label, base, p_growth)
