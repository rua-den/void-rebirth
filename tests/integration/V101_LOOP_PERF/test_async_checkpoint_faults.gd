extends GutTest
## P0-WP04: interruption at every existing _interrupt point of the checkpoint protocol yields
## exactly the previous or the new checkpoint on reopen; never a mix, never duplicated state.

const DIR := "user://saves_v101/test_async_checkpoint_f/"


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


func _profile(last: String, level: int) -> Dictionary:
	var p := V101ProfileSaveCodec.new_profile()
	p["next_character_counter"] = 3
	p["last_character_id"] = last
	for id: String in ["char_1", "char_2"]:
		p["characters"][id] = V101ProfileSaveCodec.new_character(id, 123)
	p["characters"]["char_1"]["attempt_counter"] = level
	p["next_item_counter"] = 2
	p["shared_stash"] = ["item_1"]
	p["item_instances"] = {"item_1": {"instance_id": "item_1", "template_id": "fixture_sword",
		"quality_id": "bronze", "roll_schema_version": 1,
		"enhancement": 0, "spent_cogs": 0, "locked": false,
		"main_stats": [{"stat_id": "physical_atk", "kind": "flat", "value": 23}],
		"affixes": [{"affix_id": "fixture_hp", "stat_id": "max_hp", "kind": "flat", "value": 4}]}}
	return p


func _store() -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(_catalog(), diag, DIR)
	assert_true(diag.is_valid(), diag.summary())
	return store


func _clean() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func before_each() -> void:
	_clean()


func after_each() -> void:
	_clean()
	DirAccess.remove_absolute(DIR)


func test_each_interrupt_point_yields_previous_or_new_never_a_mix() -> void:
	var old := _profile("char_1", 1)
	var next := _profile("char_2", 2)
	# Pre-commit points fail and keep the previous checkpoint; the post-commit point is a success.
	var expected_new := {"after_temp_write": false, "after_temp_verify": false,
		"after_primary_to_backup": false, "after_temp_to_primary": true}
	for phase: String in expected_new:
		_clean()
		var writer := _store()
		assert_true(writer.save_snapshot(SaveSnapshot.create(old)).succeeded(), phase)
		writer.fault_hook = func(p: String) -> bool: return p == phase
		var handle := writer.begin_async_checkpoint(SaveSnapshot.create(next))
		handle.wait()
		assert_eq(handle.is_committed(), expected_new[phase], phase)
		var reopened := _store().load_snapshot()
		assert_true(reopened.has_profile(), phase)
		var data := reopened.snapshot.duplicate_data()
		assert_eq(data, next if expected_new[phase] else old, phase)
		assert_eq(data["item_instances"].size(), 1, "No duplicated items: " + phase)
		assert_eq(data["shared_stash"], ["item_1"], "No duplicated stash entries: " + phase)
		assert_eq(data["next_item_counter"], 2, phase)
		assert_eq(data["wallet"] if data.has("wallet") else null, (next if expected_new[phase] else old).get("wallet"),
			"Wallet identical to one whole checkpoint: " + phase)


func test_failed_async_write_can_be_retried_and_a_newer_one_wins() -> void:
	var old := _profile("char_1", 1)
	var newer := _profile("char_2", 4)
	var writer := _store()
	assert_true(writer.save_snapshot(SaveSnapshot.create(old)).succeeded())
	writer.fault_hook = func(p: String) -> bool: return p == "after_primary_to_backup"
	var failed := writer.begin_async_checkpoint(SaveSnapshot.create(_profile("char_2", 3)))
	failed.wait()
	assert_false(failed.is_committed())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), old)
	writer.fault_hook = Callable()
	var retry := writer.begin_async_checkpoint(SaveSnapshot.create(newer))
	retry.wait()
	assert_true(retry.is_committed(), retry.result.diagnostics.summary() if retry.result != null else "")
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), newer)


func test_local_lease_still_excludes_a_second_store_during_an_async_write() -> void:
	var first := _store()
	var second := _store()
	assert_true(first.save_snapshot(SaveSnapshot.create(_profile("char_1", 1))).succeeded())
	var stale := second.load_snapshot()
	assert_true(stale.has_profile())
	var handle := first.begin_async_checkpoint(SaveSnapshot.create(_profile("char_2", 2)))
	handle.wait()
	# After the commit the second store's observed hashes are stale: it must be refused, not overwrite.
	var refused := second.save_snapshot(stale.snapshot)
	assert_false(refused.succeeded())
	assert_true(refused.diagnostics.has_code(ProfileSaveStore.CODE_V101_SAVE_CHANGED), refused.diagnostics.summary())
	assert_eq(_store().load_snapshot().snapshot.data["last_character_id"], "char_2")
