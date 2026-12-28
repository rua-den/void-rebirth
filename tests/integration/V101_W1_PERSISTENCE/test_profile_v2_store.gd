extends GutTest
## C11 full-envelope and actual filesystem protocol regressions.
## EXT-60: new profiles are save version 4; legacy normalization inputs are written as v2.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")

func _catalog(template_id: StringName = &"fixture_sword") -> Dictionary:
	var t := V101ItemTemplate.new()
	t.template_id = template_id
	t.slot_id = &"weapon"
	t.weapon_family_id = &"sword"
	t.class_eligibility = [&"base", &"warrior"]
	t.allowed_quality_ids = [&"bronze"]
	t.affix_pool_id = &"fixture_pool"
	t.main_roll_rules = [ItemRollRule.create(&"bronze", &"", &"physical_atk", &"flat", 10, 30)]
	t.affix_rules = [ItemRollRule.create(&"bronze", &"fixture_hp", &"max_hp", &"flat", 1, 5)]
	return {t.template_id: t}


func _profile() -> Dictionary:
	var graph: Dictionary = {"save_version": 2, "next_item_counter": 2, "shared_stash": ["item_1"],
		"characters": {
			"char_1": {"class_id": "base", "rank_id": "base", "level": 1, "inventory": [], "equipment": {}},
			"char_2": {"class_id": "base", "rank_id": "base", "level": 2, "inventory": [], "equipment": {}},
		},
		"item_instances": {"item_1": {"instance_id": "item_1", "template_id": "fixture_sword",
			"quality_id": "bronze", "roll_schema_version": 1,
			"main_stats": [{"stat_id": "physical_atk", "kind": "flat", "value": 23}],
			"affixes": [{"affix_id": "fixture_hp", "stat_id": "max_hp", "kind": "flat", "value": 4}]}}}

	var p := V101ProfileSaveCodec.new_profile()
	p["next_character_counter"] = 3
	p["last_character_id"] = "char_1"
	for id: String in ["char_1", "char_2"]:
		p["characters"][id] = V101ProfileSaveCodec.new_character(id, 123)
	p["next_item_counter"] = graph["next_item_counter"]
	p["shared_stash"] = graph["shared_stash"]
	p["item_instances"] = graph["item_instances"]
	p.item_instances.item_1.merge({"enhancement": 0, "spent_cogs": 0, "locked": false})
	return p


const DIRECTORY := "user://saves_v101/test_profile_v2/"
const LEGACY_TEST := "user://saves/pr2_v2_isolation_fixture.json"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func after_each() -> void:
	before_each()
	DirAccess.remove_absolute(DIRECTORY)
	DirAccess.remove_absolute(LEGACY_TEST)


func _store(template_id: StringName = &"fixture_sword") -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(_catalog(template_id), diag, DIRECTORY)
	assert_true(diag.is_valid(), diag.summary())
	return store


func _reject(p: Dictionary) -> void:
	var prior := p.duplicate(true)
	var diag := V101ProfileSaveCodec.validate(p, _catalog())
	assert_false(diag.is_valid())
	assert_eq(p, prior, "No repair.")


func test_closed_envelope_and_nested_values() -> void:
	var p := _profile()
	assert_true(V101ProfileSaveCodec.validate(p, _catalog()).is_valid())
	var invalid := p.duplicate(true)
	invalid["extra"] = 0
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"].erase("exp_reserve")
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["next_character_counter"] = 2
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["earned_attribute_points"] = 1
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["learned_skills"] = {"unknown": 1}
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["mastery_by_family"] = {"saber": 1}
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["world_progress"]["areas"]["area_01"]["next_wave"] = 0  # EXT-60
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["reward_claim_ids"] = ["char_2|1|spawn_1"]
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["characters"]["char_1"]["inventory"] = ["item_1"]
	_reject(invalid)
	invalid = p.duplicate(true)
	invalid["save_version"] = 1
	_reject(invalid)


func test_exact_rolls_and_ownership_after_store_reopen() -> void:
	var p := _profile()
	var store := _store()
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	var decoded := V101ProfileSaveCodec.decode(JSON.stringify(p), _catalog())
	var owner: V101ProfileItems = decoded["items"]
	var diag := ValidationResult.new()
	var staged := owner.stage_transfer(&"char_2", &"item_1", false, true, diag)
	p.merge(V101ItemWireCodec.encode_item_fields(staged, diag), true)
	p["characters"]["char_2"].merge(V101ItemWireCodec.encode_location(staged, &"char_2"), true)
	assert_true(diag.is_valid(), diag.summary())
	assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	var reopened := _store().load_snapshot()
	assert_eq(reopened.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reopened.snapshot.duplicate_data(), p)
	var restored: V101ProfileItems = V101ProfileSaveCodec.decode(JSON.stringify(reopened.snapshot.duplicate_data()), _catalog())["items"]
	assert_eq(restored.inventory(&"char_2"), [&"item_1"] as Array[StringName])
	assert_eq(restored.item(&"item_1").main_stats()[0].value, 23)
	assert_eq(restored.item(&"item_1").affixes()[0].value, 4)


