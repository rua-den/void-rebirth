class_name StatCalculator
extends RefCounted
## The single final-stat entry point (D15-h). F11 (equipment) and F12 (level) feed it level and
## StatContribution inputs; nothing else computes final stats.
##   base    = class_base_S + per_level_S * (level - 1)
##   final_S = ((base + sum flat_S) * (100 + sum pct_S)) / 100   (floor, non-negative ints)
##   clamps: max_hp >= 1, attack >= 1, defense >= 0. Speed/range are not modified here.

const MIN_LEVEL: int = 1


## Returns the final stats, or null with diagnostics appended (nothing is clamped to hide bad input).
static func calculate(
	profile: ClassStatProfile,
	level: int,
	contributions: Array[StatContribution],
	diagnostics: ValidationResult
) -> StatBlock:
	var issues := ValidationResult.new()
	if profile == null:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "stats", "profile", "Profile must not be null.")
		return null
	var source: String = String(profile.profile_id)
	issues.merge(profile.validate())
	if level < MIN_LEVEL:
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, source, "level", "Level must be >= 1.")
	for index: int in contributions.size():
		var contribution: StatContribution = contributions[index]
		if contribution == null:
			issues.add(
				ValidationResult.CODE_NULL_VALUE,
				source,
				"contributions[%d]" % index,
				"Contribution must not be null."
			)
			continue
		issues.merge(contribution.validate("contributions[%d]" % index))
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	var flat_hp: int = 0
	var flat_atk: int = 0
	var flat_def: int = 0
	var pct_hp: int = 0
	var pct_atk: int = 0
	var pct_def: int = 0
	for contribution: StatContribution in contributions:
		flat_hp += contribution.flat.max_hp
		flat_atk += contribution.flat.attack
		flat_def += contribution.flat.defense
		pct_hp += contribution.pct.max_hp
		pct_atk += contribution.pct.attack
		pct_def += contribution.pct.defense
	var steps: int = level - 1
	return StatBlock.create(
		maxi(1, _final(profile.base.max_hp + profile.growth.max_hp * steps, flat_hp, pct_hp)),
		maxi(1, _final(profile.base.attack + profile.growth.attack * steps, flat_atk, pct_atk)),
		maxi(0, _final(profile.base.defense + profile.growth.defense * steps, flat_def, pct_def))
	)


## Enemy wave scaling (D08): max_hp and attack scale by percent per wave above 1, floor;
## defense is unscaled. The percent rates are inputs (fixture data), not embedded here.
static func scale_for_wave(
	base: StatBlock, wave: int, hp_pct_per_wave: int, attack_pct_per_wave: int, diagnostics: ValidationResult
) -> StatBlock:
	if base == null:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "stats", "base", "Base must not be null.")
		return null
	var issues: ValidationResult = base.validate_nonnegative("wave_scaling", "base")
	if wave < 1:
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, "wave_scaling", "wave", "Wave must be >= 1.")
	if hp_pct_per_wave < 0 or attack_pct_per_wave < 0:
		issues.add(ValidationResult.CODE_NEGATIVE, "wave_scaling", "pct_per_wave", "Rates must be nonnegative.")
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	var steps: int = wave - 1
	@warning_ignore("integer_division")
	return StatBlock.create(
		maxi(1, base.max_hp * (100 + hp_pct_per_wave * steps) / 100),
		maxi(1, base.attack * (100 + attack_pct_per_wave * steps) / 100),
		base.defense
	)


@warning_ignore("integer_division")
static func _final(base_value: int, flat: int, pct: int) -> int:
	return (base_value + flat) * (100 + pct) / 100
