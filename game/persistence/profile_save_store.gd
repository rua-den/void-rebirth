class_name ProfileSaveStore
extends RefCounted
## Local versioned JSON storage. D07 checkpoint timing belongs to the application caller.

const FILE_NAME := "profile.json"
const TEMP_NAME := "profile.json.tmp"
const BACKUP_NAME := "profile.json.bak"
const CORRUPT_NAME := "profile.corrupt.json"
const UNSUPPORTED_NAME := "profile.unsupported.json"
## One-time byte copy of the last v2 save. Never loaded, rotated or overwritten.
const V2_COPY_NAME := "profile.v2.json"
const V2_COPY_TEMP_NAME := "profile.v2.json.tmp"
const V8_COPY_NAME := "profile.v8.json"
const V8_COPY_TEMP_NAME := "profile.v8.json.tmp"
const _CONTENT_UNAVAILABLE: StringName = &"content_unavailable"
const _PROGRESSION_UNITS_UNAVAILABLE: StringName = &"progression_units_unavailable"
const _FIRST_LOOT_POLICY_UNAVAILABLE: StringName = &"first_loot_policy_unavailable"
const _WALLET_WIRE_UNAVAILABLE: StringName = &"wallet_wire_unavailable"
const _LOOP_SCHEMA_UNAVAILABLE: StringName = &"loop_schema_unavailable"
const CODE_V101_PRIOR_PRIMARY: StringName = &"verified_prior_primary_required"
const CODE_V101_SAVE_BUSY: StringName = &"v101_save_busy"
const CODE_V101_SAVE_CHANGED: StringName = &"v101_save_changed"
const _LEASE_PORT_START := 24576
const _LEASE_PORT_COUNT := 8192

var save_directory: String = "user://saves/"
const V101_DIRECTORY := "user://saves_v101/"
var _wire_version: int = ProfileSaveCodec.SAVE_VERSION
var _v101_directory: String = ""
var _v101_catalog: Dictionary = {}
var _v101_skill_catalog: Dictionary = {}
var _v101_has_observed_files := false
var _v101_observed_hashes: Array[String] = []
## Validated catalog projection: template_id -> slot. Set from ItemCatalog before load/save;
## missing templates reject inventory candidates and invalid equipment is dropped with a notice.
var template_slots: Dictionary = {}
## Optional application-specific check run before a decoded candidate can win over its backup.
## Signature: (profile: Dictionary) -> ValidationResult.
var candidate_validator: Callable
## Optional deterministic fault hook for F13 storage-boundary tests. Signature: (phase: String) -> bool.
## A true return simulates interruption at that durable protocol boundary.
var fault_hook: Callable
var _async_running: AsyncCheckpoint
var _async_queued: AsyncCheckpoint

## One off-frame wave-boundary checkpoint. The snapshot is detached on the main thread; the worker
## runs the unchanged synchronous protocol (validate, lease, temp, verify, rename) on that copy and
## touches no scene-tree node. The outcome is NOT durable until `result` reports success after the
## main thread has joined it (`is_finished()` / `wait()` / store `poll_async()` / `wait_async()`).
class AsyncCheckpoint extends RefCounted:
	var snapshot: SaveSnapshot
	var prior_primary: VerifiedV101Primary
	## Main-thread callable `(result: SaveResult) -> void`; never called for a superseded handle.
	var completion: Callable
	var result: SaveResult
	## True when a newer checkpoint replaced this one before it started; nothing was written.
	var superseded := false
	var _task_id := -1
	var _joined := false
	var _store: ProfileSaveStore

	func is_finished() -> bool:
		return superseded or _joined or (_task_id >= 0 and WorkerThreadPool.is_task_completed(_task_id))

	func is_committed() -> bool:
		return _joined and result != null and result.succeeded()

	## Blocking join point (explicit, never a sleep). Safe to call repeatedly.
	func wait() -> void:
		if _store != null and not _joined:
			_store.wait_async()


## Optional precondition for a single existing V2 writer. The reader never
## recovers an alternate file, repairs state, or holds a writer open.
class VerifiedV101Primary extends RefCounted:
	var _store_id: int
	var _path: String
	var _digest: String
	var _snapshot: SaveSnapshot

	func data() -> Dictionary:
		return _snapshot.duplicate_data() if _snapshot != null else {}

	func matches(other: VerifiedV101Primary) -> bool:
		return (other != null and other._store_id == _store_id and other._path == _path
			and other._digest == _digest and other.data() == data())