func test_precommit_faults_recover_exact_prior_profile_and_postcommit_is_success() -> void:
	var old := _profile()
	var next := old.duplicate(true)
	next["last_character_id"] = "char_2"
	for phase: String in ["after_temp_write", "after_temp_verify", "after_primary_to_backup"]:
		before_each()
		var store := _store()
		assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
		store.fault_hook = func(p: String) -> bool: return p == phase
		assert_false(store.save_snapshot(SaveSnapshot.create(next)).succeeded(), phase)
		assert_eq(_store().load_snapshot().snapshot.duplicate_data(), old, phase)
	var store := _store()
	assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	store.fault_hook = func(p: String) -> bool: return p == "after_temp_to_primary"
	assert_true(store.save_snapshot(SaveSnapshot.create(next)).succeeded())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), next)


func test_stale_session_cannot_rotate_either_newer_save_copy() -> void:
	var first := _store()
	var second := _store()
	var old := _profile()
	assert_true(first.save_snapshot(SaveSnapshot.create(old)).succeeded())
	var stale := second.load_snapshot()
	assert_true(stale.has_profile())
	var newer := old.duplicate(true)
	newer["characters"]["char_1"]["attempt_counter"] = 1
	assert_true(first.save_snapshot(SaveSnapshot.create(newer)).succeeded())
	assert_true(first.save_snapshot(SaveSnapshot.create(newer)).succeeded(), "Start publishes twice.")
	var hashes := _save_file_hashes()
	for _retry: int in range(2):
		var save := second.save_snapshot(stale.snapshot)
		assert_false(save.succeeded())
		assert_true(save.diagnostics.has_code(ProfileSaveStore.CODE_V101_SAVE_CHANGED), save.diagnostics.summary())
		assert_eq(_save_file_hashes(), hashes, "Refuse before touching the temp, primary or backup.")
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), newer)


func test_active_v2_checkpoint_excludes_a_second_reader_and_writer() -> void:
	var first := _store()
	var second := _store()
	var old := _profile()
	assert_true(first.save_snapshot(SaveSnapshot.create(old)).succeeded())
	var stale := second.load_snapshot()
	assert_true(stale.has_profile())
	var newer := old.duplicate(true)
	newer["last_character_id"] = "char_2"
	var checked: Array[bool] = []
	first.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		var during := _save_file_hashes()
		var blocked_load := second.load_snapshot()
		assert_false(blocked_load.has_profile())
		assert_true(blocked_load.diagnostics.has_code(ProfileSaveStore.CODE_V101_SAVE_BUSY))
		var blocked_save := second.save_snapshot(stale.snapshot)
		assert_false(blocked_save.succeeded())
		assert_true(blocked_save.diagnostics.has_code(ProfileSaveStore.CODE_V101_SAVE_BUSY))
		assert_eq(_save_file_hashes(), during, "Do not share another writer's verified temp.")
		checked.append(true)
		return false
	assert_true(first.save_snapshot(SaveSnapshot.create(newer)).succeeded())
	assert_eq(checked, [true])
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), newer)


func test_same_writer_can_retry_after_its_own_backup_rotation() -> void:
	var writer := _store()
	var old := _profile()
	assert_true(writer.save_snapshot(SaveSnapshot.create(old)).succeeded())
	var newer := old.duplicate(true)
	newer["last_character_id"] = "char_2"
	writer.fault_hook = func(phase: String) -> bool: return phase == "after_primary_to_backup"
	assert_false(writer.save_snapshot(SaveSnapshot.create(newer)).succeeded())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), old)
	writer.fault_hook = Callable()
	var retried := writer.save_snapshot(SaveSnapshot.create(newer))
	assert_true(retried.succeeded(), retried.diagnostics.summary())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), newer)


func test_backup_recovery_and_legacy_namespace_unchanged() -> void:
	var p := _profile()
	var store := _store()
	assert_true(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	var next := p.duplicate(true)
	next["last_character_id"] = "char_2"
	assert_true(store.save_snapshot(SaveSnapshot.create(next)).succeeded())
	var file := FileAccess.open(DIRECTORY + ProfileSaveStore.FILE_NAME, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	var result := _store().load_snapshot()
	assert_eq(result.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(result.snapshot.duplicate_data(), p)
	DirAccess.make_dir_recursive_absolute("user://saves/")
	var legacy := FileAccess.open(LEGACY_TEST, FileAccess.WRITE)
	legacy.store_string("legacy-sentinel")
	legacy.close()
	var diag := ValidationResult.new()
	assert_null(ProfileSaveStore.create_v101(_catalog(), diag, "user://saves/"))
	store.save_directory = "user://saves/"
	assert_false(store.save_snapshot(SaveSnapshot.create(p)).succeeded())
	assert_eq(FileAccess.get_file_as_string(LEGACY_TEST), "legacy-sentinel")

## PR2-F04: the legacy facade must refuse v2 before any disk access or validator binding.
func test_f04_incompatible_facade_preserves_both_valid_v2_snapshots() -> void:
	var store := _store()
	var old := _profile()
	var next := old.duplicate(true)
	next["last_character_id"] = "char_2"
	next["shared_stash"] = []
	next["characters"]["char_2"]["inventory"] = ["item_1"]
	assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(next)).succeeded())
	var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
	var backup := DIRECTORY + ProfileSaveStore.BACKUP_NAME
	var hashes := [FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)]
	var reads: Array[String] = []
	store.fault_hook = func(phase: String) -> bool:
		reads.append(phase)
		return false
	var game := MvpGame.new(store)
	assert_false(store.candidate_validator.is_valid())
	assert_eq(game.initialize().status, SaveLoadResult.STATUS_FAILED)
	assert_false(game.start_run().accepted)
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_true(reads.is_empty(), "No candidate read, write or rotation.")
	assert_eq([FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)], hashes)
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), next)
	game.session.dispose()


