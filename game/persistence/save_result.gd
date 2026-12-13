class_name SaveResult
extends RefCounted

const STATUS_OK: StringName = &"ok"
const STATUS_INVALID: StringName = &"invalid"
const STATUS_IO_ERROR: StringName = &"io_error"

var status: StringName = STATUS_INVALID
var diagnostics: ValidationResult = ValidationResult.new()

func succeeded() -> bool:
	return status == STATUS_OK