## Inspect the actual primary via the existing validated read, never via
## load_snapshot() (which may fall back to backup or quarantine evidence).
func capture_verified_v101_primary(diag: ValidationResult) -> VerifiedV101Primary:
	if diag == null or not diag.is_valid():
		return null
	wait_async()
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION or not _directory_valid():
		_prior_primary_issue(diag, save_directory)
		return null
	var path := save_directory + FILE_NAME
	var fingerprint := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	var read := _inspect_existing(path)
	if (fingerprint.is_empty() or read.classification != &"valid"
			or not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != fingerprint):
		_prior_primary_issue(diag, path)
		return null
	var proof := VerifiedV101Primary.new()
	proof._store_id = get_instance_id()
	proof._path = path
	proof._digest = fingerprint
	proof._snapshot = SaveSnapshot.create(read.data)
	return proof


## Start an off-frame checkpoint of a detached snapshot (V2 stores only). At most one write runs;
## a newer request supersedes an older one that has not started. Returns null for a V1 store.
func begin_async_checkpoint(snapshot: SaveSnapshot, completion: Callable = Callable(),
		prior_primary: VerifiedV101Primary = null) -> AsyncCheckpoint:
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION or snapshot == null:
		return null
	var handle := AsyncCheckpoint.new()
	handle.snapshot = snapshot
	handle.prior_primary = prior_primary
	handle.completion = completion
	handle._store = self
	if _async_running != null:
		if _async_queued != null:
			_async_queued.superseded = true
			_async_queued._store = null
		_async_queued = handle
		return handle
	_start_async(handle)
	return handle


func has_pending_async() -> bool:
	return _async_running != null or _async_queued != null


## Main-thread pump: join a finished write, run its completion, and start the queued successor.
func poll_async() -> void:
	if _async_running != null and WorkerThreadPool.is_task_completed(_async_running._task_id):
		_finish_async(_async_running)


## Normal callers must use this explicit main-thread drain before synchronous I/O,
## profile mutation, or teardown. It joins every queued successor and dispatches
## each completion in order.
func wait_async() -> void:
	while _async_running != null:
		_finish_async(_async_running)


func _start_async(handle: AsyncCheckpoint) -> void:
	_async_running = handle
	handle._task_id = WorkerThreadPool.add_task(_run_async.bind(handle), false, "profile_checkpoint")


func _run_async(handle: AsyncCheckpoint) -> void:
	handle.result = _save_snapshot_now(handle.snapshot, handle.prior_primary)


func _finish_async(handle: AsyncCheckpoint) -> void:
	if handle._joined or handle._task_id < 0:
		return
	WorkerThreadPool.wait_for_task_completion(handle._task_id)
	handle._joined = true
	if _async_running == handle:
		_async_running = null
	var next := _async_queued
	_async_queued = null
	if next != null:
		_start_async(next)
	if handle.completion.is_valid():
		handle.completion.call(handle.result)


func _notification(what: int) -> void:
	# PREDELETE is only a last-resort lifecycle fallback. The normal path is
	# wait_async(), which dispatches completions. Destruction joins the running
	# worker without invoking application callbacks; queued work is abandoned.
	if what == NOTIFICATION_PREDELETE and _async_running != null:
		WorkerThreadPool.wait_for_task_completion(_async_running._task_id)
		if _async_queued != null:
			_async_queued = null


static func create(directory: String = "user://saves/") -> ProfileSaveStore:
	var store := ProfileSaveStore.new()
	store.save_directory = directory.trim_suffix("/") + "/"
	return store

## Same durable protocol, separate closed v2 namespace. Subdirectories are for isolated tests.
static func create_v101(catalog: Dictionary, diag: ValidationResult,
		directory: String = V101_DIRECTORY, skill_catalog: Dictionary = {}) -> ProfileSaveStore:
	var normalized := directory.trim_suffix("/") + "/"
	if not normalized.begins_with(V101_DIRECTORY) or ".." in normalized or "\\" in normalized:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "storage", directory, "v2 requires its own save namespace.")
		return null
	var detached := V101ProfileItems.detach_catalog(catalog, diag)
	if not diag.is_valid():
		return null
	var store := ProfileSaveStore.new()
	store._wire_version = V101ProfileSaveCodec.SAVE_VERSION
	store._v101_directory = normalized
	store.save_directory = normalized
	store._v101_catalog = detached
	store._v101_skill_catalog = skill_catalog.duplicate(true)
	return store


