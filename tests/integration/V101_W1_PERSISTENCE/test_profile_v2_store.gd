extends GutTest
## C11 full-envelope and actual filesystem protocol regressions.

func _catalog() -> Dictionary:
	var t := V101ItemTemplate.new()
	t.template_id = &"fixture_sword"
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


func _store() -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(_catalog(), diag, DIRECTORY)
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
