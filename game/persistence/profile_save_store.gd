class_name ProfileSaveStore
extends RefCounted
## Local versioned JSON storage. D07 checkpoint timing belongs to the application caller.

const FILE_NAME := "profile.json"
const TEMP_NAME := "profile.json.tmp"
const BACKUP_NAME := "profile.json.bak"
const CORRUPT_NAME := "profile.corrupt.json"
const UNSUPPORTED_NAME := "profile.unsupported.json"

var save_directory: String = "user://saves/"
## Validated catalog projection: template_id -> slot. Set from ItemCatalog before load/save;
## missing templates reject inventory candidates and invalid equipment is dropped with a notice.
var template_slots: Dictionary = {}
## Optional application-specific check run before a decoded candidate can win over its backup.
## Signature: (profile: Dictionary) -> ValidationResult.
var candidate_validator: Callable
## Optional deterministic fault hook for F13 storage-boundary tests. Signature: (phase: String) -> bool.
## A true return simulates interruption at that durable protocol boundary.
var fault_hook: Callable

static func create(directory: String = "user://saves/") -> ProfileSaveStore:
	var store := ProfileSaveStore.new()
	store.save_directory = directory.trim_suffix("/") + "/"
	return store

func load_snapshot() -> SaveLoadResult:
	var result := SaveLoadResult.new()
	var primary := save_directory + FILE_NAME
	var backup := save_directory + BACKUP_NAME
	if not FileAccess.file_exists(primary) and not FileAccess.file_exists(backup):
		result.status = SaveLoadResult.STATUS_NEW_PROFILE
		result.snapshot = SaveSnapshot.create(ProfileSaveCodec.new_profile())
		result.notices.append("No save file found; started a new profile.")
		return result
	for path: String in [primary, backup]:
		if not FileAccess.file_exists(path):
			continue
		var opened := FileAccess.open(path, FileAccess.READ)
		if opened == null:
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", path, "Unable to read candidate: %s" % error_string(FileAccess.get_open_error()))
			continue
		var text := opened.get_as_text()
		opened.close()
		var decoded := ProfileSaveCodec.decode(text, template_slots)
		var diagnostics: ValidationResult = decoded["diagnostics"]
		if diagnostics.is_valid() and candidate_validator.is_valid():
			var candidate_issues: ValidationResult = candidate_validator.call(decoded["data"])
			if candidate_issues == null or not candidate_issues.is_valid():
				if candidate_issues != null:
					diagnostics.merge(candidate_issues)
				else:
					diagnostics.add(ValidationResult.CODE_NULL_VALUE, "application", path, "Candidate validator returned no result.")
		if diagnostics.is_valid():
			result.status = SaveLoadResult.STATUS_LOADED if path == primary else SaveLoadResult.STATUS_RECOVERED_BACKUP
			result.snapshot = SaveSnapshot.create(decoded["data"])
			result.source_path = path
			if path == backup:
				result.notices.append("Primary save was unavailable; recovered the backup.")
			result.notices.append_array(decoded.get("notices", []))
			return result
		var future: bool = _is_future_version_text(text)
		var quarantine_path: String = _quarantine_path(future)
		var quarantine_error: int = ERR_CANT_CREATE if _interrupt("before_candidate_quarantine") else OK
		if quarantine_error == OK and not future and FileAccess.file_exists(quarantine_path):
			quarantine_error = DirAccess.remove_absolute(ProjectSettings.globalize_path(quarantine_path))
		if quarantine_error == OK:
			quarantine_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(quarantine_path))
		if quarantine_error != OK:
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", path, "Invalid candidate could not be quarantined: %s" % error_string(quarantine_error))
			result.notices.append("Invalid save candidate could not be quarantined: %s" % path)
		else:
			result.notices.append("Invalid save candidate quarantined: %s" % quarantine_path)
		result.diagnostics.merge(diagnostics)
	result.status = SaveLoadResult.STATUS_FAILED
	return result

