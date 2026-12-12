class_name StatContribution
extends RefCounted
## One source's contribution to final stats (D15-h): flat additions and whole-number percent
## points per stat. F11/F12 will supply these; F02 defines only the input shape. Both blocks
## must be nonnegative (negative modifiers are not part of the delegated MVP rules).

var source_id: StringName = &""
var flat: StatBlock = StatBlock.new()
var pct: StatBlock = StatBlock.new()


static func create(p_source_id: StringName, p_flat: StatBlock, p_pct: StatBlock) -> StatContribution:
	var contribution := StatContribution.new()
	contribution.source_id = p_source_id
	contribution.flat = p_flat.duplicate_block()
	contribution.pct = p_pct.duplicate_block()
	return contribution


func duplicate_contribution() -> StatContribution:
	return StatContribution.create(source_id, flat, pct)


func validate(path: String) -> ValidationResult:
	var result: ValidationResult = flat.validate_nonnegative(String(source_id), path + ".flat")
	result.merge(pct.validate_nonnegative(String(source_id), path + ".pct"))
	return result
