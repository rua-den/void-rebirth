extends GutTest

func test_area_snapshot_is_detached_and_round_trips() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.ensure_catalog(catalog)
	state.record_boss_clear(&"area_01", 30, catalog)
	state.unlock_eligible(catalog, 10)
	var wire := state.wire_snapshot(catalog)
	var restored := WorldProgressionState.from_wire_snapshot(JSON.parse_string(JSON.stringify(wire)), catalog)
	assert_not_null(restored)
	assert_eq(restored.wire_snapshot(catalog), wire)
	wire["areas"]["area_01"]["boss_clears"] = 99
	assert_eq(int(restored.area_progress(&"area_01")["boss_clears"]), 1)

func test_invalid_wire_snapshot_is_rejected_without_mutation() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.ensure_catalog(catalog)
	var before := state.wire_snapshot(catalog)
	var invalid := before.duplicate(true)
	invalid["areas"]["area_02"].erase("cleared")
	assert_null(WorldProgressionState.from_wire_snapshot(invalid, catalog))
	assert_eq(state.wire_snapshot(catalog), before)

func test_service_records_ordered_ordinary_wave_progress() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(4, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	var events := run.step(true, 0, 0, false)
	assert_eq(service.consume_wave_completed(events[0]), WorldSelectionService.Result.OK)
	assert_eq(int(state.area_progress(&"area_01")["next_wave"]), 2)

func test_legacy_adapter_validates_ids_before_canonicalizing_and_preserves_frontier() -> void:
	var catalog := AreaCatalog.production()
	for frontier in [1, 15, 30]:
		var snapshot := {"next_wave": frontier, "conquest_complete": true,
				"area_unlocks": ["area_02", "area_01"]}
		var restored := WorldProgressionState.from_legacy_snapshot(snapshot, catalog)
		assert_not_null(restored)
		assert_eq(int(restored.area_progress(&"area_01")["next_wave"]), frontier)
	assert_null(WorldProgressionState.from_legacy_snapshot({"next_wave": 1, "conquest_complete": true,
				"area_unlocks": ["area_02"]}, catalog))
	assert_null(WorldProgressionState.from_legacy_snapshot({"next_wave": 1, "conquest_complete": false,
				"area_unlocks": ["area_01", "area_01"]}, catalog))
	assert_null(WorldProgressionState.from_legacy_snapshot({"next_wave": 15, "conquest_complete": true,
				"area_unlocks": ["area_01", "area_02"]}, WorldCatalog.mvp_fixture()))
	assert_null(WorldProgressionState.from_legacy_snapshot({"next_wave": 0, "conquest_complete": false,
				"area_unlocks": ["area_01"]}, catalog))
	assert_null(WorldProgressionState.from_legacy_snapshot({"next_wave": 31, "conquest_complete": false,
				"area_unlocks": ["area_01"]}, catalog))

func test_locked_and_reserved_progress_writes_fail_closed() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	assert_false(state.record_wave_completed(&"area_02", 1, catalog))
	assert_false(state.record_boss_clear(&"area_02", 21, catalog))
	assert_false(state.record_wave_completed(&"area_04", 1, catalog))
	var before := state.wire_snapshot(catalog)
	var partial := before.duplicate(true)
	partial["areas"]["area_01"].erase("cleared")
	assert_false(state.restore_wire_snapshot(partial, catalog))
	assert_eq(state.wire_snapshot(catalog), before)

func test_json_mid_area_resume_keeps_frontier_and_owner_scope() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.record_boss_clear(&"area_01", 30, catalog)
	state.unlock_eligible(catalog, 10)
	state.ensure_catalog(catalog)
	state.areas[&"area_02"]["next_wave"] = 20
	var reopened := WorldProgressionState.from_wire_snapshot(JSON.parse_string(JSON.stringify(state.wire_snapshot(catalog))), catalog)
	assert_not_null(reopened)
	var service := WorldSelectionService.new(catalog, reopened)
	service.set_character_level(10)
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)
	assert_eq(service.start(9, 10), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_2", 4).size(), 0)
	assert_eq(run.wave, 20)

func test_legacy_world_catalog_reversed_unlocks_survive_restore() -> void:
	var catalog := WorldCatalog.mvp_fixture()
	var restored := WorldProgressionState.from_snapshot([&"area_02", &"area_01"], catalog)
	assert_not_null(restored)
	assert_eq(restored.snapshot(), [&"area_01", &"area_02"])

func test_plain_catalog_populated_unplayable_area_does_not_require_progression_row() -> void:
	var catalog := WorldCatalog.mvp_fixture()
	catalog.find(&"area_02").populated = true
	var progression := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, progression)
	assert_true(catalog.validate().is_valid())
	assert_true(progression.validate(catalog).is_valid())
	assert_true(service.is_valid())

func test_area_catalog_still_requires_every_populated_progression_row() -> void:
	var catalog := AreaCatalog.production()
	var progression := WorldProgressionState.initial()
	progression.ensure_catalog(catalog)
	assert_true(progression.validate(catalog).is_valid())
	progression.areas.erase(&"area_02")
	assert_false(progression.validate(catalog).is_valid())

func test_boss_clear_counter_rejects_unsafe_and_overflow_without_mutation() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.areas[&"area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 9007199254740991}
	state.foundation_complete = true
	var before := state.wire_snapshot(catalog)
	assert_false(state.record_boss_clear(&"area_01", 30, catalog))
	assert_eq(state.wire_snapshot(catalog), before)
	var unsafe := before.duplicate(true)
	unsafe["areas"]["area_01"]["boss_clears"] = 9223372036854775807
	assert_null(WorldProgressionState.from_wire_snapshot(unsafe, catalog))
	var safe := before.duplicate(true)
	safe["areas"]["area_01"]["boss_clears"] = 9007199254740990
	var restored := WorldProgressionState.from_wire_snapshot(safe, catalog)
	assert_not_null(restored)
	assert_eq(int(restored.area_progress(&"area_01")["boss_clears"]), 9007199254740990)
