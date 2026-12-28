extends "res://tests/integration/V101_LOOP_SAVE/loop_save_case.gd"

const CINDER: StringName = &"area_04"
const LOCKED_ROW := {"next_wave": 1, "cleared": false, "boss_clears": 0}


func _foundation(catalog: AreaCatalog, clear_quarry: bool) -> WorldProgressionState:
	var state := WorldProgressionState.initial()
	state.ensure_catalog(catalog)
	assert_true(state.record_boss_clear(&"area_01", 30, catalog))
	state.unlock_eligible(catalog, 30)
	assert_true(state.record_boss_clear(&"area_02", 21, catalog))
	state.unlock_eligible(catalog, 30)
	if clear_quarry:
		assert_true(state.record_boss_clear(&"area_03", 21, catalog))
	return state


func test_rank_level_and_previous_boss_gate_independently() -> void:
	var catalog := AreaCatalog.live()
	var state := _foundation(catalog, true)
	var service := WorldSelectionService.new(catalog, state)
	service.set_character_progress(30, AttributeAllocation.BASE)
	assert_eq(service.select(CINDER), WorldSelectionService.Result.LOCKED_AREA, "Base with cleared Quarry")
	service.set_character_progress(29, AttributeAllocation.RANK_1)
	assert_eq(service.select(CINDER), WorldSelectionService.Result.LOCKED_AREA, "Rank I below Lv.30")
	service.set_character_level(30)
	assert_eq(service.select(CINDER), WorldSelectionService.Result.OK, "level gained after the clear")
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK, "earlier areas stay selectable")
	assert_eq(service.select(&"area_05"), WorldSelectionService.Result.LOCKED_AREA)

	state = _foundation(catalog, false)
	service = WorldSelectionService.new(catalog, state)
	service.set_character_progress(30, AttributeAllocation.RANK_1)
	assert_eq(service.select(CINDER), WorldSelectionService.Result.LOCKED_AREA, "Lv.30 without Quarry")
	assert_true(state.record_boss_clear(&"area_03", 21, catalog))
	service.set_character_level(30)
	assert_eq(service.select(CINDER), WorldSelectionService.Result.OK, "Quarry cleared after Lv.30")


func test_old_three_area_v4_loads_without_rewriting_primary_and_round_trips() -> void:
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
		row["world_progress"]["areas"].erase("area_04")
		row["world_progress"]["areas"].erase("area_05")
		row["world_progress"]["areas"].erase("area_06")
		row.erase("known_capstones")
		row["world_progress"]["areas"].erase("area_07")
		row["world_progress"]["areas"].erase("area_08")
	var old_text := JSON.stringify(profile)
	_write("profile.json", old_text)
	var store := _store()
	var loaded := store.load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	var restored: Dictionary = loaded.snapshot.duplicate_data()
	assert_eq(restored, expected)
	assert_eq(_read("profile.json"), old_text)
	var saved := store.save_snapshot(SaveSnapshot.create(restored))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	assert_eq(_store().load_snapshot().snapshot.duplicate_data(), expected)


func test_codec_rejects_rank_skip_missing_unlocked_row_and_future_progress() -> void:
	var catalog := AreaCatalog.live()
	var profile := _populated()
	var row: Dictionary = profile["characters"]["char_1"]
	row["level"] = 30
	row["exp"] = 0
	row["earned_attribute_points"] = 145
	var spent := 0
	for points: int in row["attribute_allocations"].values():
		spent += points
	row["unspent_attribute_points"] = 145 - spent
	var state := _foundation(catalog, true)
	row["world_progress"] = state.wire_snapshot(catalog)
	var control := V101ProfileSaveCodec.validate(profile, _catalog())
	assert_true(control.is_valid(), control.summary())
	state.unlock_eligible(catalog, 30, AttributeAllocation.RANK_1)
	row["world_progress"] = state.wire_snapshot(catalog)
	var bytes := JSON.stringify(profile)
	_write("profile.json", bytes)
	var loaded := _store().load_snapshot()
	assert_false(loaded.has_profile(), "Base cannot hold Cinder unlock proof")
	var originals: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(func(file: String) -> String: return _read(file))
	assert_has(originals, bytes, "original record preserved")

	var wire := state.wire_snapshot(catalog)
	wire["areas"].erase("area_04")
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "unlock with a missing Cinder row")
	wire = state.wire_snapshot(catalog)
	wire["areas"]["area_09"] = LOCKED_ROW.duplicate()
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "reserved map in save")
	wire = state.wire_snapshot(catalog)
	wire["areas"]["area_04"]["next_wave"] = 22
	assert_null(WorldProgressionState.from_wire_snapshot(wire, catalog), "beyond final encounter")


func test_bounty_draws_offer_real_cinder_roster_and_only_cleared_boss() -> void:
	var catalog := AreaCatalog.live()
	var state := _foundation(catalog, true)
	var profile := _populated()
	var row: Dictionary = profile["characters"]["char_1"]
	row["world_progress"] = state.wire_snapshot(catalog)
	assert_eq(BountyService.facts(row, &"sword")["areas"].back()["id"], "area_03")
	state.unlock_eligible(catalog, 30, AttributeAllocation.RANK_1)
	row["rank_id"] = "rank_1"
	row["level"] = 30
	row["world_progress"] = state.wire_snapshot(catalog)
	var facts := BountyService.facts(row, &"sword")
	var area: Dictionary = facts["areas"].back()
	assert_eq(area["id"], "area_04")
	assert_has(area["roster"], "cinder_bomber")
	assert_has(area["roster"], "ash_caller")
	assert_does_not_have(area["roster"], "splitter_child")
	assert_does_not_have(area["roster"], "coal_warden")
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	assert_eq(BountyCatalog.offer("newcomer", area, facts, rng)["params"], {"archetype": "splitter"})
	assert_eq(BountyCatalog.offer("boss_slayer", area, facts, rng), {})
	assert_false(state.record_boss_clear(CINDER, 10, catalog))
	assert_true(state.record_boss_clear(CINDER, 21, catalog))
	row["world_progress"] = state.wire_snapshot(catalog)
	facts = BountyService.facts(row, &"sword")
	area = facts["areas"].back()
	var offer := BountyCatalog.offer("boss_slayer", area, facts, rng)
	assert_eq(offer["target"], 1)
	assert_eq(BountyService.description({"area": "area_04", "params": offer["params"],
		"target": offer["target"], "template": "boss_slayer"}), "Defeat Ember Khan")
