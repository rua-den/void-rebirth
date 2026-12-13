class_name SaveLoadResult
extends RefCounted

const STATUS_LOADED: StringName = &"loaded"
const STATUS_NEW_PROFILE: StringName = &"new_profile"
const STATUS_RECOVERED_BACKUP: StringName = &"recovered_backup"
const STATUS_FAILED: StringName = &"failed"

var status: StringName = STATUS_FAILED
var snapshot: SaveSnapshot
var source_path: String = ""
var diagnostics: ValidationResult = ValidationResult.new()
var notices: Array[String] = []

func has_profile() -> bool:
	return snapshot != null
