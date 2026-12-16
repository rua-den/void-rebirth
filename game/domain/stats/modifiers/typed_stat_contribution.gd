class_name TypedStatContribution
extends RefCounted
## C03 signed, stat-specific contribution shared by future equipment and passive adapters.
## Source identity is provenance, not ownership; item ownership is checked upstream.

var source_id: StringName = &""
var stat_id: StringName = &""
var modifier_kind: StringName = &""
var value: int = 0


static func create(
	p_source_id: StringName, p_stat_id: StringName, p_modifier_kind: StringName, p_value: int
) -> TypedStatContribution:
	var row := TypedStatContribution.new()
	row.source_id = p_source_id
	row.stat_id = p_stat_id
	row.modifier_kind = p_modifier_kind
	row.value = p_value
	return row


func duplicate_contribution() -> TypedStatContribution:
	return TypedStatContribution.create(source_id, stat_id, modifier_kind, value)


func validate(path: String) -> ValidationResult:
	var result := ValidationResult.new()
	var source := String(source_id)
	if source_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, path + ".source_id", "Required.")
	if not StatRegistry.is_known(stat_id):
		result.add(StatRegistry.CODE_UNKNOWN_STAT, source, path + ".stat_id", "Unregistered stat.")
	match modifier_kind:
		StatRegistry.FLAT:
			if value < -StatRegistry.MAX_FLAT or value > StatRegistry.MAX_FLAT:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".value", "Flat out of bounds.")
		StatRegistry.PERCENT_BPS:
			if not StatRegistry.allows_percent(stat_id):
				result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".modifier_kind", "Percent not allowed for stat.")
			if value < -StatRegistry.MAX_PERCENT_BPS or value > StatRegistry.MAX_PERCENT_BPS:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".value", "Percent out of bounds.")
		_:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".modifier_kind", "Unregistered modifier kind.")
	return result
