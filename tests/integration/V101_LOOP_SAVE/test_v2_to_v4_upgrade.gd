extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"
## EXT-60: documented defaults, v2 upgrade with old values intact, no write on load.

const AREA: String = "ms.area_clear.area_01"
const LEVELS: Array[String] = ["ms.level.10", "ms.level.20", "ms.level.30"]
## LOOP_SYSTEMS 5.4 for char_1 of each fixture; every other character is level 1.
const REACHED: Dictionary = {"v2_fresh": [], "v2_mid_run": [], "v2_warden_cleared": [AREA],
	"v2_rank1_ready": [AREA, "ms.level.10", "ms.level.20", "ms.level.30"],
	"v2_pack_stash": [AREA, "ms.level.10", "ms.level.20", "ms.level.30"],
	"v2_before_warden": ["ms.level.10", "ms.level.20", "ms.level.30"]}


func test_new_character_defaults_every_block() -> void:
	var profile := V101ProfileSaveCodec.new_profile()
	assert_eq(profile["save_version"], V101ProfileSaveCodec.SAVE_VERSION)
	assert_eq(profile["settings"]["loop_schema"], "loop_v1")
	var row := V101ProfileSaveCodec.new_character("char_1", 7)
	var untouched := {"next_wave": 1, "cleared": false, "boss_clears": 0}
	assert_eq(row["world_progress"], {"area_unlocks": ["area_01"],
		"areas": {"area_01": untouched, "area_02": untouched, "area_03": untouched, "area_04": untouched, "area_05": untouched, "area_06": untouched, "area_07": untouched, "area_08": untouched},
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
		assert_eq(now["save_version"], V101ProfileSaveCodec.SAVE_VERSION, name)
		for rec: Dictionary in old.item_instances.values():
			rec.merge({"enhancement": 0, "spent_cogs": 0, "locked": false})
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
			assert_eq(after.size(), before.size() + 6, name)
			assert_eq(after["known_capstones"], [], name)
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
			assert_eq(after["collection"], {"milestones": REACHED[name] if id == "char_1" else []},
				name + ": reached ids are listed, so they can never be paid later")
		assert_eq(_store().load_snapshot().snapshot.duplicate_data(), now, name + ": idempotent")


func test_level_thresholds_are_listed_without_payment() -> void:
	for level: int in [1, 9, 10, 19, 20, 29, 30]:
		var old := _raw("v2_mid_run")
		var row: Dictionary = old["characters"]["char_1"]
		var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
		row.merge({"level": level, "exp": 0, "earned_attribute_points": points, "unspent_attribute_points": points,
			"attribute_allocations": {"str": 0, "agi": 0, "vit": 0, "int": 0}}, true)
		var decoded := V101ProfileSaveCodec.decode(JSON.stringify(old), _catalog())
		assert_true(decoded.diagnostics.is_valid(), decoded.diagnostics.summary())
		var after: Dictionary = decoded.data["characters"]["char_1"]
		assert_eq(after["collection"]["milestones"], LEVELS.slice(0, level / 10), str(level))
		assert_eq(after["wallet"], row["wallet"], str(level))
		assert_eq(after["exp"], row["exp"], str(level))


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
		assert_eq(proof != null, name in ["v2_warden_cleared", "v2_rank1_ready", "v2_pack_stash"], name + ": credit")
	var fresh: Dictionary = V101ProfileSaveCodec.new_character("char_1", 1)["world_progress"]
	assert_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))
	# The level gate may hold Area 02 back in a later flow; the credit is foundation_complete.
	fresh["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	fresh["foundation_complete"] = true
	assert_not_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))
	fresh["areas"].erase("area_03")
	assert_null(V101FirstAdvancement.from_durable_world(&"char_1", 1, fresh, ValidationResult.new()))


