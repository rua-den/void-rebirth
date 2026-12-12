class_name ValidationIssue
extends RefCounted
## One diagnostic: stable code, the id of the validated source, the field path and a message.
## Validators report issues; they never clamp or repair the offending value.

var code: StringName = &""
var source_id: String = ""
var field_path: String = ""
var message: String = ""


static func create(
	p_code: StringName, p_source_id: String, p_field_path: String, p_message: String
) -> ValidationIssue:
	var issue := ValidationIssue.new()
	issue.code = p_code
	issue.source_id = p_source_id
	issue.field_path = p_field_path
	issue.message = p_message
	return issue


func describe() -> String:
	return "[%s] %s @ %s: %s" % [code, source_id, field_path, message]