## Composition must select its compatible profile contract before any I/O.
func wire_version() -> int:
	return _wire_version


func _directory_valid() -> bool:
	if _wire_version == ProfileSaveCodec.SAVE_VERSION:
		return not (save_directory.trim_suffix("/") + "/").begins_with(V101_DIRECTORY)
	return _wire_version == V101ProfileSaveCodec.SAVE_VERSION and save_directory == _v101_directory


func _decode_wire(json_text: String) -> Dictionary:
	if _wire_version == V101ProfileSaveCodec.SAVE_VERSION:
		return V101ProfileSaveCodec.decode(json_text, _v101_catalog, _v101_skill_catalog)
	return ProfileSaveCodec.decode(json_text, template_slots)


func load_snapshot() -> SaveLoadResult:
	wait_async()
	var result := SaveLoadResult.new()
	if not _directory_valid():
		result.status = SaveLoadResult.STATUS_FAILED
		result.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "storage", save_directory, "Incompatible save namespace.")
		return result
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION:
		return _load_candidate(result)
	var lease := _try_v101_lease(result.diagnostics)
	if lease == null:
		return result
	var loaded := _load_candidate(result)
	if loaded.has_profile():
		_observe_v101_files()
	lease.close()
	return loaded


func _load_candidate(result: SaveLoadResult) -> SaveLoadResult:
	var primary := save_directory + FILE_NAME
	var backup := save_directory + BACKUP_NAME
	if not FileAccess.file_exists(primary) and not FileAccess.file_exists(backup):
		# Do not silently create a new v2 profile over a failed recovery.
		if _wire_version == V101ProfileSaveCodec.SAVE_VERSION and _has_v101_archives():
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", save_directory, "Archived v2 candidates require recovery before initialization.")
			return result
		result.status = SaveLoadResult.STATUS_NEW_PROFILE
		result.snapshot = SaveSnapshot.create(V101ProfileSaveCodec.new_profile() if _wire_version == V101ProfileSaveCodec.SAVE_VERSION else ProfileSaveCodec.new_profile())
		result.notices.append("No save file found; started a new profile.")
		return result
	var v101_inspections := _preflight_v101(primary, backup, result.diagnostics)
	if not result.diagnostics.is_valid():
		return result
	for path: String in [primary, backup]:
		var inspected: Dictionary = v101_inspections[path] if v101_inspections.has(path) else _inspect_existing(path)
		var classification: StringName = inspected.classification
		if classification == &"missing":
			continue
		var diagnostics: ValidationResult = inspected.diagnostics
		if classification == &"valid":
			result.status = SaveLoadResult.STATUS_LOADED if path == primary else SaveLoadResult.STATUS_RECOVERED_BACKUP
			result.snapshot = SaveSnapshot.create(inspected.data)
			result.source_path = path
			if path == backup:
				result.notices.append("Primary save was unavailable; recovered the backup.")
			result.notices.append_array(inspected.notices)
			return result
		if classification == &"unclassified":
			result.diagnostics.merge(diagnostics)
			result.notices.append("Unclassified save candidate retained for recovery: %s" % path)
			continue
		var quarantine_path: String = _quarantine_path(classification)
		var quarantine_error: int = _quarantine_file(path, quarantine_path, classification, "before_candidate_quarantine")
		if quarantine_error != OK:
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", path, "Invalid candidate could not be quarantined: %s" % error_string(quarantine_error))
			result.notices.append("Invalid save candidate could not be quarantined: %s" % path)
		else:
			result.notices.append("Invalid save candidate quarantined: %s" % quarantine_path)
		result.diagnostics.merge(diagnostics)
	result.status = SaveLoadResult.STATUS_FAILED
	return result

