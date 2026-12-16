class_name ItemRollRule
extends RefCounted
## One authored quality-specific inclusive roll range. Empty affix_id denotes main stat.
## No RNG or owner state; template validates uniqueness and quality coverage.

var quality_id: StringName = &""
var affix_id: StringName = &""
var stat_id: StringName = &""
var kind: StringName = &""
var minimum: int = 0
var maximum: int = 0


static func create(quality: StringName, affix: StringName, stat: StringName,
		modifier_kind: StringName, low: int, high: int) -> ItemRollRule:
	var rule := ItemRollRule.new()
	rule.quality_id = quality
	rule.affix_id = affix
	rule.stat_id = stat
	rule.kind = modifier_kind
	rule.minimum = low
	rule.maximum = high
	return rule


func validate(source: StringName, path: String) -> ValidationResult:
	var result := TypedStatContribution.create(source, stat_id, kind, minimum).validate(path + ".min")
	result.merge(TypedStatContribution.create(source, stat_id, kind, maximum).validate(path + ".max"))
	if minimum > maximum:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, String(source), path, "Inverted roll range.")
	return result


func matches(quality: StringName, row: ItemRolledValue) -> bool:
	return row != null and quality_id == quality and affix_id == row.affix_id \
		and stat_id == row.stat_id and kind == row.kind \
		and row.value >= minimum and row.value <= maximum