func test_f04_wire_valid_application_rejection_is_non_destructive() -> void:
	var store := _store()
	var old := _profile()
	var next := old.duplicate(true)
	next["last_character_id"] = "char_2"
	assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(next)).succeeded())
	var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
	var backup := DIRECTORY + ProfileSaveStore.BACKUP_NAME
	var hashes := [FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)]
	store.candidate_validator = func(_p: Dictionary) -> ValidationResult:
		var diag := ValidationResult.new()
		diag.add(ValidationResult.CODE_UNKNOWN_CLASS, "application", "class_id", "Incompatible validator.")
		return diag
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_FAILED)
	assert_false(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	assert_eq([FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)], hashes)
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), next)


func test_f04_distinct_corrupt_v2_candidates_are_archived_and_not_reset() -> void:
	for filename: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var file := FileAccess.open(DIRECTORY + filename, FileAccess.WRITE)
		file.store_string("{broken-" + filename)
		file.close()
	assert_eq(_store().load_snapshot().status, SaveLoadResult.STATUS_FAILED)
	assert_eq(FileAccess.get_file_as_string(DIRECTORY + "profile.corrupt.json"), "{broken-" + ProfileSaveStore.FILE_NAME)
	assert_eq(FileAccess.get_file_as_string(DIRECTORY + "profile.corrupt.1.json"), "{broken-" + ProfileSaveStore.BACKUP_NAME)
	assert_eq(V101ProfileBootstrap.initialize(_store(), 123).status, SaveLoadResult.STATUS_FAILED)
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))


func test_f04_v2_initialization_creates_base_and_restores_saved_selection() -> void:
	var loaded := V101ProfileBootstrap.initialize(_store(), 456)
	assert_eq(loaded.status, SaveLoadResult.STATUS_NEW_PROFILE)
	var fresh := loaded.snapshot.duplicate_data()
	assert_eq(fresh["last_character_id"], "char_1")
	assert_eq(fresh["next_character_counter"], 2)
	assert_eq(fresh["characters"]["char_1"], V101ProfileSaveCodec.new_character("char_1", 456))
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), fresh)
	var p := _profile()
	p["last_character_id"] = "char_2"
	p["shared_stash"] = []
	p["characters"]["char_2"]["inventory"] = ["item_1"]
	assert_true(_store().save_snapshot(SaveSnapshot.create(p)).succeeded())
	var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
	var backup := DIRECTORY + ProfileSaveStore.BACKUP_NAME
	var hashes := [FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)]
	var restored := V101ProfileBootstrap.initialize(_store(), 999)
	assert_eq(restored.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(restored.snapshot.duplicate_data(), p)
	assert_eq([FileAccess.get_sha256(primary), FileAccess.get_sha256(backup)], hashes)


func test_f04_initial_checkpoint_failure_and_wrong_store_fail_closed() -> void:
	var store := _store()
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	var failed := V101ProfileBootstrap.initialize(store, 123)
	assert_eq(failed.status, SaveLoadResult.STATUS_FAILED)
	assert_false(failed.has_profile())
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))
	assert_eq(V101ProfileBootstrap.initialize(ProfileSaveStore.create(DIRECTORY), 123).status, SaveLoadResult.STATUS_FAILED)
	assert_eq(ProfileSaveStore.create(DIRECTORY).load_snapshot().status, SaveLoadResult.STATUS_FAILED)
	assert_eq(V101ProfileBootstrap.initialize(_store(), 123).status, SaveLoadResult.STATUS_NEW_PROFILE)


func _item_free_profile(selected: String) -> Dictionary:
	var p := _profile()
	p["last_character_id"] = selected
	p["shared_stash"] = []
	p["item_instances"] = {}
	return p


func _save_file_hashes() -> Dictionary:
	var hashes: Dictionary = {}
	for filename: String in DirAccess.get_files_at(DIRECTORY):
		hashes[filename] = FileAccess.get_sha256(DIRECTORY + filename)
	return hashes