## No disk I/O: in-memory reward commits and durable writes use the same
## V2 catalog binding and application-specific checks. Supply normalized wire values.
func validate_v101_candidate(data: Dictionary, check_items: bool = true) -> ValidationResult:
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION:
		var wrong_binding := ValidationResult.new()
		wrong_binding.add(ValidationResult.CODE_UNKNOWN_KIND, "storage", "checkpoint", "Expected a bound V2 store.")
		return wrong_binding
	var diagnostics := V101ProfileSaveCodec.validate(data, _v101_catalog, _v101_skill_catalog, check_items)
	if diagnostics.is_valid() and candidate_validator.is_valid():
		var issues: ValidationResult = candidate_validator.call(data.duplicate(true))
		if issues == null:
			diagnostics.add(ValidationResult.CODE_NULL_VALUE, "application", "checkpoint", "Candidate validator returned no result.")
		else:
			diagnostics.merge(issues)
	return diagnostics


func save_snapshot(snapshot: SaveSnapshot, prior_primary: VerifiedV101Primary = null) -> SaveResult:
	# A synchronous caller always observes every earlier asynchronous checkpoint committed first.
	wait_async()
	return _save_snapshot_now(snapshot, prior_primary)


func _save_snapshot_now(snapshot: SaveSnapshot, prior_primary: VerifiedV101Primary = null) -> SaveResult:
	var result := SaveResult.new()
	if not _directory_valid():
		return _io_failure(result, save_directory, "Incompatible save namespace.")
	if snapshot == null:
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "profile", "$", "Snapshot is null.")
		return result
	var data := snapshot.duplicate_data()
	if _wire_version == V101ProfileSaveCodec.SAVE_VERSION:
		data = SaveWireNumbers.normalize(data)
		result.diagnostics = validate_v101_candidate(data)
	else:
		result.diagnostics = ProfileSaveCodec.validate(data, template_slots)
	if not result.diagnostics.is_valid():
		return result
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION:
		return _checkpoint_candidate(data, prior_primary, result)
	var lease := _try_v101_lease(result.diagnostics)
	if lease == null:
		result.status = SaveResult.STATUS_IO_ERROR
		return result
	var saved := _checkpoint_candidate(data, prior_primary, result)
	lease.close()
	return saved


func _checkpoint_candidate(data: Dictionary, prior_primary: VerifiedV101Primary, result: SaveResult) -> SaveResult:
	var primary := save_directory + FILE_NAME
	var backup := save_directory + BACKUP_NAME
	var v101_inspections := _preflight_v101(primary, backup, result.diagnostics)
	if not result.diagnostics.is_valid():
		return result
	if prior_primary != null and not _matches_prior_primary(prior_primary, primary, v101_inspections.get(primary, {})):
		_prior_primary_issue(result.diagnostics, primary)
		return result
	var is_v101 := _wire_version == V101ProfileSaveCodec.SAVE_VERSION
	var before: Array[String] = []
	if is_v101:
		before = _v101_file_hashes()
		if before.is_empty():
			return _io_failure(result, save_directory, "Unable to verify the existing save files.")
		if _v101_has_observed_files and before != _v101_observed_hashes:
			return _v101_save_changed(result)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_directory)) != OK:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", save_directory, "Unable to create save directory.")
		return result
	if is_v101 and not _retain_previous_version(primary, backup, v101_inspections, result):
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
	var verify := _decode_wire(verify_file.get_as_text())
	verify_file.close()
	if not verify["diagnostics"].is_valid() or verify["data"] != data:
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.merge(verify["diagnostics"])
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Temp readback did not match snapshot.")
		return result
	if _interrupt("after_temp_verify"):
		return _io_failure(result, temp, "Injected interruption after temp verification.")
	# The lease serializes cooperating processes. Recheck the exact bytes
	# after temp verification in case the files were changed out of band.
	if prior_primary != null and not _matches_prior_primary(prior_primary, primary, v101_inspections.get(primary, {})):
		_prior_primary_issue(result.diagnostics, primary)
		return result
	if is_v101:
		var current := _v101_file_hashes()
		if current.is_empty():
			return _io_failure(result, save_directory, "Unable to verify the existing save files.")
		if before != current:
			return _v101_save_changed(result)
	var promoted := _promote_verified_temp(primary, backup, temp, v101_inspections, result)
	if is_v101:
		# A failed promotion may leave the observed profile in backup only.
		# Record that layout while still holding the lease so a retry is safe.
		_observe_v101_files()
	return promoted


