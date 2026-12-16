extends GutTest
## C11 full-envelope and actual filesystem protocol regressions.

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
	invalid["characters"]["char_1"]["world_progress"]["next_wave"] = 0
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
