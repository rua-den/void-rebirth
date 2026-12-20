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
	assert_true(service.configure_run(ConquestRun.new(), &"char_1", 1))
	var event := ConquestEvent.new()
	event.type = ConquestEvent.WAVE_COMPLETED
	event.attempt_id = 4
	event.wave = 1
	event.cycle = 0
	event.identity = &"completed|a4|w1|c0"
	event.area_id = &"area_01"
	event.character_id = &"char_1"
	event.session_generation = 1
	assert_eq(service.consume_wave_completed(event), WorldSelectionService.Result.OK)
	assert_eq(int(state.area_progress(&"area_01")["next_wave"]), 2)
