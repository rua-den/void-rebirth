extends GutTest

const DIR := "user://test_saves/F13/"

func before_each() -> void:
	var path := ProjectSettings.globalize_path(DIR)
	DirAccess.remove_absolute(path + "profile.json")
	DirAccess.remove_absolute(path + "profile.json.tmp")
	DirAccess.remove_absolute(path + "profile.json.bak")
	DirAccess.remove_absolute(path + "profile.corrupt.json")
	DirAccess.remove_absolute(path + "profile.unsupported.json")

func _snapshot(level: int) -> SaveSnapshot:
	var profile := ProfileSaveCodec.new_profile()
	profile["last_character_id"] = "mage_1"
	profile["characters"]["mage_1"] = {
		"class_id": "mage", "level": level, "exp": 0, "next_wave": 1,
		"conquest_complete": false, "area_unlocks": ["area_01"],
		"inventory": [], "equipment": {}, "item_counter": 0,
		"attempt_counter": 0, "run_seed": 31
	}
	return SaveSnapshot.create(profile)

func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read_candidate_level(path: String) -> int:
	var decoded: Dictionary = ProfileSaveCodec.decode(FileAccess.open(path, FileAccess.READ).get_as_text())
	return int(decoded["data"]["characters"]["mage_1"]["level"])

func test_missing_save_returns_default_new_profile_and_first_checkpoint_writes() -> void:
	var store := ProfileSaveStore.create(DIR)
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_eq(loaded.notices.size(), 1)
	assert_true(ProfileSaveCodec.validate(loaded.snapshot.data).is_valid())
	assert_true(store.save_snapshot(loaded.snapshot).succeeded())
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_LOADED)

func test_nonempty_inventory_and_equipment_save_roundtrip_uses_template_slots() -> void:
	var store := ProfileSaveStore.create(DIR)
	store.template_slots = {"oak_blade": "weapon", "hide_vest": "armor"}
	var snapshot := _snapshot(5)
	var record: Dictionary = snapshot.data["characters"]["mage_1"]
	record["inventory"] = [{"item_instance_id": "mage_1#1", "template_id": "oak_blade"}]
	record["equipment"] = {"armor": {"item_instance_id": "mage_1#2", "template_id": "hide_vest"}}
	record["item_counter"] = 2
	assert_true(store.save_snapshot(snapshot).succeeded())
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["inventory"].size(), 1)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["equipment"]["armor"]["template_id"], "hide_vest")

func test_second_checkpoint_rotates_previous_valid_snapshot_to_backup() -> void:
	var store := ProfileSaveStore.create(DIR)
	assert_true(store.save_snapshot(_snapshot(2)).succeeded())
	assert_true(store.save_snapshot(_snapshot(3)).succeeded())
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["level"], 3)
	assert_true(FileAccess.file_exists(DIR + "profile.json.bak"))

func test_corrupt_primary_is_quarantined_and_valid_backup_recovered() -> void:
	var store := ProfileSaveStore.create(DIR)
	assert_true(store.save_snapshot(_snapshot(5)).succeeded())
	assert_true(store.save_snapshot(_snapshot(6)).succeeded())
	var file := FileAccess.open(DIR + "profile.json", FileAccess.WRITE)
	file.store_string("{truncated")
	file.close()
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["level"], 5)
	assert_true(FileAccess.file_exists(DIR + "profile.corrupt.json"))

func test_failed_primary_quarantine_keeps_valid_backup_across_load_and_save() -> void:
	var store := ProfileSaveStore.create(DIR)
	assert_true(store.save_snapshot(_snapshot(5)).succeeded())
	assert_true(store.save_snapshot(_snapshot(6)).succeeded())
	_write_text(DIR + "profile.json", "{truncated-primary")
	store.fault_hook = func(phase: String) -> bool:
		return phase == "before_candidate_quarantine" or phase == "before_primary_quarantine"
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_true(loaded.diagnostics.has_code(ValidationResult.CODE_NULL_VALUE), "quarantine failure is retained with the primary diagnostics")
	assert_true(loaded.notices.any(func(notice: String) -> bool: return notice.contains("could not be quarantined")))
	assert_eq(FileAccess.open(DIR + "profile.json", FileAccess.READ).get_as_text(), "{truncated-primary")
	var failed_save: SaveResult = store.save_snapshot(_snapshot(7))
	assert_eq(failed_save.status, SaveResult.STATUS_IO_ERROR)
	assert_true(FileAccess.file_exists(DIR + "profile.json.bak"), "the verified usable backup is never replaced by the invalid primary")
	assert_eq(_read_candidate_level(DIR + "profile.json.bak"), 5)
	store.fault_hook = func(phase: String) -> bool: return phase == "after_primary_quarantine"
	assert_eq(store.save_snapshot(_snapshot(7)).status, SaveResult.STATUS_IO_ERROR)
	assert_false(FileAccess.file_exists(DIR + "profile.json"))
	assert_eq(_read_candidate_level(DIR + "profile.json.bak"), 5, "backup survives interruption after invalid primary quarantine")
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	store.fault_hook = Callable()
	assert_true(store.save_snapshot(_snapshot(7)).succeeded())
	assert_eq(_read_candidate_level(DIR + "profile.json.bak"), 5)
	assert_eq(store.load_snapshot().snapshot.data["characters"]["mage_1"]["level"], 7)

