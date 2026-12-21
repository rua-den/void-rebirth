class_name AttributeScalingRule
extends RefCounted
## D14/C03 authored mapping from one primary attribute to one typed modifier.
## The generic resolver embeds no numbers; authored coefficient tables live in FixtureStatTables
## and are exposed through class_rules()/family_rules() (P0-WP01, EXT-06).

var attribute_id: StringName = &""
var stat_id: StringName = &""
var modifier_kind: StringName = &""
var per_point: int = 0


static func create(
	p_attribute_id: StringName, p_stat_id: StringName, p_kind: StringName, p_per_point: int
) -> AttributeScalingRule:
	var rule := AttributeScalingRule.new()
	rule.attribute_id = p_attribute_id
	rule.stat_id = p_stat_id
	rule.modifier_kind = p_kind
	rule.per_point = p_per_point
	return rule


## Resolves rules into the same typed rows consumed by item and passive contributions.
## Validates all rows before returning any output. Diagnostics distinguish rejection
## from an empty successful array. Source distinguishes profile/weapon ownership.
static func resolve(
	allocation: AttributeAllocation, source: StringName, rules: Array[AttributeScalingRule],
	diagnostics: ValidationResult
) -> Array[TypedStatContribution]:
	return _resolve(allocation, null, source, rules, diagnostics)


## W2 bridge: uses the same effective snapshot as action preparation. Convert
## each signed rule to native contribution units by truncating toward zero.
static func resolve_effective(
	snapshot: EffectivePrimarySnapshot, source: StringName, rules: Array[AttributeScalingRule],
	diagnostics: ValidationResult
) -> Array[TypedStatContribution]:
	if snapshot != null:
		var check := snapshot.validate()
		if not check.is_valid():
			diagnostics.merge(check)
			return []
	return _resolve(null, snapshot, source, rules, diagnostics)


@warning_ignore("integer_division")
static func _resolve(
	allocation: AttributeAllocation, snapshot: EffectivePrimarySnapshot,
	source: StringName, rules: Array[AttributeScalingRule], diagnostics: ValidationResult
) -> Array[TypedStatContribution]:
	var issues := ValidationResult.new()
	var rows: Array[TypedStatContribution] = []
	if (allocation == null and snapshot == null) or source == &"":
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "attribute_scaling", "inputs", "Allocation and source required.")
		return rows
	if rules.size() > StatCalculator.MAX_V101_CONTRIBUTIONS:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, String(source), "rules", "Too many rules.")
		return rows
	var seen: Dictionary = {}
	for index: int in rules.size():
		var rule: AttributeScalingRule = rules[index]
		var path := "rules[%d]" % index
		if rule == null:
			issues.add(ValidationResult.CODE_NULL_VALUE, String(source), path, "Rule required.")
			continue
		if not AttributeAllocation.IDS.has(rule.attribute_id):
			issues.add(ValidationResult.CODE_UNKNOWN_KIND, String(source), path + ".attribute_id", "Unknown attribute.")
			continue
		# Validate coefficient even if zero points are currently allocated.
		var unit := TypedStatContribution.create(source, rule.stat_id, rule.modifier_kind, rule.per_point)
		var check := unit.validate(path)
		issues.merge(check)
		if not check.is_valid():
			continue
		var key := [rule.attribute_id, rule.stat_id, rule.modifier_kind]
		if seen.has(key):
			issues.add(ValidationResult.CODE_DUPLICATE_ID, String(source), path, "Duplicate attribute/stat/kind rule.")
			continue
		seen[key] = true
		var value := (rule.per_point * allocation.points(rule.attribute_id) if allocation != null
			else rule.per_point * snapshot.value_q(rule.attribute_id) / EffectivePrimarySnapshot.SCALE)
		var row := TypedStatContribution.create(source, rule.stat_id, rule.modifier_kind, value)
		issues.merge(row.validate(path))
		if row.value != 0:
			rows.append(row)
	if not issues.is_valid():
		diagnostics.merge(issues)
		rows.clear()
	return rows


## Class-level attribute rules (STR/AGI/VIT/INT per point), authored in FixtureStatTables.
static func class_rules() -> Array[AttributeScalingRule]:
	var rules: Array[AttributeScalingRule] = []
	for attribute_id: StringName in [&"str", &"agi", &"vit", &"int"]:
		for row: Array in FixtureStatTables.ATTRIBUTE_COEFFICIENTS[attribute_id]:
			rules.append(create(attribute_id, row[0], StatRegistry.FLAT, int(row[1])))
	return rules


## Weapon-family rule: the family's scaling attribute adds +1 ATK on its channel per point.
## Unknown families return an empty array (no scaling); callers choose the source id.
static func family_rules(family_id: StringName) -> Array[AttributeScalingRule]:
	var rules: Array[AttributeScalingRule] = []
	if FixtureStatTables.FAMILY_SCALING.has(family_id):
		var row: Array = FixtureStatTables.FAMILY_SCALING[family_id]
		rules.append(create(row[0], row[1], StatRegistry.FLAT, FixtureStatTables.FAMILY_SCALING_PER_POINT))
	return rules
