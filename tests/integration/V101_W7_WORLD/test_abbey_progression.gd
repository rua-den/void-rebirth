extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"

const ABBEY: StringName = &"area_05"
const LOCKED := {"next_wave": 1, "cleared": false, "boss_clears": 0}


func _cinder(catalog: AreaCatalog, ember_cleared: bool) -> WorldProgressionState:
	var state := WorldProgressionState.initial()
	state.ensure_catalog(catalog)
	for index: int in range(4):
		var id: StringName = AreaCatalog.AREA_IDS[index]
		state.unlock_eligible(catalog, 40, AttributeAllocation.RANK_1)
		if index < 3 or ember_cleared:
			assert_true(state.record_boss_clear(id, catalog.find(id).boss_wave, catalog), String(id))
	return state


func test_abbey_each_gate_and_both_completion_orders() -> void:
	var catalog := AreaCatalog.live()
	var state := _cinder(catalog, true)
	var picker := WorldSelectionService.new(catalog, state)
	picker.set_character_progress(40, AttributeAllocation.BASE)
	assert_false(picker.can_select(ABBEY), "Rank I required independent of Ember and level")
	assert_false(state.contains(ABBEY))
	picker.set_character_progress(39, AttributeAllocation.RANK_1)
	assert_false(picker.can_select(ABBEY), "one level short")
	picker.set_character_level(40)
	assert_eq(picker.select(ABBEY), WorldSelectionService.Result.OK, "level earned after Ember")
	assert_false(picker.can_select(&"area_06"), "Rust is still gated")
	assert_false(picker.can_select(&"area_07"), "future reserved destination")
	assert_eq(picker.select(&"area_02"), WorldSelectionService.Result.OK)

	state = _cinder(catalog, false)
	picker = WorldSelectionService.new(catalog, state)
	picker.set_character_progress(40, AttributeAllocation.RANK_1)
	assert_false(picker.can_select(ABBEY), "level alone is insufficient")
	assert_true(state.record_boss_clear(&"area_04", 21, catalog))
	picker.set_character_level(40)
	assert_eq(picker.select(ABBEY), WorldSelectionService.Result.OK, "Ember cleared after level")
	assert_eq(picker.start(1, 39), WorldSelectionService.Result.LEVEL_GATE)
	assert_eq(picker.start(1, 40), WorldSelectionService.Result.OK)


func test_old_four_area_v4_expands_without_touching_primary() -> void:
	var profile := _populated()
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
	for row: Dictionary in profile["characters"].values():
		row["world_progress"]["areas"].erase("area_05")
		row["world_progress"]["areas"].erase("area_06")
		row.erase("known_capstones")
		row["world_progress"]["areas"].erase("area_07")
		row["world_progress"]["areas"].erase("area_08")
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	var store := _store()
	var loaded := store.load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	if not loaded.has_profile():
		return
	assert_eq(loaded.snapshot.duplicate_data(), expected)
	assert_eq(_read("profile.json"), bytes, "reading an older save never rewrites it")
	assert_true(store.save_snapshot(loaded.snapshot).succeeded())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), expected)


func test_abbey_rejects_progress_without_unlock_missing_unlocked_row_and_holes() -> void:
	var catalog := AreaCatalog.live()
	var state := _cinder(catalog, true)
	state.unlock_eligible(catalog, 40, AttributeAllocation.RANK_1)
	assert_true(state.contains(ABBEY))
	assert_false(state.rank_gates_met(catalog, 39, AttributeAllocation.RANK_1))
	assert_false(state.rank_gates_met(catalog, 40, AttributeAllocation.BASE))
	var wire := state.wire_snapshot(catalog)
	wire["areas"].erase("area_05")
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "missing unlocked Abbey row")
	wire = WorldProgressionState.initial_wire()
	wire["areas"].erase("area_04")
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "hole before newer Abbey row")
	wire = WorldProgressionState.initial_wire()
	wire["areas"]["area_05"]["next_wave"] = 2
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "ghost Abbey progression")
	wire = WorldProgressionState.initial_wire()
	wire["areas"]["area_09"] = LOCKED.duplicate(true)
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "reserved area row forbidden")
	var profile := _populated()
	profile["characters"]["char_1"]["world_progress"] = wire
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	assert_false(_store().load_snapshot().has_profile())
	var originals: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(func(file: String) -> String: return _read(file))
	assert_has(originals, bytes, "rejected record preserved for recovery")
