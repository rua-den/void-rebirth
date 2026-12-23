extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"
## One byte-identical copy of the v2 save survives every later write; if it cannot
## be kept, the v4 write does not happen.

const COPY := ProfileSaveStore.V2_COPY_NAME
const COPY_TEMP := ProfileSaveStore.V2_COPY_TEMP_NAME
const PHASES: Array[String] = ["before_v2_copy", "after_v2_copy_write", "after_v2_copy_verify", "after_v2_copy"]


func before_each() -> void:
	for name: String in [COPY, COPY_TEMP]:
		if DirAccess.dir_exists_absolute(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)
	super()


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(DIRECTORY + file)


func _save(store: ProfileSaveStore, profile: Dictionary, async: bool) -> bool:
	if not async:
		return store.save_snapshot(SaveSnapshot.create(profile)).succeeded()
	var handle := store.begin_async_checkpoint(SaveSnapshot.create(profile))
	handle.wait()
	return handle.is_committed()


func _next(profile: Dictionary, streak: int) -> Dictionary:
	var next := profile.duplicate(true)
	next["characters"]["char_1"]["loop"]["director"]["death_streak"] = streak
	return next


func test_first_write_keeps_the_exact_v2_bytes_and_later_writes_never_touch_them() -> void:
	for async: bool in [false, true]:
		before_each()
		# Not the codec's own formatting, so only a true byte copy can match.
		var original := (_fixture("v2_pack_stash") + "\r\n").to_utf8_buffer()
		_write("profile.json", original.get_string_from_utf8())
		var store := _store()
		var profile := store.load_snapshot().snapshot.duplicate_data()
		assert_false(FileAccess.file_exists(DIRECTORY + COPY), "Load writes nothing.")
		for streak: int in [1, 2, 3]:
			assert_true(_save(store, _next(profile, streak), async))
			assert_eq(_bytes(COPY), original, str(streak))
		assert_false(FileAccess.file_exists(DIRECTORY + COPY_TEMP))
		assert_ne(_bytes("profile.json.bak"), original, "Both live copies are v4 by now.")
		var reopened := _store().load_snapshot()
		assert_eq(reopened.status, SaveLoadResult.STATUS_LOADED)
		assert_eq(reopened.snapshot.duplicate_data(), _next(profile, 3))


func test_every_failed_copy_step_stops_the_v4_write_and_a_retry_succeeds() -> void:
	var original := _fixture("v2_mid_run")
	for async: bool in [false, true]:
		for phase: String in PHASES:
			before_each()
			_write("profile.json", original)
			_write("profile.json.bak", original + "\n")
			var store := _store()
			var profile := store.load_snapshot().snapshot.duplicate_data()
			store.fault_hook = func(at: String) -> bool: return at == phase
			assert_false(_save(store, profile, async), phase)
			assert_eq(_read("profile.json"), original, phase)
			assert_eq(_read("profile.json.bak"), original + "\n", phase)
			assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.TEMP_NAME), phase)
			if FileAccess.file_exists(DIRECTORY + COPY):
				assert_eq(_read(COPY), original, phase + ": a kept copy is complete")
			store.fault_hook = Callable()
			assert_true(_save(store, profile, async), phase + ": retry")
			assert_eq(_read(COPY), original, phase)


func test_an_unwritable_copy_keeps_v2_intact_and_reports_the_save_failure() -> void:
	var original := _fixture("v2_mid_run")
	for blocked: String in [COPY_TEMP, COPY]:
		before_each()
		_write("profile.json", original)
		DirAccess.make_dir_absolute(DIRECTORY + blocked)
		var store := _store()
		var saved := store.save_snapshot(store.load_snapshot().snapshot)
		assert_false(saved.succeeded(), blocked)
		assert_eq(saved.status, SaveResult.STATUS_IO_ERROR, blocked)
		assert_false(saved.diagnostics.is_valid(), blocked)
		assert_eq(_read("profile.json"), original, blocked)
		assert_false(FileAccess.file_exists(DIRECTORY + "profile.json.bak"), blocked)
		DirAccess.remove_absolute(DIRECTORY + blocked)


func test_an_existing_different_copy_is_kept() -> void:
	_write(COPY, "earlier copy")
	_write("profile.json", _fixture("v2_mid_run"))
	var store := _store()
	assert_true(store.save_snapshot(store.load_snapshot().snapshot).succeeded())
	assert_eq(_read(COPY), "earlier copy")


func test_stale_partial_temp_is_replaced_and_backup_source_is_copied() -> void:
	for primary: String in ["", "{broken"]:
		before_each()
		if not primary.is_empty():
			_write("profile.json", primary)
		_write("profile.json.bak", _fixture("v2_mid_run"))
		_write(COPY_TEMP, "partial")
		var store := _store()
		var loaded := store.load_snapshot()
		assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
		assert_true(store.save_snapshot(loaded.snapshot).succeeded())
		assert_eq(_read(COPY), _fixture("v2_mid_run"))
		assert_false(FileAccess.file_exists(DIRECTORY + COPY_TEMP))


func test_no_copy_without_a_v2_save() -> void:
	var store := _store()
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_true(store.save_snapshot(SaveSnapshot.create(_populated())).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(_next(_populated(), 1))).succeeded())
	assert_false(FileAccess.file_exists(DIRECTORY + COPY))


func test_the_copy_is_never_loaded_and_does_not_affect_first_boot_or_recovery() -> void:
	_write(COPY, _fixture("v2_pack_stash"))
	var fresh := _store().load_snapshot()
	assert_eq(fresh.status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_eq(fresh.snapshot.duplicate_data(), V101ProfileSaveCodec.new_profile())
	_write("profile.json", "{broken")
	_write("profile.json.bak", "{broken too")
	assert_false(_store().load_snapshot().has_profile())
	assert_eq(_read(COPY), _fixture("v2_pack_stash"))