## EXT-60 and V101-D101: before a write can rotate a v2 or v8 save away, keep its
## exact bytes. The primary is preferred, else a valid backup of that version.
## False stops the write with the primary and backup untouched.
func _retain_previous_version(primary: String, backup: String, inspections: Dictionary,
		result: SaveResult) -> bool:
	return (_retain_version(V101ProfileSaveCodec.PREVIOUS_SAVE_VERSION, V2_COPY_NAME, V2_COPY_TEMP_NAME,
			primary, backup, inspections, result)
		and _retain_version(V101ProfileSaveCodec.OFFLINE_VERSION, V8_COPY_NAME, V8_COPY_TEMP_NAME,
			primary, backup, inspections, result))


func _retain_version(version: int, copy_name: String, temp_name: String, primary: String, backup: String,
		inspections: Dictionary, result: SaveResult) -> bool:
	var tag := "v%d" % version
	var copy := save_directory + copy_name
	if FileAccess.file_exists(copy):
		return true
	var source := ""
	for path: String in [primary, backup]:
		var inspected: Dictionary = inspections.get(path, {})
		if inspected.get("source_version", 0) == version:
			source = path
			break
	if source.is_empty():
		return true
	var temp := save_directory + temp_name
	if _interrupt("before_%s_copy" % tag):
		_io_failure(result, temp, "Injected interruption before the %s copy." % tag)
		return false
	var bytes := FileAccess.get_file_as_bytes(source)
	var file := FileAccess.open(temp, FileAccess.WRITE) if not bytes.is_empty() else null
	if file == null:
		_io_failure(result, temp, "Unable to keep a copy of the previous save; it was not replaced.")
		return false
	file.store_buffer(bytes)
	file.flush()
	file.close()
	if _interrupt("after_%s_copy_write" % tag):
		_io_failure(result, temp, "Injected interruption after writing the %s copy." % tag)
		return false
	if FileAccess.get_file_as_bytes(temp) != bytes:
		_io_failure(result, temp, "The copy of the previous save did not match; it was not replaced.")
		return false
	if _interrupt("after_%s_copy_verify" % tag):
		_io_failure(result, temp, "Injected interruption after verifying the %s copy." % tag)
		return false
	if (FileAccess.file_exists(copy) or DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
			ProjectSettings.globalize_path(copy)) != OK):
		_io_failure(result, copy, "Unable to keep a copy of the previous save; it was not replaced.")
		return false
	if _interrupt("after_%s_copy" % tag):
		_io_failure(result, copy, "Injected interruption after keeping the %s copy." % tag)
		return false
	return true


func _promote_verified_temp(primary: String, backup: String, temp: String,
		v101_inspections: Dictionary, result: SaveResult) -> SaveResult:
	var abs_primary := ProjectSettings.globalize_path(primary)
	var abs_backup := ProjectSettings.globalize_path(backup)
	var abs_temp := ProjectSettings.globalize_path(temp)
	var primary_inspection: Dictionary = v101_inspections[primary] if v101_inspections.has(primary) else _inspect_existing(primary)
	var backup_inspection: Dictionary = v101_inspections[backup] if v101_inspections.has(backup) else _inspect_existing(backup)
	var primary_exists: bool = primary_inspection.classification != &"missing"
	var backup_exists: bool = backup_inspection.classification != &"missing"
	for candidate_path: String in [primary, backup]:
		var inspection: Dictionary = primary_inspection if candidate_path == primary else backup_inspection
		if StringName(inspection.classification) == &"unclassified":
			result.diagnostics.merge(inspection.diagnostics)
			return _io_failure(result, candidate_path, "Existing save candidate is unreadable or unclassified; preserving its bytes and refusing checkpoint rotation.")
	if primary_exists and StringName(primary_inspection.classification) == &"valid":
		if backup_exists and StringName(backup_inspection.classification) == &"future":
			var unsupported_backup: String = _quarantine_path(&"future")
			var archive_error: int = _quarantine_file(backup, unsupported_backup, &"future", "before_backup_quarantine")
			if archive_error != OK:
				return _io_failure(result, backup, "Future backup could not be archived; primary and backup retained.")
			if _interrupt("after_backup_quarantine"):
				return _io_failure(result, unsupported_backup, "Injected interruption after future backup archival; primary and archived backup retained.")
		elif backup_exists:
			# A valid current primary remains recoverable while a known-valid or corrupt prior backup is rotated.
			if DirAccess.remove_absolute(abs_backup) != OK:
				return _io_failure(result, backup, "Existing backup could not be rotated; current primary retained.")
		if DirAccess.rename_absolute(abs_primary, abs_backup) != OK:
			result.status = SaveResult.STATUS_IO_ERROR
			result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", primary, "Could not rotate primary save to backup.")
			return result
		if _interrupt("after_primary_to_backup"):
			return _io_failure(result, backup, "Injected interruption after backup rotation.")
	elif primary_exists and StringName(primary_inspection.classification) in [&"corrupt", &"future"]:
		# Never rotate an invalid primary over backup. Archive it only after the replacement temp verifies.
		var quarantine_path: String = _quarantine_path(primary_inspection.classification)
		var quarantine_error: int = _quarantine_file(primary, quarantine_path, primary_inspection.classification, "before_primary_quarantine")
		if quarantine_error != OK:
			return _io_failure(result, primary, "Invalid primary could not be quarantined; existing backup retained.")
		if _interrupt("after_primary_quarantine"):
			return _io_failure(result, quarantine_path, "Injected interruption after invalid primary quarantine; existing backup retained.")
	if DirAccess.rename_absolute(abs_temp, abs_primary) != OK:
		if FileAccess.file_exists(backup) and not FileAccess.file_exists(primary):
			DirAccess.rename_absolute(abs_backup, abs_primary)
		result.status = SaveResult.STATUS_IO_ERROR
		result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", temp, "Could not promote temp save; prior save retained where possible.")
		return result
	# Promotion is the v2 commit point. A post-commit notification cannot
	# return a rejection to a live application which would retain the old profile.
	# A real process interruption here recovers the new primary on restart.
	if _interrupt("after_temp_to_primary") and _wire_version == ProfileSaveCodec.SAVE_VERSION:
		return _io_failure(result, primary, "Injected interruption after primary replacement.")
	result.status = SaveResult.STATUS_OK
	return result