func save_snapshot(snapshot: SaveSnapshot) -> SaveResult:
	var result := SaveResult.new()
	if snapshot == null:
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "profile", "$", "Snapshot is null.")
		return result
	var data := snapshot.duplicate_data()
	result.diagnostics = ProfileSaveCodec.validate(data, template_slots)
	if not result.diagnostics.is_valid():
		return result
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_directory)) != OK:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", save_directory, "Unable to create save directory.")
		return result
	var temp := save_directory + TEMP_NAME
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Unable to open temp file: %s" % error_string(FileAccess.get_open_error()))
		return result
	file.store_string(JSON.stringify(data, "\t", false))
	file.flush()
	file.close()
	if _interrupt("after_temp_write"):
		return _io_failure(result, temp, "Injected interruption after temp write.")
	var verify_file := FileAccess.open(temp, FileAccess.READ)
	if verify_file == null:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Unable to read back temp file.")
		return result
	var verify := ProfileSaveCodec.decode(verify_file.get_as_text(), template_slots)
	verify_file.close()
	if not verify["diagnostics"].is_valid() or verify["data"] != data:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.merge(verify["diagnostics"])
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Temp readback did not match snapshot.")
		return result
	if _interrupt("after_temp_verify"):
		return _io_failure(result, temp, "Injected interruption after temp verification.")
	var primary := save_directory + FILE_NAME
	var backup := save_directory + BACKUP_NAME
	var abs_primary := ProjectSettings.globalize_path(primary)
	var abs_backup := ProjectSettings.globalize_path(backup)
	var abs_temp := ProjectSettings.globalize_path(temp)
	var primary_exists: bool = FileAccess.file_exists(primary)
	var primary_inspection: Dictionary = _inspect_candidate(primary) if primary_exists else {"usable": false, "future": false}
	if primary_exists and bool(primary_inspection.usable):
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(abs_backup)
		if DirAccess.rename_absolute(abs_primary, abs_backup) != OK:
			result.status = SaveResult.STATUS_IO_ERROR
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", primary, "Could not rotate primary save to backup.")
			return result
		if _interrupt("after_primary_to_backup"):
			return _io_failure(result, backup, "Injected interruption after backup rotation.")
	elif primary_exists:
		# Never rotate an invalid or unreadable primary over a usable backup. Retire it only
		# after the replacement temp has passed validation, then leave the backup untouched.
		var quarantine_path: String = _quarantine_path(bool(primary_inspection.future))
		if _interrupt("before_primary_quarantine"):
			return _io_failure(result, primary, "Injected failure before invalid primary quarantine; existing backup retained.")
		if not bool(primary_inspection.future) and FileAccess.file_exists(quarantine_path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(quarantine_path)) != OK:
				return _io_failure(result, quarantine_path, "Previous corrupt save could not be removed; existing backup retained.")
		if DirAccess.rename_absolute(abs_primary, ProjectSettings.globalize_path(quarantine_path)) != OK:
			return _io_failure(result, primary, "Invalid primary could not be quarantined; existing backup retained.")
		if _interrupt("after_primary_quarantine"):
			return _io_failure(result, quarantine_path, "Injected interruption after invalid primary quarantine; existing backup retained.")
	if DirAccess.rename_absolute(abs_temp, abs_primary) != OK:
		if FileAccess.file_exists(backup) and not FileAccess.file_exists(primary):
			DirAccess.rename_absolute(abs_backup, abs_primary)
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Could not promote temp save; prior save retained where possible.")
		return result
	if _interrupt("after_temp_to_primary"):
		return _io_failure(result, primary, "Injected interruption after primary replacement.")
	result.status = SaveResult.STATUS_OK
	return result


func _interrupt(phase: String) -> bool:
	return fault_hook.is_valid() and bool(fault_hook.call(phase))


func _next_unsupported_path() -> String:
	var base := save_directory + UNSUPPORTED_NAME
	if not FileAccess.file_exists(base):
		return base
	var stem := UNSUPPORTED_NAME.trim_suffix(".json")
	var suffix := 1
	while FileAccess.file_exists(save_directory + "%s.%d.json" % [stem, suffix]):
		suffix += 1
	return save_directory + "%s.%d.json" % [stem, suffix]


func _quarantine_path(future: bool) -> String:
	return _next_unsupported_path() if future else save_directory + CORRUPT_NAME


func _is_future_version_text(text: String) -> bool:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary:
		return false
	var version: Variant = parser.data.get("save_version", null)
	return ProfileSaveCodec._is_safe_integer(version) and int(version) > ProfileSaveCodec.SAVE_VERSION


func _inspect_candidate(path: String) -> Dictionary:
	var opened := FileAccess.open(path, FileAccess.READ)
	if opened == null:
		return {"usable": false, "future": false}
	var text: String = opened.get_as_text()
	opened.close()
	var future: bool = _is_future_version_text(text)
	if future:
		return {"usable": false, "future": true}
	var decoded := ProfileSaveCodec.decode(text, template_slots)
	var diagnostics: ValidationResult = decoded["diagnostics"]
	if not diagnostics.is_valid():
		return {"usable": false, "future": false}
	if candidate_validator.is_valid():
		var candidate_issues: ValidationResult = candidate_validator.call(decoded["data"])
		return {"usable": candidate_issues != null and candidate_issues.is_valid(), "future": false}
	return {"usable": true, "future": false}


func _io_failure(result: SaveResult, path: String, message: String) -> SaveResult:
	result.status = SaveResult.STATUS_IO_ERROR
	result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", path, message)
	return result