func test_frontier_profile_prefixes_keep_inventory_and_reject_future_rows() -> void:
	var current := _populated()
	for version: int in [5, 6]:
		var prior := current.duplicate(true)
		prior["save_version"] = version

		prior.erase("offline_clock")
		for owner_row: Dictionary in prior.characters.values():
			owner_row.erase("economy")
			owner_row.erase("offline")
			owner_row.erase("rift")
		for rec: Dictionary in prior.item_instances.values():
			for field: String in V101ItemWireCodec.GEAR_FIELDS:
				rec.erase(field)
		for row: Dictionary in prior["characters"].values():
			var areas: Dictionary = row["world_progress"]["areas"]
			areas.erase("area_08")
			if version == 5:
				areas.erase("area_07")
		var original := JSON.stringify(prior)
		var decoded := V101ProfileSaveCodec.decode(original, _catalog())
		assert_true(decoded["diagnostics"].is_valid(), decoded["diagnostics"].summary())
		assert_eq(decoded["data"], current)
		assert_eq(JSON.stringify(prior), original)
		var edited: Dictionary = prior["characters"]["char_1"]["world_progress"]["areas"]
		edited.erase("area_05")
		assert_false(V101ProfileSaveCodec.decode(JSON.stringify(prior), _catalog())["diagnostics"].is_valid())
	current["save_version"] = 5

	current.erase("offline_clock")
	for owner_row: Dictionary in current.characters.values():
		owner_row.erase("economy")
		owner_row.erase("offline")
		owner_row.erase("rift")
	for record: Dictionary in current["item_instances"].values():
		for key: String in V101ItemWireCodec.GEAR_FIELDS:
			record.erase(key)
	assert_false(V101ProfileSaveCodec.decode(JSON.stringify(current), _catalog())["diagnostics"].is_valid())


func test_future_first_clear_cannot_suppress_or_duplicate_an_item() -> void:
	for version: int in [5, 6]:
		var profile := _populated()
		profile["save_version"] = version

		profile.erase("offline_clock")
		for owner_row: Dictionary in profile.characters.values():
			owner_row.erase("economy")
			owner_row.erase("offline")
			owner_row.erase("rift")
		for rec: Dictionary in profile.item_instances.values():
			for field: String in V101ItemWireCodec.GEAR_FIELDS:
				rec.erase(field)
		var row: Dictionary = profile["characters"]["char_1"]
		if version == 5:
			for character: Dictionary in profile["characters"].values():
				for area: String in ["area_07", "area_08"]:
					character["world_progress"]["areas"].erase(area)
		assert_true(V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog())["diagnostics"].is_valid())
		row["collection"]["milestones"].append("ms.first_clear_item.area_08")
		assert_false(V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog())["diagnostics"].is_valid())
		row["collection"]["milestones"].pop_back()
		row["loop"]["bounties"]["chest_queue"] = [
			{"chest_id": "first_clear_area_07", "band": BountyBoard.band_of("area_07"), "source": "milestone"}]
		assert_false(V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog())["diagnostics"].is_valid())


func test_frontier_chest_waits_for_space_and_requires_its_exact_receipt() -> void:
	var row := V101ProfileSaveCodec.new_character("char_1", 7)
	row["world_progress"]["areas"]["area_07"]["cleared"] = true
	var queue: Array = row["loop"]["bounties"]["chest_queue"]
	for i in V101LoopSaveBlocks.MAX_CHEST_QUEUE:
		queue.append({"chest_id": "chest_%d" % (i + 1), "band": 1, "source": "bounty"})
	assert_false(BountyBoard.queue_first_clears(row))
	assert_true(BountyBoard.valid_first_clears(row))
	queue.pop_front()
	assert_true(BountyBoard.queue_first_clears(row))
	assert_true(BountyBoard.valid_first_clears(row))
	assert_false(BountyBoard.queue_first_clears(row))
	var chest: Dictionary = queue.back()
	chest["band"] = 1
	assert_false(BountyBoard.valid_first_clears(row))
	chest["band"] = BountyBoard.band_of("area_07")
	chest["source"] = "bounty"
	assert_false(BountyBoard.valid_first_clears(row))
	chest["source"] = "milestone"
	row["collection"]["milestones"].clear()
	assert_false(BountyBoard.valid_first_clears(row))
	row["collection"]["milestones"].append("ms.first_clear_item.area_07")
	queue.pop_back()
	assert_true(BountyBoard.valid_first_clears(row))
	assert_false(BountyBoard.queue_first_clears(row))


func test_v7_equipment_upgrades_once_and_preserves_backup() -> void:
	var current := _populated()
	var prior := current.duplicate(true)
	prior.save_version = 7
	prior.erase("offline_clock")
	for row: Dictionary in prior.characters.values():
		row.erase("rift")
		row.erase("offline")
	var original := JSON.stringify(prior)
	_write("profile.json", original)
	var store := _store()
	var loaded := store.load_snapshot()
	assert_eq(_read("profile.json"), original)
	assert_eq(loaded.snapshot.duplicate_data(), current)
	assert_true(store.save_snapshot(loaded.snapshot).succeeded())
	assert_eq(_read("profile.json.bak"), original)
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), current)
