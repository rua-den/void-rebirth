extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"
## EXT-60: documented defaults, v2 upgrade with old values intact, no write on load.


func test_new_character_defaults_every_block() -> void:
	var profile := V101ProfileSaveCodec.new_profile()
	assert_eq(profile["save_version"], 4)
	assert_eq(profile["settings"]["loop_schema"], "loop_v1")
	var row := V101ProfileSaveCodec.new_character("char_1", 7)
	var untouched := {"next_wave": 1, "cleared": false, "boss_clears": 0}
	assert_eq(row["world_progress"], {"area_unlocks": ["area_01"],
		"areas": {"area_01": untouched, "area_02": untouched, "area_03": untouched},
		"foundation_complete": false})
	assert_eq(row["loop"], {"director": {"settings": {"auto_advance": true, "auto_retry": true,
				"retry_limit": 2, "fallback_mode": "best_farm", "resume_on_launch": false},
			"last_state": "IDLE_MENU", "last_area": "area_01", "death_streak": 0},
		"bounties": {"serial": 0, "active": [], "claimed_ids": [], "claimed_total": 0,
			"chest_serial": 0, "chest_queue": [], "pending_chests": 0, "last_rerolled_id": ""}})
	assert_eq(row["collection"], {"milestones": []})


func test_every_v2_fixture_upgrades_with_old_values_intact_and_without_writing() -> void:
	for name: String in NAMES:
		before_each()
		var bytes := _fixture(name)
		_write("profile.json", bytes)
		var old := _raw(name)
		var loaded := _store().load_snapshot()
		assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED, name + ": " + loaded.diagnostics.summary())
		if not loaded.has_profile():
			continue
		var now := loaded.snapshot.duplicate_data()
		assert_eq(_read("profile.json"), bytes, name + ": load must not write")
		assert_eq(Array(DirAccess.get_files_at(DIRECTORY)), ["profile.json"], name)
		assert_eq(now["save_version"], 4, name)
		for key: String in old:
			if key not in ["save_version", "settings", "characters"]:
				assert_eq(now[key], old[key], name + "." + key)
		var settings: Dictionary = now["settings"].duplicate()
		assert_true(settings.erase("loop_schema"), name)
		assert_eq(settings, old["settings"], name)
		assert_eq(now["characters"].size(), old["characters"].size(), name)
		for id: String in old["characters"]:
			var before: Dictionary = old["characters"][id]
			var after: Dictionary = now["characters"][id]
			for key: String in before:
				if key != "world_progress":
					assert_eq(after[key], before[key], "%s.%s.%s" % [name, id, key])
			assert_eq(after.size(), before.size() + 2, name)
			var was: Dictionary = before["world_progress"]
			var world: Dictionary = after["world_progress"]
			var done: bool = was["conquest_complete"]
			assert_eq(world["areas"]["area_01"], {"next_wave": was["next_wave"], "cleared": done,
				"boss_clears": 1 if done else 0}, name)
			assert_eq(world["areas"]["area_02"], {"next_wave": 1, "cleared": false, "boss_clears": 0}, name)
			assert_eq(world["foundation_complete"], done, name)
			assert_eq(world["area_unlocks"], ["area_01", "area_02"] if done else ["area_01"], name)
			var expected := V101LoopSaveBlocks.default_loop("area_02" if done else "area_01")
			assert_eq(after["loop"], expected, name)
			assert_eq(after["collection"], {"milestones": []}, name + ": no retroactive grant")
		assert_eq(_store().load_snapshot().snapshot.duplicate_data(), now, name + ": idempotent")


func test_first_checkpoint_writes_v4_keeps_v2_backup_and_v4_is_byte_stable() -> void:
	for name: String in NAMES:
		before_each()
		_write("profile.json", _fixture(name))
		var store := _store()
		var upgraded := store.load_snapshot().snapshot
		var saved := store.save_snapshot(upgraded)
		assert_true(saved.succeeded(), name + ": " + saved.diagnostics.summary())
		var written := _read("profile.json")
		assert_eq(_read("profile.json.bak"), _fixture(name), name + ": original v2 bytes retained")
		var reopen := _store()
		var again := reopen.load_snapshot()
		assert_eq(again.snapshot.duplicate_data(), upgraded.duplicate_data(), name)
		assert_true(reopen.save_snapshot(again.snapshot).succeeded(), name)
		assert_eq(_read("profile.json"), written, name + ": v4 reopens byte for byte")


func test_populated_blocks_round_trip_byte_for_byte_and_async_matches_sync() -> void:
	var profile := _populated()
	var store := _store()
	assert_eq(store.load_snapshot().status, SaveLoadResult.STATUS_NEW_PROFILE)
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var written := _read("profile.json")
	var reopen := _store()
	var loaded := reopen.load_snapshot()
	assert_eq(loaded.snapshot.duplicate_data(), profile)
	var handle := reopen.begin_async_checkpoint(loaded.snapshot)
	handle.wait()
	assert_true(handle.is_committed())
	assert_eq(_read("profile.json"), written)


func test_durable_warden_credit_survives_upgrade_and_new_v4() -> void:
	for name: String in NAMES:
		var world: Dictionary = _upgraded(name)["characters"]["char_1"]["world_progress"]
		var diag := ValidationResult.new()
		var proof := V101FirstAdvancement.from_durable_world(&"char_1", 1, world, diag)
		assert_eq(proof != null, name in ["v2_warden_cleared", "v2_rank1_ready", "v2_pack_stash"], name)
	var fresh: Dictionary = V101ProfileSaveCodec.new_character("char_1", 1)["world_progress"]
	assert_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))
	# The level gate may hold Area 02 back in a later flow; the credit is foundation_complete.
	fresh["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	fresh["foundation_complete"] = true
	assert_not_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))
	fresh["areas"].erase("area_03")
	assert_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))
