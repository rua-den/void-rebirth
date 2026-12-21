extends GutTest

func test_boss_and_level_gates_can_arrive_in_either_order() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	_clear(service, run, 30, 1)
	assert_false(state.contains(&"area_02"))
	service.set_character_level(10)
	assert_true(state.contains(&"area_02"))
	service.stop_or_leave()
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)
	assert_eq(service.start(2, 10), WorldSelectionService.Result.OK)
	run = ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	_clear(service, run, 21, 10)
	assert_eq(int(state.area_progress(&"area_02")["boss_clears"]), 1)
	assert_eq(service.consume_conquest_completed(run.completed_event(), 10), WorldSelectionService.Result.OK)
	assert_false(state.contains(&"area_03"))
	service.set_character_level(20)
	assert_true(state.contains(&"area_03"))

func test_level_before_boss_does_not_unlock_area() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	service.set_character_level(10)
	assert_false(state.contains(&"area_02"))
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.LOCKED_AREA)

func test_rejected_start_levels_do_not_mutate_level_unlocks_or_run_state() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	state.record_boss_clear(&"area_01", 30, catalog)
	service.set_character_level(10)
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)
	var unlocked_before := state.snapshot()
	assert_eq(service.start(1, 9), WorldSelectionService.Result.LEVEL_GATE)
	assert_eq(service.character_level, 10)
	assert_eq(state.snapshot(), unlocked_before)
	assert_eq(service.app_state, WorldSelectionService.AppState.MENU)
	assert_eq(service.active_area_id, &"")
	assert_eq(service.start(0, 20), WorldSelectionService.Result.INVALID_COMPLETION)
	assert_eq(service.character_level, 10)
	assert_eq(state.snapshot(), unlocked_before)
	assert_eq(service.app_state, WorldSelectionService.AppState.MENU)

func test_rejected_farm_does_not_mutate_proposed_level_or_unlocks() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	state.record_boss_clear(&"area_01", 30, catalog)
	service.set_character_level(9)
	var unlocked_before := state.snapshot()
	# The farm policy accepts the cleared Area 01, but the invalid attempt must
	# reject before the proposed level can unlock Area 02.
	assert_eq(service.start_farm(0, false, 10), WorldSelectionService.Result.INVALID_COMPLETION)
	assert_eq(service.character_level, 9)
	assert_eq(state.snapshot(), unlocked_before)
	assert_eq(service.app_state, WorldSelectionService.AppState.MENU)
	assert_eq(service.active_area_id, &"")
	assert_eq(service.start_farm(2, false, 10), WorldSelectionService.Result.OK)
	assert_eq(service.character_level, 10)
	assert_true(state.contains(&"area_02"))
	service.stop_or_leave()

func test_successful_start_at_level_ten_unlocks_after_level_nine_clear() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 9), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	_clear(service, run, 30, 9)
	service.stop_or_leave()
	assert_eq(service.start(2, 10), WorldSelectionService.Result.OK)
	assert_eq(service.character_level, 10)
	service.stop_or_leave()
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)

func test_uncleared_farm_rejects_level_ten_without_mutation() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	var unlocked_before := state.snapshot()
	assert_eq(service.start_farm(1, false, 10), WorldSelectionService.Result.LOCKED_AREA)
	assert_eq(service.character_level, 1)
	assert_eq(state.snapshot(), unlocked_before)
	assert_eq(service.app_state, WorldSelectionService.AppState.MENU)

func test_plain_world_catalog_does_not_require_area_one_order_zero() -> void:
	var area := AreaDefinition.create(&"area_01", 10, true, "Legacy Area")
	var catalog := WorldCatalog.create([area])
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_true(service.is_valid())