## A non-sharing loopback bind gives load/recovery and checkpoint one
## OS-owned lease. It releases on process death and carries no game traffic.
class V101Lease extends RefCounted:
	var native_socket: PacketPeerUDP

	func close() -> void:
		if native_socket != null:
			native_socket.close()


func _try_v101_lease(diag: ValidationResult) -> V101Lease:
	if OS.has_feature("web"):
		# A browser cannot bind loopback UDP; the export page holds an
		# origin-wide Web Lock until this document closes, across all IDB writes.
		var browser := JavaScriptBridge.get_interface("window")
		if browser != null and browser.voidRebirthW2LeaseHeld == true:
			return V101Lease.new()
		diag.add(CODE_V101_SAVE_BUSY, "storage", save_directory,
			"Open the game from the W2 web playtest page with one active tab.")
		return null
	var path := ProjectSettings.globalize_path(save_directory).simplify_path().trim_suffix("/")
	if OS.has_feature("windows"):
		path = path.to_lower()
	var port := _LEASE_PORT_START + path.hash() % _LEASE_PORT_COUNT
	var lease := PacketPeerUDP.new()
	if lease.bind(port, "127.0.0.1") == OK:
		var guard := V101Lease.new()
		guard.native_socket = lease
		return guard
	diag.add(CODE_V101_SAVE_BUSY, "storage", save_directory,
		"Could not reserve this save. If another game instance is using it, finish there and retry.")
	return null


func _v101_file_hashes() -> Array[String]:
	var hashes: Array[String] = []
	for filename: String in [FILE_NAME, BACKUP_NAME]:
		var path := save_directory + filename
		var digest := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
		if digest.is_empty():
			hashes.clear()
			return hashes
		hashes.append(digest)
	return hashes


func _observe_v101_files() -> void:
	_v101_has_observed_files = true
	_v101_observed_hashes = _v101_file_hashes()


func _v101_save_changed(result: SaveResult) -> SaveResult:
	result.status = SaveResult.STATUS_IO_ERROR
	result.diagnostics.add(CODE_V101_SAVE_CHANGED, "storage", save_directory,
		"Save files changed. Reopen the profile before making another checkpoint.")
	return result


func _matches_prior_primary(proof: VerifiedV101Primary, path: String, inspected: Dictionary) -> bool:
	return (_wire_version == V101ProfileSaveCodec.SAVE_VERSION
		and proof._store_id == get_instance_id() and proof._path == path and not proof._digest.is_empty()
		and inspected.get("classification") == &"valid" and inspected.get("data") == proof.data()
		and FileAccess.file_exists(path) and FileAccess.get_sha256(path) == proof._digest)


