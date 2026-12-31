extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"
## Unknown versions and partial or malformed blocks are rejected without data loss.


func _rejected(profile: Dictionary, label: String) -> void:
	var before := profile.duplicate(true)
	assert_false(V101ProfileSaveCodec.validate(profile, _catalog()).is_valid(), label)
	assert_false(V101ProfileSaveCodec.decode(JSON.stringify(profile), _catalog()).diagnostics.is_valid(), label)
	assert_eq(profile, before, label + ": no repair")


func _mutated(path: Array, value: Variant = null, erase: bool = false) -> Dictionary:
	var profile := _populated()
	var target: Variant = profile["characters"]["char_1"]
	for key: Variant in path.slice(0, -1):
		target = target[key]
	if erase:
		target.erase(path.back())
	else:
		target[path.back()] = value
	return profile


func test_populated_control_is_valid() -> void:
	var diag := V101ProfileSaveCodec.validate(_populated(), _catalog())
	assert_true(diag.is_valid(), diag.summary())


func test_partial_blocks_are_rejected() -> void:
	var paths: Array = [["loop"], ["collection"], ["world_progress"], ["loop", "director"],
		["loop", "bounties"], ["loop", "director", "settings"], ["loop", "director", "last_area"],
		["loop", "director", "settings", "retry_limit"], ["loop", "bounties", "chest_queue"],
		["loop", "bounties", "pending_chests"], ["collection", "milestones"],
		["world_progress", "areas"], ["world_progress", "foundation_complete"],
		["world_progress", "areas", "area_02"], ["world_progress", "areas", "area_01", "boss_clears"]]
	for path: Array in paths:
		_rejected(_mutated(path, null, true), "missing " + str(path))


func test_malformed_values_are_rejected() -> void:
	var rows: Array = [
		[["loop", "extra"], 1], [["collection", "titles"], []],
		[["loop", "director", "settings", "auto_advance"], 1],
		[["loop", "director", "settings", "retry_limit"], 6],
		[["loop", "director", "settings", "fallback_mode"], "other"],
		[["loop", "director", "last_state"], "ADVANCE_BANNER"],
		[["loop", "director", "last_area"], "area_03"],
		[["loop", "director", "death_streak"], 100],
		[["loop", "bounties", "serial"], 6],
		[["loop", "bounties", "claimed_ids"], ["bty_1", "bty_1"]],
		[["loop", "bounties", "claimed_ids"], ["bty_7"]],
		[["loop", "bounties", "claimed_total"], 1],
		[["loop", "bounties", "active"], [{}]],
		[["loop", "bounties", "active", 0, "progress"], 41],
		[["loop", "bounties", "active", 0, "state"], "complete"],
		[["loop", "bounties", "active", 0, "area"], "area_03"],
		[["loop", "bounties", "active", 0, "params", "count"], -1],
		[["loop", "bounties", "active", 0, "reward", "gold"], 1.5],
		[["loop", "bounties", "chest_queue", 1, "chest_id"], "chest_1"],
		[["loop", "bounties", "chest_queue", 0, "source"], "shop"],
		[["loop", "bounties", "chest_queue", 0, "band"], 9],
		[["collection", "milestones"], ["ms.level.10", "ms.area_clear.area_01"]],
		[["collection", "milestones"], ["ms.level.10", "ms.level.10"]],
		[["collection", "milestones"], ["level.10"]],
		[["world_progress", "areas", "area_01", "next_wave"], 31],
		[["world_progress", "areas", "area_02", "boss_clears"], 1],
		[["world_progress", "area_unlocks"], ["area_02", "area_01"]],
		[["world_progress", "area_unlocks"], ["area_01", "area_04"]]]
	for row: Array in rows:
		_rejected(_mutated(row[0], row[1]), str(row))
	# EXT-05: a credit without a Warden clear, and an Area 03 clear without its credit.
	var fresh := V101ProfileSaveCodec.new_character("char_1", 1)
	var unearned := _populated()
	unearned["characters"]["char_1"]["world_progress"] = fresh["world_progress"].duplicate(true)
	unearned["characters"]["char_1"]["world_progress"]["foundation_complete"] = true
	unearned["characters"]["char_1"]["loop"] = fresh["loop"].duplicate(true)
	_rejected(unearned, "credit without a boss clear")
	var uncredited := _populated()
	var world: Dictionary = uncredited["characters"]["char_1"]["world_progress"]
	for id: String in ["area_02", "area_03"]:
		world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["area_unlocks"] = ["area_01", "area_02", "area_03"]
	world["foundation_complete"] = false
	_rejected(uncredited, "Area 03 clear without its credit")
	var six := _populated()
	var queue: Array = six["characters"]["char_1"]["loop"]["bounties"]["chest_queue"]
	for n: int in range(3, 7):
		queue.append({"chest_id": "chest_%d" % n, "band": 1, "source": "bounty"})
	_rejected(six, "six chests")