func _assert_incompatible_load_preserves_files(hashes: Dictionary) -> void:
	var failed := V101ProfileBootstrap.initialize(_store(&"alternate_sword"), 999)
	assert_eq(failed.status, SaveLoadResult.STATUS_FAILED)
	assert_false(failed.has_profile())
	assert_true(failed.diagnostics.has_code(&"v101_item_template_missing"), failed.diagnostics.summary())
	assert_eq(_save_file_hashes(), hashes, "Preserve both original paths and bytes; create no archives.")


func test_missing_template_in_both_snapshots_preserves_exact_latest_profile() -> void:
	var store := _store()
	var old := _profile()
	var latest := old.duplicate(true)
	latest["last_character_id"] = "char_2"
	assert_true(store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(latest)).succeeded())
	var hashes := _save_file_hashes()
	_assert_incompatible_load_preserves_files(hashes)
	var restored := V101ProfileBootstrap.initialize(_store(), 999)
	assert_eq(restored.status, SaveLoadResult.STATUS_LOADED)
	if restored.has_profile():
		assert_eq(restored.snapshot.duplicate_data(), latest, "Exact selected character and rolled item.")
	assert_eq(_save_file_hashes(), hashes)


func test_missing_template_in_primary_does_not_fall_back_to_compatible_backup() -> void:
	var store := _store()
	var latest := _profile()
	latest["last_character_id"] = "char_2"
	assert_true(store.save_snapshot(SaveSnapshot.create(_item_free_profile("char_1"))).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(latest)).succeeded())
	var hashes := _save_file_hashes()
	_assert_incompatible_load_preserves_files(hashes)
	var restored := V101ProfileBootstrap.initialize(_store(), 999)
	assert_eq(restored.status, SaveLoadResult.STATUS_LOADED)
	if restored.has_profile():
		assert_eq(restored.snapshot.duplicate_data(), latest)
	assert_eq(_save_file_hashes(), hashes)


func test_missing_template_in_backup_blocks_compatible_load_and_checkpoint() -> void:
	var store := _store()
	var current := _item_free_profile("char_2")
	var proposed := _item_free_profile("char_1")
	assert_true(store.save_snapshot(SaveSnapshot.create(_profile())).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(current)).succeeded())
	var alternate := _catalog(&"alternate_sword")
	assert_true(V101ProfileSaveCodec.validate(current, alternate).is_valid())
	assert_true(V101ProfileSaveCodec.validate(proposed, alternate).is_valid())
	var hashes := _save_file_hashes()
	_assert_incompatible_load_preserves_files(hashes)
	var failed := _store(&"alternate_sword").save_snapshot(SaveSnapshot.create(proposed))
	assert_false(failed.succeeded())
	assert_true(failed.diagnostics.has_code(&"v101_item_template_missing"), failed.diagnostics.summary())
	assert_eq(_save_file_hashes(), hashes, "Do not rotate the valid primary over the incompatible backup.")
	var restored := V101ProfileBootstrap.initialize(_store(), 999)
	assert_eq(restored.status, SaveLoadResult.STATUS_LOADED)
	if restored.has_profile():
		assert_eq(restored.snapshot.duplicate_data(), current)


func test_malformed_primary_is_not_moved_when_backup_template_is_missing() -> void:
	var store := _store()
	var backup := _profile()
	assert_true(store.save_snapshot(SaveSnapshot.create(backup)).succeeded())
	assert_true(store.save_snapshot(SaveSnapshot.create(_item_free_profile("char_2"))).succeeded())
	var malformed := "{broken primary"
	var primary := FileAccess.open(DIRECTORY + ProfileSaveStore.FILE_NAME, FileAccess.WRITE)
	primary.store_string(malformed)
	primary.close()
	var hashes := _save_file_hashes()
	_assert_incompatible_load_preserves_files(hashes)
	var restored := V101ProfileBootstrap.initialize(_store(), 999)
	assert_eq(restored.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	if restored.has_profile():
		assert_eq(restored.snapshot.duplicate_data(), backup)
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))
	assert_eq(FileAccess.get_file_as_string(DIRECTORY + ProfileSaveStore.CORRUPT_NAME), malformed)
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME), hashes[ProfileSaveStore.BACKUP_NAME])


func _w1_runtime_store(catalog: Dictionary) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	return store


func _w1_profile_runtime(store: ProfileSaveStore, catalog: Dictionary) -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var profile := V101ProfileRuntime.create(store, catalog, diag)
	assert_not_null(profile, diag.summary())
	return profile