func test_plain_world_catalog_uses_stock_terminal_wave_for_completion() -> void:
	var catalog := WorldCatalog.mvp_fixture()
	var area := catalog.find(&"area_01")
	area.final_wave = 31
	area.boss_wave = 30
	area.farm_wave = 15
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(7, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_eq(service.configure_run(run, &"char_1", 1)[0].type, ConquestEvent.WAVE_STARTED)
	assert_eq(run.final_wave, WaveFixture.FINAL_WAVE)
	assert_eq(run.farm_wave, WaveFixture.FARM_WAVE)
	for current_wave in range(1, WaveFixture.FINAL_WAVE + 1):
		var events := run.step(true, 0, 0, current_wave == WaveFixture.FINAL_WAVE)
		for event: ConquestEvent in events:
			if event.type == ConquestEvent.CONQUEST_COMPLETED:
				assert_eq(service.consume_conquest_completed(event, 1), WorldSelectionService.Result.OK)
		if current_wave < WaveFixture.FINAL_WAVE:
			for _i in WaveFixture.INTERMISSION_TICKS:
				run.step(true, 0, 0, false)
	assert_true(state.contains(&"area_02"))

	var rejected_state := WorldProgressionState.initial()
	var rejected_service := WorldSelectionService.new(catalog, rejected_state)
	assert_eq(rejected_service.start(8, 1), WorldSelectionService.Result.OK)
	var rejected_run := ConquestRun.new()
	assert_eq(rejected_service.configure_run(rejected_run, &"char_1", 1)[0].type, ConquestEvent.WAVE_STARTED)
	var before := rejected_state.snapshot()
	var spurious := ConquestEvent.new()
	spurious.type = ConquestEvent.CONQUEST_COMPLETED
	spurious.attempt_id = 8
	spurious.wave = 31
	spurious.identity = &"conquest_completed|a8|w31"
	assert_eq(rejected_service.consume_conquest_completed(spurious, 1), WorldSelectionService.Result.INVALID_COMPLETION)
	assert_eq(rejected_state.snapshot(), before)

func test_area_catalog_rejects_mismatched_boss_boundary_before_binding() -> void:
	var catalog := AreaCatalog.production()
	catalog.find(&"area_02").boss_wave = 20
	var state := WorldProgressionState.initial()
	state.record_boss_clear(&"area_01", 30, catalog)
	state.unlock_eligible(catalog, 10)
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.INVALID_CATALOG)
	assert_eq(service.start(1, 10), WorldSelectionService.Result.INVALID_CATALOG)
	assert_eq(service.configure_run(ConquestRun.new(), &"char_1", 1).size(), 0)

func test_area_events_require_exact_bound_owner_generation_and_cycle_zero() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	var started := service.configure_run(run, &"char_1", 7)
	assert_gt(started.size(), 0)
	assert_eq(started[0].type, ConquestEvent.WAVE_STARTED)
	assert_eq(started[0].area_id, &"area_01")
	assert_eq(started[0].character_id, &"char_1")
	assert_eq(started[0].attempt_id, 1)
	assert_eq(started[0].session_generation, 7)
	assert_eq(started[0].wave, 1)
	assert_eq(service.configure_run(run, &"char_1", 7).size(), 0, "same-run rebinding is rejected")
	var event := ConquestEvent.new()
	event.type = ConquestEvent.WAVE_COMPLETED
	event.attempt_id = 1
	event.wave = 1
	event.cycle = 1
	event.identity = &"completed|a1|w1|c1"
	event.area_id = &"area_01"
	event.character_id = &"char_1"
	event.session_generation = 7
	assert_eq(service.consume_wave_completed(event), WorldSelectionService.Result.INVALID_COMPLETION)
	event.cycle = 0
	event.identity = &"completed|a1|w1|c0"
	event.character_id = &"char_2"
	assert_eq(service.consume_wave_completed(event), WorldSelectionService.Result.INVALID_COMPLETION)

func _clear(service: WorldSelectionService, run: ConquestRun, final_wave: int, level: int) -> void:
	for current_wave in range(1, final_wave + 1):
		var events := run.step(true, 0, 0, current_wave == final_wave)
		for event: ConquestEvent in events:
			if event.type == ConquestEvent.WAVE_COMPLETED and event.wave < final_wave:
				assert_eq(service.consume_wave_completed(event), WorldSelectionService.Result.OK)
			elif event.type == ConquestEvent.CONQUEST_COMPLETED:
				assert_eq(service.consume_conquest_completed(event, level), WorldSelectionService.Result.OK)
		if current_wave < final_wave:
			for _i in WaveFixture.INTERMISSION_TICKS:
				run.step(true, 0, 0, false)
