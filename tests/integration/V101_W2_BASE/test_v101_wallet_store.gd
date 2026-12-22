extends GutTest
## Exercise actual store preflight and read-only upgrade with abandoned user data isolated.
## EXT-60: v2 inputs upgrade to v4; canonical profiles are save version 4.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")
const DIR := "user://saves_v101/w2_wallet_store_test/"
const STOCK := "user://saves/w2_wallet_store_test/"
const PRIMARY := ProfileSaveStore.FILE_NAME
const BACKUP := ProfileSaveStore.BACKUP_NAME


func before_each() -> void:
	for directory: String in [DIR, STOCK]:
		DirAccess.make_dir_recursive_absolute(directory)
		for file: String in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory + file)


func after_each() -> void:
	for directory: String in [DIR, STOCK]:
		for file: String in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory + file)
		DirAccess.remove_absolute(directory)


func _store() -> ProfileSaveStore:
	return ProfileSaveStore.create_v101(V101W1BattleContent.item_catalog(), ValidationResult.new(), DIR)


func _profile() -> Dictionary:
	var boot := V101ProfileBootstrap.initialize(_store(), 123, V101W1BattleContent.item_catalog())
	assert_true(boot.has_profile(), boot.diagnostics.summary())
	if not boot.has_profile():
		return {}
	var profile := boot.snapshot.duplicate_data()
	profile["next_character_counter"] = 3
	profile["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 432)
	return profile


func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file, path)
	if file != null:
		file.store_string(raw)
		file.close()


func _hashes(directory: String) -> Dictionary:
	var output := {}
	for file: String in DirAccess.get_files_at(directory):
		output[file] = FileAccess.get_sha256(directory + file)
	return output


func test_old_v2_two_hero_files_open_detached_without_rewrite_or_stock_changes() -> void:
	var canonical := _profile()
	var legacy := V2Shape.from_v4(canonical)
	legacy["settings"].erase("wallet_schema")
	for row: Dictionary in legacy["characters"].values():
		row.erase("wallet")
	var raw := JSON.stringify(legacy)
	_write(DIR + PRIMARY, raw)
	_write(DIR + BACKUP, raw + "\n")
	var stock_raw := ProfileSaveCodec.encode(SaveSnapshot.create(ProfileSaveCodec.new_profile()))
	_write(STOCK + PRIMARY, stock_raw)
	_write(STOCK + BACKUP, stock_raw + "\n")
	var before := _hashes(DIR)
	var before_stock := _hashes(STOCK)
	var cold := _store().load_snapshot()
	assert_eq(cold.status, SaveLoadResult.STATUS_LOADED)
	if cold.has_profile():
		assert_eq(cold.snapshot.duplicate_data(), canonical)
	assert_eq(_hashes(DIR), before)
	assert_true(ProfileSaveStore.create(STOCK).load_snapshot().has_profile())
	assert_eq(_hashes(STOCK), before_stock)


func test_distinct_marked_balances_survive_selected_character_change_and_reopen() -> void:
	var profile := _profile()
	profile["characters"]["char_1"]["wallet"] = {"gold": "17", "cogs": "8"}
	profile["characters"]["char_2"]["wallet"] = {"gold": "41", "cogs": "9007199254740991"}
	assert_true(_store().save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var diag := ValidationResult.new()
	var store := _store()
	var runtime := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), diag)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(12345).has_profile())
	assert_true(runtime.select_character(&"char_2", runtime.revision(), true, diag), diag.summary())
	var before_reopen := _hashes(DIR)
	var reopened := _store().load_snapshot()
	assert_true(reopened.has_profile(), reopened.diagnostics.summary())
	if reopened.has_profile():
		profile["last_character_id"] = "char_2"
		assert_eq(reopened.snapshot.duplicate_data(), profile,
			"Selecting another hero cannot pool balances or modify other profile data.")
	assert_eq(_hashes(DIR), before_reopen)


func test_any_wallet_incompatibility_blocks_read_and_rotation_for_either_file() -> void:
	var valid := _profile()
	var bad_marker := valid.duplicate(true)
	bad_marker["settings"]["wallet_schema"] = "future_wallet"
	var bad_amount := valid.duplicate(true)
	bad_amount["characters"]["char_2"]["wallet"]["cogs"] = "9007199254740992"
	var bad_shape := valid.duplicate(true)
	bad_shape["characters"]["char_1"]["wallet"].erase("gold")
	var mixed := valid.duplicate(true)
	mixed["characters"]["char_1"].erase("wallet")
	var unmarked := valid.duplicate(true)
	unmarked["settings"].erase("wallet_schema")
	var fraction := valid.duplicate(true)
	fraction["characters"]["char_1"]["wallet"]["cogs"] = 1.5
	for bad: Dictionary in [bad_marker, bad_amount, bad_shape, mixed, unmarked, fraction]:
		for where: String in ["primary", "backup", "backup_with_corrupt_primary", "both"]:
			var encoded := JSON.stringify(bad)
			var good := JSON.stringify(valid)
			var primary := encoded if where in ["primary", "both"] else good
			if where == "backup_with_corrupt_primary":
				primary = "{bad legacy primary"
			_write(DIR + PRIMARY, primary)
			_write(DIR + BACKUP, good if where == "primary" else encoded)
			var before := _hashes(DIR)
			var selected := _store().load_snapshot()
			assert_false(selected.has_profile(), where)
			assert_true(selected.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), selected.diagnostics.summary())
			assert_eq(_hashes(DIR), before, "No quarantine, fallback rewrite or blank initialization.")
			var retry := _store().save_snapshot(SaveSnapshot.create(valid))
			assert_false(retry.succeeded(), where)
			assert_true(retry.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), retry.diagnostics.summary())
			assert_eq(_hashes(DIR), before, "No temporary save or rotation even when the invalid wallet is only in the backup.")


func test_raw_duplicate_wallet_keys_block_both_recovery_copies_before_rotation() -> void:
	var profile := _profile()
	profile["characters"]["char_1"]["wallet"]["gold"] = "6"
	var good := JSON.stringify(profile)
	var marker := '"wallet_schema":"' + V101ProfileSaveCodec.WALLET_SCHEMA + '"'
	var variants: Array[String] = [
		good.replace('"gold":"6"', '"gold":"bad","gold":"6"'),
		good.replace('"gold":"6"', '"gold":"bad","g\\u006fld":"6"'),
		good.replace(marker, '"wallet_schema":"future",' + marker.replace("wallet_schema", "wallet\\u005fschema")),
	]
	for raw: String in variants:
		assert_ne(raw, good)
		for where: String in ["primary", "backup", "both"]:
			_write(DIR + PRIMARY, good if where == "backup" else raw)
			_write(DIR + BACKUP, good if where == "primary" else raw)
			var before := _hashes(DIR)
			var opened := _store().load_snapshot()
			assert_false(opened.has_profile(), where)
			assert_true(opened.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), opened.diagnostics.summary())
			assert_eq(_hashes(DIR), before)
			var written := _store().save_snapshot(SaveSnapshot.create(profile))
			assert_false(written.succeeded(), where)
			assert_true(written.diagnostics.has_code(V101ProfileSaveCodec.CODE_WALLET_WIRE), written.diagnostics.summary())
			assert_eq(_hashes(DIR), before, "No overwrite, temporary save, rotation or quarantine.")