func test_future_primary_recovered_from_backup_is_archived_as_unsupported_on_next_save() -> void:
	var store := ProfileSaveStore.create(DIR)
	assert_true(store.save_snapshot(_snapshot(5)).succeeded())
	assert_true(store.save_snapshot(_snapshot(6)).succeeded())
	_write_text(DIR + "profile.json", "{\"save_version\":99,\"last_character_id\":\"\",\"characters\":{}}")
	store.fault_hook = func(phase: String) -> bool: return phase == "before_candidate_quarantine"
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_true(FileAccess.file_exists(DIR + "profile.json"), "injected quarantine failure leaves future primary for retry")
	assert_false(FileAccess.file_exists(DIR + "profile.unsupported.json"))
	store.fault_hook = Callable()
	assert_true(store.save_snapshot(_snapshot(7)).succeeded())
	assert_true(FileAccess.file_exists(DIR + "profile.unsupported.json"), "future primary is archived as unsupported, not corrupt")
	assert_false(FileAccess.file_exists(DIR + "profile.corrupt.json"))
	assert_eq(_read_candidate_level(DIR + "profile.json.bak"), 5, "usable backup stays intact")
	assert_eq(store.load_snapshot().snapshot.data["characters"]["mage_1"]["level"], 7)

func test_corrupt_archive_is_bounded_to_one_file() -> void:
	var store := ProfileSaveStore.create(DIR)
	_write_text(DIR + "profile.json", "{first-corruption")
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_FAILED)
	_write_text(DIR + "profile.json", "{second-corruption")
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_FAILED)
	assert_eq(FileAccess.open(DIR + "profile.corrupt.json", FileAccess.READ).get_as_text(), "{second-corruption")
	assert_false(FileAccess.file_exists(DIR + "profile.corrupt.1.json"), "corrupt-save quarantine remains bounded")

func test_interruption_before_rotation_keeps_old_primary_and_after_rotation_recovers_backup() -> void:
	var store := ProfileSaveStore.create(DIR)
	assert_true(store.save_snapshot(_snapshot(5)).succeeded())
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_write"
	assert_false(store.save_snapshot(_snapshot(6)).succeeded())
	assert_eq(store.load_snapshot().snapshot.data["characters"]["mage_1"]["level"], 5)
	store.fault_hook = func(phase: String) -> bool: return phase == "after_primary_to_backup"
	assert_false(store.save_snapshot(_snapshot(7)).succeeded())
	store.fault_hook = Callable()
	var recovered := store.load_snapshot()
	assert_eq(recovered.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(recovered.snapshot.data["characters"]["mage_1"]["level"], 5)

func test_interruption_after_primary_replacement_leaves_new_valid_snapshot() -> void:
	var store := ProfileSaveStore.create(DIR)
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_to_primary"
	assert_false(store.save_snapshot(_snapshot(8)).succeeded())
	store.fault_hook = Callable()
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["level"], 8)

func test_future_version_quarantined_and_never_applied_or_overwritten() -> void:
	var store := ProfileSaveStore.create(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var file := FileAccess.open(DIR + "profile.json", FileAccess.WRITE)
	file.store_string("{\"save_version\":2,\"last_character_id\":\"\",\"characters\":{}}")
	file.close()
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_FAILED)
	assert_null(loaded.snapshot)
	assert_true(FileAccess.file_exists(DIR + "profile.unsupported.json"))
	var first_archived := FileAccess.open(DIR + "profile.unsupported.json", FileAccess.READ).get_as_text()
	file = FileAccess.open(DIR + "profile.json", FileAccess.WRITE)
	file.store_string("{\"save_version\":3,\"last_character_id\":\"\",\"characters\":{}}")
	file.close()
	loaded = store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_FAILED)
	assert_true(FileAccess.file_exists(DIR + "profile.unsupported.1.json"))
	assert_eq(FileAccess.open(DIR + "profile.unsupported.json", FileAccess.READ).get_as_text(), first_archived)

func test_bad_primary_inventory_template_falls_back_and_returns_diagnostics_and_notices() -> void:
	var store := ProfileSaveStore.create(DIR)
	store.template_slots = {"oak_blade": "weapon"}
	assert_true(store.save_snapshot(_snapshot(5)).succeeded())
	assert_true(store.save_snapshot(_snapshot(6)).succeeded())
	var backup_profile := ProfileSaveCodec.new_profile()
	backup_profile["last_character_id"] = "mage_1"
	backup_profile["characters"]["mage_1"] = {
		"class_id": "mage", "level": 5, "exp": 0, "next_wave": 1,
		"conquest_complete": false, "area_unlocks": ["area_01"],
		"inventory": [], "equipment": {"weapon": {"item_instance_id": "mage_1#1", "template_id": "removed_item"}},
		"item_counter": 1, "attempt_counter": 4, "run_seed": 12
	}
	_write_json(DIR + "profile.json.bak", backup_profile)
	var primary_profile := ProfileSaveCodec.new_profile()
	primary_profile["last_character_id"] = "mage_1"
	primary_profile["characters"]["mage_1"] = {
		"class_id": "mage", "level": 6, "exp": 0, "next_wave": 1,
		"conquest_complete": false, "area_unlocks": ["area_01"],
		"inventory": [{"item_instance_id": "mage_1#1", "template_id": "removed_item"}], "equipment": {},
		"item_counter": 1, "attempt_counter": 5, "run_seed": 12
	}
	_write_json(DIR + "profile.json", primary_profile)
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["level"], 5)
	assert_true(loaded.diagnostics.has_code(ValidationResult.CODE_UNKNOWN_KIND), "Primary inventory template failure is retained.")
	assert_eq(loaded.snapshot.data["characters"]["mage_1"]["equipment"], {}, "Invalid equipment is salvaged per addendum.")
	assert_true(loaded.notices.size() >= 3, "Recovery and equipment-salvage notices are propagated.")