func test_w1_runtime_first_checkpoint_is_atomic_and_grants_two_starters_once() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var store := _w1_runtime_store(catalog)
	var runtime := _w1_profile_runtime(store, catalog)
	DirAccess.make_dir_recursive_absolute("user://saves/")
	var legacy := FileAccess.open(LEGACY_TEST, FileAccess.WRITE)
	legacy.store_string("isolated legacy sentinel")
	legacy.close()
	var legacy_hash := FileAccess.get_sha256(LEGACY_TEST)
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	var failed := runtime.initialize(123)
	assert_eq(failed.status, SaveLoadResult.STATUS_FAILED)
	assert_false(runtime.is_ready())
	assert_eq(runtime.snapshot(), {})
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.BACKUP_NAME))

	store.fault_hook = Callable()
	assert_eq(runtime.initialize(123).status, SaveLoadResult.STATUS_NEW_PROFILE)
	assert_eq(runtime.selected_id(), &"char_1")
	assert_eq(runtime.inventory_ids(), [&"item_1", &"item_2"])
	assert_eq(runtime.item(&"item_1").template_id(), V101W1BattleContent.starter_id(&"sword"))
	assert_eq(runtime.item(&"item_2").template_id(), V101W1BattleContent.starter_id(&"wand"))
	var committed := runtime.snapshot()
	assert_eq(committed["next_item_counter"], 3)
	var reopened := _w1_profile_runtime(_w1_runtime_store(catalog), catalog)
	assert_eq(reopened.initialize(999).status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reopened.snapshot(), committed)
	assert_eq(reopened.inventory_ids(), [&"item_1", &"item_2"])
	assert_eq(FileAccess.get_sha256(LEGACY_TEST), legacy_hash)


