class_name StatCalculator
extends RefCounted
## The single final-stat entry point (D15-h). F11 (equipment) and F12 (level) feed it level and
## StatContribution inputs; nothing else computes final stats.
##   base    = class_base_S + per_level_S * (level - 1)
##   A promoted profile (V101-D48) stops per_level_S at promoted_from_level - 1 and adds
##   floor(x2_S * (level - promoted_from_level + 1) / 2) from there on.
##   final_S = ((base + sum flat_S) * (100 + sum pct_S)) / 100   (floor, non-negative ints)
##   clamps: max_hp >= 1, attack >= 1, defense >= 0. Speed/range are not modified here.

const MIN_LEVEL: int = 1
## Closed Beta playable cap. This is a pilot numeric guard, not rank eligibility.
const MAX_V101_LEVEL: int = RankRules.MAX_LEVEL
## Engineering safety cap: with bounded inputs this keeps sums/products inside int64.
## Never truncate rows; reject a payload exceeding the cap.
const MAX_V101_CONTRIBUTIONS: int = 4096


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
	return StatBlock.create(
		maxi(1, _final(_at_level(profile, StatRegistry.MAX_HP, level), flat_hp, pct_hp)),
		maxi(1, _final(_at_level(profile, StatRegistry.PHYSICAL_ATK, level), flat_atk, pct_atk)),
		maxi(0, _final(_at_level(profile, StatRegistry.PHYSICAL_DEF, level), flat_def, pct_def))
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


## Profile value of one integer stat at `level`, before contributions. The promoted part is
## floored once over all promoted levels, so a half point lands on every second level.
@warning_ignore("integer_division")
static func _at_level(profile: ClassStatProfile, stat_id: StringName, level: int) -> int:
	var steps: int = _growth_steps(profile, level)
	var value: int = profile.base.get_integer(stat_id) + profile.growth.get_integer(stat_id) * steps
	if profile.promoted_growth_x2 != null:
		value += profile.promoted_growth_x2.get_integer(stat_id) * (level - 1 - steps) / 2
	return value


## Levels above 1 that use `growth`; a promoted profile stops before its promotion level.
static func _growth_steps(profile: ClassStatProfile, level: int) -> int:
	if profile.promoted_growth_x2 == null:
		return level - 1
	return mini(level, profile.promoted_from_level - 1) - 1


@warning_ignore("integer_division")
static func _final(base_value: int, flat: int, pct: int) -> int:
	return _final_scaled(base_value, flat, pct, 100)


@warning_ignore("integer_division")
static func _final_scaled(base_value: int, flat: int, pct: int, denominator: int) -> int:
	# Negative results are clamped to a nonnegative minimum by the caller.
	return (base_value + flat) * (denominator + pct) / denominator


## W1 typed entry point of the existing calculator. V1 callers keep calculate() until
## the integrator switches their input contract atomically. Do not combine final blocks.
## Attribute/growth/weapon adapters supply validated source rows; no final balance here.
static func calculate_v101(
	profile: ClassStatProfile, level: int, contributions: Array[TypedStatContribution],
	diagnostics: ValidationResult
) -> StatBlock:
	var issues := ValidationResult.new()
	if profile == null or profile.base == null or profile.growth == null:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "stats", "profile", "Profile and its blocks are required.")
		return null
	var source := String(profile.profile_id)
	issues.merge(profile.validate())
	_validate_v101_block(profile.base, false, source, "base", issues)
	_validate_v101_block(profile.growth, true, source, "growth", issues)
	if profile.promoted_growth_x2 != null:
		_validate_v101_block(profile.promoted_growth_x2, true, source, "promoted_growth_x2", issues)
	if level < MIN_LEVEL or level > MAX_V101_LEVEL:
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, source, "level", "Outside playable pilot bounds.")
	if contributions.size() > MAX_V101_CONTRIBUTIONS:
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, source, "contributions", "Too many rows for safe integer arithmetic.")
		diagnostics.merge(issues)
		return null
	for index: int in contributions.size():
		var row: TypedStatContribution = contributions[index]
		var path := "contributions[%d]" % index
		if row == null:
			issues.add(ValidationResult.CODE_NULL_VALUE, source, path, "Contribution required.")
		else:
			issues.merge(row.validate(path))
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	var flat: Dictionary = {}
	var pct: Dictionary = {}
	for row: TypedStatContribution in contributions:
		var sums: Dictionary = flat if row.modifier_kind == StatRegistry.FLAT else pct
		sums[row.stat_id] = int(sums.get(row.stat_id, 0)) + row.value
	var steps: int = _growth_steps(profile, level)
	var result := StatBlock.new()
	for id: StringName in StatRegistry.INTEGER_IDS:
		var resolved := _final_scaled(
			_at_level(profile, id, level), int(flat.get(id, 0)), int(pct.get(id, 0)), StatRegistry.BPS
		)
		result.set_integer(id, clampi(resolved, StatRegistry.min_integer(id), StatRegistry.max_integer(id)))
	result.move_speed = clampf(
		profile.base.move_speed + profile.growth.move_speed * steps
		+ float(flat.get(StatRegistry.MOVE_SPEED, 0)), 0.0, StatRegistry.MAX_MOVE_SPEED
	)
	return result


static func _validate_v101_block(
	block: StatBlock, growth: bool, source: String, path: String, issues: ValidationResult
) -> void:
	for id: StringName in StatRegistry.INTEGER_IDS:
		var value := block.get_integer(id)
		var lower: int = 0 if growth else StatRegistry.min_integer(id)
		var upper: int = StatRegistry.MAX_VALUE if growth else StatRegistry.max_integer(id)
		if value < lower or value > upper:
			issues.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + "." + String(id), "Outside stat bounds.")
	if not is_finite(block.move_speed):
		issues.add(ValidationResult.CODE_NOT_FINITE, source, path + ".move_speed", "Movement must be finite.")
	elif block.move_speed < 0.0 or block.move_speed > StatRegistry.MAX_MOVE_SPEED:
		issues.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".move_speed", "Movement outside pilot bounds.")