static func _prior_primary_issue(diag: ValidationResult, path: String) -> void:
	diag.add(CODE_V101_PRIOR_PRIMARY, "storage", path,
		"The same verified current V2 primary is required; backup recovery does not authorize this write.")


func _interrupt(phase: String) -> bool:
	return fault_hook.is_valid() and bool(fault_hook.call(phase))


func _has_v101_archives() -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(save_directory)):
		return false
	for filename: String in DirAccess.get_files_at(save_directory):
		if filename.begins_with("profile.corrupt.") or filename.begins_with("profile.unsupported."):
			return true
	return false


func _next_archive_path(filename: String) -> String:
	var base := save_directory + filename
	if not FileAccess.file_exists(base):
		return base
	var stem := filename.trim_suffix(".json")
	var suffix := 1
	while FileAccess.file_exists(save_directory + "%s.%d.json" % [stem, suffix]):
		suffix += 1
	return save_directory + "%s.%d.json" % [stem, suffix]


func _quarantine_path(classification: StringName) -> String:
	if classification == &"future":
		return _next_archive_path(UNSUPPORTED_NAME)
	# V1 deliberately retains one bounded corrupt archive; v2 never replaces
	# one candidate's evidence with another's.
	return _next_archive_path(CORRUPT_NAME) if _wire_version == V101ProfileSaveCodec.SAVE_VERSION else save_directory + CORRUPT_NAME


func _quarantine_file(source_path: String, destination_path: String, classification: StringName, fault_phase: String) -> int:
	if _interrupt(fault_phase):
		return ERR_CANT_CREATE
	if FileAccess.file_exists(destination_path):
		if _wire_version == V101ProfileSaveCodec.SAVE_VERSION or classification != &"corrupt":
			return ERR_ALREADY_EXISTS
		var remove_error: int = DirAccess.remove_absolute(ProjectSettings.globalize_path(destination_path))
		if remove_error != OK:
			return remove_error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(source_path), ProjectSettings.globalize_path(destination_path))


## Content/denomination/policy incompatibility is not corruption. Inspect both v2
## snapshots before any write, quarantine or fallback, including an unused backup.
func _preflight_v101(primary: String, backup: String, diag: ValidationResult) -> Dictionary:
	var inspections: Dictionary = {}
	if _wire_version != V101ProfileSaveCodec.SAVE_VERSION:
		return inspections
	for path: String in [primary, backup]:
		var inspected := _inspect_existing(path)
		inspections[path] = inspected
		if inspected.classification in [_CONTENT_UNAVAILABLE, _PROGRESSION_UNITS_UNAVAILABLE,
				_FIRST_LOOT_POLICY_UNAVAILABLE, _WALLET_WIRE_UNAVAILABLE, _LOOP_SCHEMA_UNAVAILABLE]:
			diag.merge(inspected.diagnostics)
	return inspections


func _inspect_existing(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"classification": &"missing", "diagnostics": ValidationResult.new()}
	return _inspect_candidate(path)


func _inspect_candidate(path: String) -> Dictionary:
	var label: String = "primary" if path == save_directory + FILE_NAME else "backup"
	if _interrupt("before_candidate_read_" + label):
		var read_failure := ValidationResult.new()
		read_failure.add(ValidationResult.CODE_NULL_VALUE, "storage", path, "Injected read failure; candidate bytes retained.")
		return {"classification": &"unclassified", "diagnostics": read_failure, "data": {}, "notices": []}
	var opened := FileAccess.open(path, FileAccess.READ)
	if opened == null:
		var read_failure := ValidationResult.new()
		read_failure.add(ValidationResult.CODE_NULL_VALUE, "storage", path, "Unable to read candidate: %s" % error_string(FileAccess.get_open_error()))
		return {"classification": &"unclassified", "diagnostics": read_failure, "data": {}, "notices": []}
	var text: String = opened.get_as_text()
	opened.close()
	return _inspect_text(text, path)