func test_w1_runtime_menu_equips_durably_and_rejects_invalid_or_stale_commands() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var store := _w1_runtime_store(catalog)
	var runtime := _w1_profile_runtime(store, catalog)
	assert_eq(runtime.initialize(123).status, SaveLoadResult.STATUS_NEW_PROFILE)
	var diag := ValidationResult.new()
	var revision_before_equip := runtime.revision()
	assert_true(runtime.menu_loadout(&"equip", &"item_1", revision_before_equip, true, diag), diag.summary())
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(runtime.menu_stats(diag).physical_atk, 125)
	assert_eq(runtime.menu_stats(diag).magic_atk, 80)
	var revision := runtime.revision()
	var committed := runtime.snapshot()
	var hashes := _save_file_hashes()

	diag = ValidationResult.new()
	assert_false(runtime.menu_loadout(&"equip", &"item_2", revision_before_equip, true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	diag = ValidationResult.new()
	assert_false(runtime.menu_loadout(&"equip", &"item_2", revision, false, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_BOUNDARY))
	diag = ValidationResult.new()
	assert_false(runtime.select_character(&"char_99", revision, true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	assert_eq(runtime.snapshot(), committed)
	assert_eq(runtime.revision(), revision)
	assert_eq(_save_file_hashes(), hashes)

	diag = ValidationResult.new()
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(runtime.menu_loadout(&"equip", &"item_2", revision, true, diag))
	assert_eq(runtime.snapshot(), committed)
	assert_eq(runtime.revision(), revision)
	assert_eq(runtime.weapon_family(), &"sword")
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		assert_eq(FileAccess.get_sha256(DIRECTORY + name), hashes[name])
	store.fault_hook = Callable()

	diag = ValidationResult.new()
	assert_true(runtime.menu_loadout(&"equip", &"item_2", revision, true, diag), diag.summary())
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(runtime.menu_stats(diag).physical_atk, 100)
	assert_eq(runtime.menu_stats(diag).magic_atk, 105)
	assert_eq(runtime.revision(), revision + 1)
	var reopened := _w1_profile_runtime(_w1_runtime_store(catalog), catalog)
	assert_eq(reopened.initialize(999).status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reopened.snapshot(), runtime.snapshot())
	assert_eq(reopened.weapon_family(), &"wand")
	assert_eq(reopened.item(&"item_1").main_stats()[0].value, 20)


func test_w1_runtime_menu_transfers_same_item_and_restores_all_eight_slots() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		if slot == &"weapon":
			continue
		var template := V101ItemTemplate.new()
		template.template_id = StringName("test_" + String(slot))
		template.slot_id = slot
		template.class_eligibility = [&"base"]
		template.affix_pool_id = &"eight_slot_test"
		var quality: StringName = &"silver" if slot == &"helmet" else &"bronze"
		template.allowed_quality_ids = [quality]
		template.main_roll_rules = [ItemRollRule.create(quality, &"", StatRegistry.MAX_HP, StatRegistry.FLAT, 2, 2)]
		template.affix_rules = [ItemRollRule.create(quality, &"add_attack", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 1, 1)]
		if quality == &"silver":
			template.affix_rules.append(ItemRollRule.create(quality, &"add_magic", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 1, 1))
		catalog[template.template_id] = template

	var store := _w1_runtime_store(catalog)
	var boot := V101ProfileBootstrap.initialize(store, 456, catalog)
	assert_true(boot.has_profile(), boot.diagnostics.summary())
	var seed := boot.snapshot.duplicate_data()
	seed["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 789)
	seed["next_character_counter"] = 3
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(seed, catalog, diag)
	var equipment_ids: Array[StringName] = []
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		if slot == &"weapon":
			continue
		var quality: StringName = &"silver" if slot == &"helmet" else &"bronze"
		var affixes: Array[ItemRolledValue] = [
			ItemRolledValue.create(&"add_attack", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 1)]
		if quality == &"silver":
			affixes.append(ItemRolledValue.create(&"add_magic", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 1))
		equipment_ids.append(StringName("item_%d" % owner.next_item_counter()))
		owner = owner.stage_admit(&"char_2", StringName("test_" + String(slot)), quality,
			[ItemRolledValue.create(&"", StatRegistry.MAX_HP, StatRegistry.FLAT, 2)], affixes, diag)
		assert_not_null(owner, diag.summary())
		if owner == null:
			return
	seed.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	seed["characters"]["char_2"].merge(V101ItemWireCodec.encode_location(owner, &"char_2"), true)
	assert_true(store.save_snapshot(SaveSnapshot.create(seed)).succeeded())

	var runtime := _w1_profile_runtime(store, catalog)
	assert_eq(runtime.initialize(999).status, SaveLoadResult.STATUS_LOADED)
	var wand_before: Dictionary = runtime.snapshot()["item_instances"]["item_2"]
	assert_true(runtime.menu_loadout(&"deposit", &"item_2", runtime.revision(), true, diag), diag.summary())
	assert_eq(runtime.stash_ids(), [&"item_2"])
	assert_true(runtime.select_character(&"char_2", runtime.revision(), true, diag), diag.summary())
	assert_true(runtime.menu_loadout(&"withdraw", &"item_2", runtime.revision(), true, diag), diag.summary())
	assert_true(runtime.menu_loadout(&"equip", &"item_2", runtime.revision(), true, diag), diag.summary())
	for id: StringName in equipment_ids:
		assert_true(runtime.menu_loadout(&"equip", id, runtime.revision(), true, diag), diag.summary())
	assert_eq(runtime.equipped_items().size(), 8)
	assert_eq(runtime.stash_ids(), [])
	assert_eq(runtime.snapshot()["item_instances"]["item_2"], wand_before)
	assert_eq(runtime.item(equipment_ids[0]).quality_id(), &"silver")
	assert_eq(runtime.item(equipment_ids[0]).affixes().size(), 2)
	assert_eq(runtime.item(equipment_ids[1]).quality_id(), &"bronze")
	assert_eq(runtime.item(equipment_ids[1]).affixes().size(), 1)
	var stats := runtime.menu_stats(diag)
	assert_eq(stats.max_hp, 238)
	assert_eq(stats.physical_atk, 107)
	assert_eq(stats.magic_atk, 106)

	var reopened := _w1_profile_runtime(_w1_runtime_store(catalog), catalog)
	assert_eq(reopened.initialize(999).status, SaveLoadResult.STATUS_LOADED)
	assert_eq(reopened.selected_id(), &"char_2")
	assert_eq(reopened.equipped_items(), runtime.equipped_items())
	assert_eq(reopened.snapshot(), runtime.snapshot())


func test_w1_runtime_restores_compatible_backup_after_malformed_primary() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var store := _w1_runtime_store(catalog)
	var boot := V101ProfileBootstrap.initialize(store, 123, catalog)
	assert_true(boot.has_profile())
	var profile := boot.snapshot.duplicate_data()
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var primary := FileAccess.open(DIRECTORY + ProfileSaveStore.FILE_NAME, FileAccess.WRITE)
	primary.store_string("{broken primary")
	primary.close()
	var reopened := _w1_profile_runtime(_w1_runtime_store(catalog), catalog)
	assert_eq(reopened.initialize(999).status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_true(reopened.is_ready())
	assert_eq(reopened.snapshot(), profile)
	assert_eq(reopened.inventory_ids(), [&"item_1", &"item_2"])


func test_w1_runtime_full_stash_rejects_transfer_without_a_checkpoint() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var store := _w1_runtime_store(catalog)
	var boot := V101ProfileBootstrap.initialize(store, 123, catalog)
	assert_true(boot.has_profile(), boot.diagnostics.summary())
	var profile := boot.snapshot.duplicate_data()
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(profile, catalog, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	for index: int in V101ProfileItems.SHARED_STASH_CAPACITY:
		var id := StringName("item_%d" % owner.next_item_counter())
		owner = owner.stage_admit(&"char_1", V101W1BattleContent.starter_id(&"sword"), &"bronze",
			V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
		if owner != null:
			owner = owner.stage_transfer(&"char_1", id, true, true, diag)
		assert_not_null(owner, diag.summary())
		if owner == null:
			return
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	var runtime := _w1_profile_runtime(store, catalog)
	assert_eq(runtime.initialize(999).status, SaveLoadResult.STATUS_LOADED)
	assert_eq(runtime.stash_ids().size(), V101ProfileItems.SHARED_STASH_CAPACITY)
	var revision := runtime.revision()
	var hashes := _save_file_hashes()
	assert_false(runtime.menu_loadout(&"deposit", &"item_1", revision, true, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_FULL), diag.summary())
	assert_eq(runtime.revision(), revision)
	assert_eq(runtime.snapshot(), profile)
	assert_eq(_save_file_hashes(), hashes)


func test_known_old_unit_profile_is_losslessly_read_without_writes_and_canonical_checkpoint_is_idempotent() -> void:
	var store := _store()
	var whole := _profile()
	var first: Dictionary = whole["characters"]["char_1"]
	first["exp"] = 1
	first["exp_reserve"] = 5
	first["mastery_by_family"] = {"sword": 2, "wand": 0}
	whole["characters"]["char_2"]["exp"] = 3
	var legacy_wire := V2Shape.from_v4(whole)
	legacy_wire["settings"] = {}
	for row: Dictionary in legacy_wire["characters"].values():
		row.erase("first_loot_state")
		row.erase("wallet")
	_write_progression_fixture(ProfileSaveStore.FILE_NAME, JSON.stringify(legacy_wire))
	_write_progression_fixture(ProfileSaveStore.BACKUP_NAME, JSON.stringify(legacy_wire))
	var old_hashes := _save_file_hashes()
	var loaded := store.load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	if not loaded.has_profile():
		return
	var normalized := loaded.snapshot.duplicate_data()
	var expected := whole.duplicate(true)
	var expected_first: Dictionary = expected["characters"]["char_1"]
	expected_first["exp"] = 100
	expected_first["exp_reserve"] = 500
	expected_first["mastery_by_family"] = {"sword": 200, "wand": 0}
	expected["characters"]["char_2"]["exp"] = 300
	assert_eq(normalized, expected, "Only known progression, first-loot and zero-wallet fields may normalize.")
	assert_eq(_save_file_hashes(), old_hashes, "World/item/roll and both on-disk copies are exact on read.")
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(store.save_snapshot(loaded.snapshot).succeeded())
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		assert_eq(FileAccess.get_sha256(DIRECTORY + name), old_hashes[name])
	var temp_failed_reopen := _store().load_snapshot()
	assert_eq(temp_failed_reopen.status, SaveLoadResult.STATUS_LOADED)
	if temp_failed_reopen.has_profile():
		assert_eq(temp_failed_reopen.snapshot.duplicate_data(), expected)
	store.fault_hook = func(phase: String) -> bool: return phase == "after_primary_to_backup"
	assert_false(store.save_snapshot(loaded.snapshot).succeeded())
	assert_false(FileAccess.file_exists(DIRECTORY + ProfileSaveStore.FILE_NAME))
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME), old_hashes[ProfileSaveStore.FILE_NAME])
	var fallback := _store().load_snapshot()
	assert_eq(fallback.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	if not fallback.has_profile():
		return
	assert_eq(fallback.snapshot.duplicate_data(), expected, "Old recoverable copy is still normalized exactly once.")
	store.fault_hook = Callable()
	assert_true(store.save_snapshot(fallback.snapshot).succeeded())
	var reopened := _store().load_snapshot()
	assert_eq(reopened.status, SaveLoadResult.STATUS_LOADED)
	if reopened.has_profile():
		assert_eq(reopened.snapshot.duplicate_data(), expected)
	var decoded := JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + ProfileSaveStore.FILE_NAME)) as Dictionary
	assert_eq(decoded.get("settings"), {"progression_units": "points_x100", "first_loot_policy": "w1_first_valid_pick_v1",
		"wallet_schema": V101ProfileSaveCodec.WALLET_SCHEMA, "loop_schema": "loop_v1"})
	assert_eq(int(decoded["characters"]["char_1"]["exp"]), 100)
	assert_false(V101ProfileSaveCodec.validate(legacy_wire, _catalog()).is_valid(), "Only canonical marked writes are allowed.")


func test_unknown_or_overflowing_units_preserve_either_v2_copy_before_any_fallback_or_rotation() -> void:
	var valid := _profile()
	var unknown := valid.duplicate(true)
	unknown["settings"]["progression_units"] = "unsupported_points"
	var overflow := V2Shape.from_v4(valid)
	overflow["settings"] = {}
	for row: Dictionary in overflow["characters"].values():
		row.erase("first_loot_state")
		row.erase("wallet")
	overflow["characters"]["char_2"]["mastery_by_family"] = {"wand": 90071992547410}
	for bad: Dictionary in [unknown, overflow]:
		for in_primary: bool in [true, false]:
			var other := JSON.stringify(valid) if in_primary or bad == unknown else "malformed prior primary"
			_write_progression_fixture(ProfileSaveStore.FILE_NAME, JSON.stringify(bad) if in_primary else other)
			_write_progression_fixture(ProfileSaveStore.BACKUP_NAME, other if in_primary else JSON.stringify(bad))
			var hashes := _save_file_hashes()
			var opened := _store().load_snapshot()
			assert_false(opened.has_profile(), "Unsupported data must never fall back or be quarantined.")
			assert_true(opened.diagnostics.has_code(&"v101_progression_units_incompatible"), opened.diagnostics.summary())
			assert_eq(_save_file_hashes(), hashes)
			var saved := _store().save_snapshot(SaveSnapshot.create(valid))
			assert_false(saved.succeeded())
			assert_true(saved.diagnostics.has_code(&"v101_progression_units_incompatible"), saved.diagnostics.summary())
			assert_eq(_save_file_hashes(), hashes)


func _write_progression_fixture(name: String, contents: String) -> void:
	var file := FileAccess.open(DIRECTORY + name, FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(contents)
		file.close()


func test_previous_cents_wire_preserves_old_rolls_and_never_regrants_ambiguous_attempts() -> void:
	var old := V2Shape.from_v4(_profile())
	old["settings"] = {"progression_units": "points_x100"}
	for row: Dictionary in old["characters"].values():
		row.erase("first_loot_state")
		row.erase("wallet")
	old["characters"]["char_1"]["attempt_counter"] = 5
	old["characters"]["char_1"]["exp"] = 155
	assert_true(old["characters"]["char_1"]["reward_claim_ids"].is_empty(), "Compacted prior claims don't prove eligibility.")
	_write_progression_fixture(ProfileSaveStore.FILE_NAME, JSON.stringify(old))
	_write_progression_fixture(ProfileSaveStore.BACKUP_NAME, JSON.stringify(old))
	var hashes := _save_file_hashes()
	var store := _store()
	var loaded := store.load_snapshot()
	assert_true(loaded.has_profile())
	if not loaded.has_profile():
		return
	var expected := _profile()
	expected["characters"]["char_1"]["attempt_counter"] = 5
	expected["characters"]["char_1"]["exp"] = 155
	expected["characters"]["char_1"]["first_loot_state"] = "legacy_unknown"
	expected["characters"]["char_2"]["first_loot_state"] = "eligible"
	assert_eq(loaded.snapshot.duplicate_data(), expected, "Attempt-zero is unambiguous, but empty post-attempt history isn't.")
	assert_eq(_save_file_hashes(), hashes)
	assert_false(V101ProfileSaveCodec.validate(old, _catalog()).is_valid(), "Only canonical marked writes are legal.")
	assert_true(store.save_snapshot(loaded.snapshot).succeeded())
	var reopened := _store().load_snapshot()
	assert_true(reopened.has_profile())
	if reopened.has_profile():
		assert_eq(reopened.snapshot.duplicate_data(), expected)


func test_incompatible_first_loot_marker_or_row_preserves_both_copies_without_temps() -> void:
	var good := _profile()
	var unknown := good.duplicate(true)
	unknown["settings"]["first_loot_policy"] = "future_loot"
	var missing_row := good.duplicate(true)
	missing_row["characters"]["char_2"].erase("first_loot_state")
	var disguised := good.duplicate(true)
	disguised["settings"].erase("first_loot_policy")
	disguised["characters"]["char_1"]["first_loot_state"] = "consumed"
	var unknown_row := good.duplicate(true)
	unknown_row["characters"]["char_1"]["first_loot_state"] = "future"
	var impossible := good.duplicate(true)
	impossible["characters"]["char_1"]["first_loot_state"] = "consumed"  # attempt high-water is still zero
	for bad: Dictionary in [unknown, missing_row, disguised, unknown_row, impossible]:
		for placement: String in ["primary", "backup", "backup_mixed"]:
			var primary := JSON.stringify(bad if placement == "primary" else good)
			_write_progression_fixture(ProfileSaveStore.FILE_NAME,
				"malformed primary" if placement == "backup_mixed" else primary)
			_write_progression_fixture(ProfileSaveStore.BACKUP_NAME,
				JSON.stringify(good if placement == "primary" else bad))
			var hashes := _save_file_hashes()
			var opened := _store().load_snapshot()
			assert_false(opened.has_profile(), "Never substitute the other copy on a policy mismatch.")
			assert_true(opened.diagnostics.has_code(&"v101_first_loot_policy_incompatible"), opened.diagnostics.summary())
			assert_eq(_save_file_hashes(), hashes)
			var saved := _store().save_snapshot(SaveSnapshot.create(good))
			assert_false(saved.succeeded())
			assert_true(saved.diagnostics.has_code(&"v101_first_loot_policy_incompatible"), saved.diagnostics.summary())
			assert_eq(_save_file_hashes(), hashes, "No temp, quarantine, overwrite, or rotation.")


func test_duplicate_economy_members_cannot_shadow_valid_values() -> void:
	var raw := JSON.stringify(_profile())
	assert_true(V101ProfileSaveCodec.decode(raw, _catalog()).diagnostics.is_valid())
	for key: String in ["item_1", "locked", "spent_cogs", "enhancement", "economy", "tactical_rules"]:
		var token := JSON.stringify(key) + ":"
		var altered := raw.replace(token, token + "null," + token)
		assert_ne(altered, raw)
		assert_eq(JSON.parse_string(altered), JSON.parse_string(raw))
		var result := V101ProfileSaveCodec.decode(altered, _catalog())
		assert_false(result.diagnostics.is_valid(), key)
		assert_eq(result.data, {})
