extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"

const RUST: StringName = &"area_06"
const LOCKED := {"next_wave": 1, "cleared": false, "boss_clears": 0}


func _abbey(catalog: AreaCatalog, abbess_cleared: bool) -> WorldProgressionState:
	var state := WorldProgressionState.initial()
	state.ensure_catalog(catalog)
	for index: int in range(5):
		var id: StringName = AreaCatalog.AREA_IDS[index]
		state.unlock_eligible(catalog, 50, AttributeAllocation.RANK_1)
		if index < 4 or abbess_cleared:
			assert_true(state.record_boss_clear(id, catalog.find(id).boss_wave, catalog), String(id))
	return state


func test_rust_each_gate_and_both_completion_orders() -> void:
	var catalog := AreaCatalog.live()
	var state := _abbey(catalog, true)
	var picker := WorldSelectionService.new(catalog, state)
	picker.set_character_progress(50, AttributeAllocation.BASE)
	assert_false(picker.can_select(RUST), "Rank I required independent of Abbess and level")
	assert_false(state.contains(RUST))
	picker.set_character_progress(49, AttributeAllocation.RANK_1)
	assert_false(picker.can_select(RUST), "one level short")
	picker.set_character_level(50)
	assert_eq(picker.select(RUST), WorldSelectionService.Result.OK, "level earned after Abbess")
	assert_false(picker.can_select(&"area_07"), "future reserved destination")
	assert_eq(picker.select(&"area_02"), WorldSelectionService.Result.OK)

	state = _abbey(catalog, false)
	picker = WorldSelectionService.new(catalog, state)
	picker.set_character_progress(50, AttributeAllocation.RANK_1)
	assert_false(picker.can_select(RUST), "level alone is insufficient")
	assert_true(state.record_boss_clear(&"area_05", 21, catalog))
	picker.set_character_level(50)
	assert_eq(picker.select(RUST), WorldSelectionService.Result.OK, "Abbess cleared after level")
	assert_eq(picker.start(1, 49), WorldSelectionService.Result.LEVEL_GATE)
	assert_eq(picker.start(1, 50), WorldSelectionService.Result.OK)


func test_old_five_area_v4_with_cleared_abbey_expands_without_touching_primary() -> void:
	var profile := _populated()
	var row: Dictionary = profile["characters"]["char_1"]
	var catalog := AreaCatalog.live()
	var state := _abbey(catalog, true)
	row["world_progress"] = state.wire_snapshot(catalog)
	row["class_id"] = "warrior"
	row["rank_id"] = "rank_1"
	row["level"] = 50
	row["exp"] = 0
	var points := AttributeAllocation.earned_for(50, AttributeAllocation.RANK_1)
	var spent := 0
	for value: int in row["attribute_allocations"].values():
		spent += value
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points - spent
	row["skill_points"] = SkillPointLedger.earned_for(50, AttributeAllocation.RANK_1, ["area_04", "area_05"])
	var expected := profile.duplicate(true)
	profile["save_version"] = 4

	profile.erase("offline_clock")
	for owner_row: Dictionary in profile.characters.values():
		owner_row.erase("economy")
		owner_row.erase("offline")
		owner_row.erase("rift")
	for record: Dictionary in profile["item_instances"].values():
		for key: String in V101ItemWireCodec.GEAR_FIELDS:
			record.erase(key)
	for character: Dictionary in profile["characters"].values():
		character["world_progress"]["areas"].erase("area_06")
		character.erase("known_capstones")
		character["world_progress"]["areas"].erase("area_07")
		character["world_progress"]["areas"].erase("area_08")
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	var store := _store()
	var loaded := store.load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if not loaded.has_profile():
		return
	var actual: Dictionary = loaded.snapshot.duplicate_data()
	assert_eq(actual, expected, "only the pristine trailing row is materialized")
	assert_eq(_read("profile.json"), bytes, "reading an older save never rewrites it")
	assert_true(store.save_snapshot(loaded.snapshot).succeeded())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), expected)
	var restored := WorldProgressionState.from_wire_snapshot(actual["characters"]["char_1"]["world_progress"], catalog)
	assert_false(restored.contains(RUST), "migration does not grant access or rewrite existing proof")
	assert_true(restored.unlock_eligible(catalog, 50, AttributeAllocation.RANK_1), "the actual gate can open afterwards")
	assert_true(restored.contains(RUST))


func test_rust_rejects_progress_without_unlock_missing_unlocked_row_holes_and_future() -> void:
	var catalog := AreaCatalog.live()
	var state := _abbey(catalog, true)
	state.unlock_eligible(catalog, 50, AttributeAllocation.RANK_1)
	assert_true(state.contains(RUST))
	assert_false(state.rank_gates_met(catalog, 49, AttributeAllocation.RANK_1))
	assert_false(state.rank_gates_met(catalog, 50, AttributeAllocation.BASE))
	var wire := state.wire_snapshot(catalog)
	wire["areas"].erase("area_06")
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "missing unlocked Rust row")
	wire = WorldProgressionState.initial_wire()
	wire["areas"].erase("area_05")
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "hole before newer Rust row")
	wire = WorldProgressionState.initial_wire()
	wire["areas"]["area_06"]["next_wave"] = 2
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "ghost Rust progression")
	for future: String in ["area_09", "area_10"]:
		wire = WorldProgressionState.initial_wire()
		wire["areas"][future] = LOCKED.duplicate(true)
		assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "reserved area row forbidden")
	var profile := _populated()
	profile["characters"]["char_1"]["world_progress"] = wire
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	assert_false(_store().load_snapshot().has_profile())
	var originals: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(func(file: String) -> String: return _read(file))
	assert_has(originals, bytes, "rejected record preserved for recovery")
