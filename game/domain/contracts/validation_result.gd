class_name ValidationResult
extends RefCounted
## Ordered collection of ValidationIssue values. Valid means "no issues".

const CODE_EMPTY_ID: StringName = &"empty_id"
const CODE_DUPLICATE_ID: StringName = &"duplicate_id"
const CODE_NULL_VALUE: StringName = &"null_value"
const CODE_UNKNOWN_CLASS: StringName = &"unknown_class_id"
const CODE_NOT_FINITE: StringName = &"not_finite"
const CODE_NOT_POSITIVE: StringName = &"not_positive"
const CODE_NEGATIVE: StringName = &"negative"
const CODE_OUT_OF_RANGE: StringName = &"out_of_range"
const CODE_UNKNOWN_KIND: StringName = &"unknown_kind"
const CODE_DUPLICATE_SEQUENCE: StringName = &"duplicate_sequence"
const CODE_OUT_OF_ORDER_SEQUENCE: StringName = &"out_of_order_sequence"

var issues: Array[ValidationIssue] = []


func add(code: StringName, source_id: String, field_path: String, message: String) -> void:
	issues.append(ValidationIssue.create(code, source_id, field_path, message))


func merge(other: ValidationResult) -> void:
	for issue: ValidationIssue in other.issues:
		issues.append(issue)


func is_valid() -> bool:
	return issues.is_empty()


func has_issue(code: StringName, field_path: String) -> bool:
	for issue: ValidationIssue in issues:
		if issue.code == code and issue.field_path == field_path:
			return true
	return false


func has_code(code: StringName) -> bool:
	for issue: ValidationIssue in issues:
		if issue.code == code:
			return true
	return false


func summary() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for issue: ValidationIssue in issues:
		lines.append(issue.describe())
	return "\n".join(lines)