func test_v2_with_v4_blocks_and_versions_outside_supported_are_rejected() -> void:
	for key: String in ["loop", "collection"]:
		var mixed := _raw("v2_mid_run")
		mixed["characters"]["char_1"][key] = V101LoopSaveBlocks.default_loop() if key == "loop" \
			else V101LoopSaveBlocks.default_collection()
		assert_false(V101ProfileSaveCodec.decode(JSON.stringify(mixed), _catalog()).diagnostics.is_valid(), key)
	for version: int in [1, 3, 10]: # V101-D101: 9 is current.
		var other := _populated()
		other["save_version"] = version
		_rejected(other, "version %d" % version)


func test_unknown_version_primary_keeps_its_bytes() -> void:
	for version: int in [3, 10, 99]: # V101-D101
		before_each()
		var profile := _populated()
		profile["save_version"] = version
		var bytes := JSON.stringify(profile)
		_write("profile.json", bytes)
		var store := _store()
		var loaded := store.load_snapshot()
		assert_false(loaded.has_profile(), str(version))
		assert_false(loaded.diagnostics.is_valid(), str(version))
		var kept := "profile.json" if version == 3 else "profile.unsupported.json"
		assert_eq(_read(kept), bytes, str(version))
		assert_false(_store().load_snapshot().has_profile(), "Never start over an unreadable save.")


func test_unknown_loop_schema_is_preserved_in_place() -> void:
	var profile := _populated()
	profile["settings"]["loop_schema"] = "loop_v2"
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	_write("profile.json.bak", _fixture("v2_mid_run"))
	var loaded := _store().load_snapshot()
	assert_false(loaded.has_profile())
	assert_true(loaded.diagnostics.has_code(V101ProfileSaveCodec.CODE_LOOP_SCHEMA), loaded.diagnostics.summary())
	assert_eq(_read("profile.json"), bytes)
	assert_eq(_read("profile.json.bak"), _fixture("v2_mid_run"))


func test_backup_fallback_across_versions() -> void:
	var partial := _populated()
	partial["characters"]["char_1"].erase("loop")
	var v4 := JSON.stringify(_populated())
	var cases: Array = [["partial v4 over v2", JSON.stringify(partial), _fixture("v2_mid_run")],
		["truncated v4 over v2", v4.left(200), _fixture("v2_mid_run")],
		["future over v4", "{\"save_version\":10}", v4], # V101-D101: 9 is current.
		["v3 over v4", "{\"save_version\":3}", v4]]
	for row: Array in cases:
		before_each()
		_write("profile.json", row[1])
		_write("profile.json.bak", row[2])
		var loaded := _store().load_snapshot()
		assert_eq(loaded.status, SaveLoadResult.STATUS_RECOVERED_BACKUP, row[0] + ": " + loaded.diagnostics.summary())
		assert_eq(_read("profile.json.bak"), row[2], row[0])
		var kept: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(func(file: String) -> String: return _read(file))
		assert_has(kept, row[1], row[0] + ": rejected primary bytes retained")


func test_v2_primary_over_v4_backup_loads_the_primary() -> void:
	_write("profile.json", _fixture("v2_mid_run"))
	_write("profile.json.bak", JSON.stringify(_populated()))
	var loaded := _store().load_snapshot()
	assert_eq(loaded.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(loaded.snapshot.duplicate_data(), _upgraded("v2_mid_run"))


func test_repeat_history_rejects_invalid_clocks_rates_and_floors() -> void:
	var p := _populated()
	p.offline_clock.last_seen_utc = 1
	_rejected(p, "backwards maximum")
	p.offline_clock = {"active": false, "last_seen_utc": 999, "max_seen_utc": 999,
		"recipient": "char_999", "last_grant_id": "offline|123"}
	_rejected(p, "unknown recipient")
	_rejected(_mutated(["rift", "best_floor"], 10), "floor without a run")
	_rejected(_mutated(["offline"], {"version": 1, "source": "area_08",
		"windows": {"area_08": [[1, 1, 1]]}}), "uncleared source")