func _inspect_text(text: String, source: String) -> Dictionary:
	var parser := JSON.new()
	var parse_error: int = parser.parse(text)
	if parse_error != OK:
		var corrupt_decoded := _decode_wire(text)
		return {"classification": &"corrupt", "diagnostics": corrupt_decoded.diagnostics, "data": {}, "notices": []}
	if not parser.data is Dictionary:
		var root_failure := ValidationResult.new()
		root_failure.add(ValidationResult.CODE_NULL_VALUE, "profile", source, "Root is not a versioned profile object; bytes retained for recovery.")
		return {"classification": &"unclassified", "diagnostics": root_failure, "data": {}, "notices": []}
	var version: Variant = parser.data.get("save_version", null)
	if not SaveWireNumbers.is_integer(version):
		var version_failure := ValidationResult.new()
		version_failure.add(ValidationResult.CODE_NULL_VALUE, "profile", source + ".save_version", "Version is missing or not an integer; bytes retained for recovery.")
		return {"classification": &"unclassified", "diagnostics": version_failure, "data": {}, "notices": []}
	# Compare the parsed integer-valued number directly. Future-version classification must
	# not narrow oversized values through int(), which could destroy the original bytes.
	if version > _wire_version:
		var future_failure := ValidationResult.new()
		future_failure.add(ValidationResult.CODE_OUT_OF_RANGE, "profile", source + ".save_version", "Future save version is unsupported and will be preserved.")
		return {"classification": &"future", "diagnostics": future_failure, "data": {}, "notices": []}
	var upgradable: bool = (_wire_version == V101ProfileSaveCodec.SAVE_VERSION
		and (version == V101ProfileSaveCodec.PREVIOUS_SAVE_VERSION or version == V101ProfileSaveCodec.LOOP_SAVE_VERSION
			or version == V101ProfileSaveCodec.KNOWLEDGE_VERSION or version == V101ProfileSaveCodec.FRONTIER_VERSION
			or version == V101ProfileSaveCodec.ECONOMY_VERSION or version == V101ProfileSaveCodec.OFFLINE_VERSION))
	if version != _wire_version and not upgradable:
		var version_failure := ValidationResult.new()
		version_failure.add(ValidationResult.CODE_OUT_OF_RANGE, "profile", source + ".save_version", "Older or unsupported save version is unclassified and retained.")
		return {"classification": &"unclassified", "diagnostics": version_failure, "data": {}, "notices": []}
	var decoded := _decode_wire(text)
	var diagnostics: ValidationResult = decoded["diagnostics"]
	if not diagnostics.is_valid():
		var classification: StringName = &"corrupt"
		if _wire_version == V101ProfileSaveCodec.SAVE_VERSION:
			if diagnostics.has_code(V101ItemWireCodec.CODE_MISSING_TEMPLATE):
				classification = _CONTENT_UNAVAILABLE
			elif diagnostics.has_code(V101ProfileSaveCodec.CODE_PROGRESSION_UNITS):
				classification = _PROGRESSION_UNITS_UNAVAILABLE
			elif diagnostics.has_code(V101ProfileSaveCodec.CODE_FIRST_LOOT_POLICY):
				classification = _FIRST_LOOT_POLICY_UNAVAILABLE
			elif diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE):
				classification = _WALLET_WIRE_UNAVAILABLE
			elif diagnostics.has_code(V101ProfileSaveCodec.CODE_LOOP_SCHEMA):
				classification = _LOOP_SCHEMA_UNAVAILABLE
		return {"classification": classification, "diagnostics": diagnostics, "data": {}, "notices": decoded.get("notices", [])}
	if candidate_validator.is_valid():
		var candidate_issues: ValidationResult = candidate_validator.call(decoded["data"].duplicate(true))
		if candidate_issues == null or not candidate_issues.is_valid():
			if candidate_issues != null:
				diagnostics.merge(candidate_issues)
			else:
				diagnostics.add(ValidationResult.CODE_NULL_VALUE, "application", source, "Candidate validator returned no result.")
			# Wire-valid v2 data rejected by application composition is not corruption.
			# Existing unclassified handling preserves it on load AND checkpoint.
			var classification: StringName = &"unclassified" if _wire_version == V101ProfileSaveCodec.SAVE_VERSION else &"corrupt"
			return {"classification": classification, "diagnostics": diagnostics, "data": {}, "notices": decoded.get("notices", [])}
	return {"classification": &"valid", "diagnostics": diagnostics, "data": decoded["data"],
		"notices": decoded.get("notices", []), "source_version": int(version)}


func _io_failure(result: SaveResult, path: String, message: String) -> SaveResult:
	result.status = SaveResult.STATUS_IO_ERROR
	result.diagnostics.add(ValidationResult.CODE_NULL_VALUE, "storage", path, message)
	return result
