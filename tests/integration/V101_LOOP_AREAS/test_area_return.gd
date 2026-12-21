extends GutTest

func test_prior_areas_remain_selectable_and_farm_uses_area_clear() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	state.record_boss_clear(&"area_01", 30, catalog)
	state.unlock_eligible(catalog, 10)
	service.set_character_level(10)
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)
	assert_eq(service.start_farm(1, true, 10), WorldSelectionService.Result.LOCKED_AREA)
	state.record_boss_clear(&"area_02", 21, catalog)
	assert_eq(service.start_farm(2, false, 10), WorldSelectionService.Result.OK)
	service.stop_or_leave()
	assert_eq(service.select(&"area_01"), WorldSelectionService.Result.OK)
	assert_eq(service.start_farm(3, false, 10), WorldSelectionService.Result.OK)

func test_area_specific_conquest_transitions_to_area_specific_farm_wave() -> void:
	var run := ConquestRun.new()
	run.begin(1, 1, 21, 15, &"area_02", &"char_1", 1)
	for wave_index in range(1, 22):
		run.step(true, 0, 0, wave_index == 21)
		if wave_index < 21:
			for _i in WaveFixture.INTERMISSION_TICKS:
				run.step(true, 0, 0, false)
	for _i in WaveFixture.FARM_INTERMISSION_TICKS:
		run.step(true, 0, 0, false)
	assert_true(run.farm)
	assert_eq(run.wave, 15, "A02 farm is wave 15")
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1)
	for _i in WaveFixture.FARM_INTERMISSION_TICKS - 1:
		run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1, "farm cycle remains pending at +179 ticks")
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 2, "A02 farm repeats use the 180-tick intermission")
	var direct := ConquestRun.new()
	direct.begin_farm(2, 15, 21)
	assert_eq(direct.wave, 15)

func test_distinct_boss_clears_increment_once_and_stale_retry_is_rejected() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	state.areas[&"area_01"]["next_wave"] = 30
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	run.fail(&"before_boss")
	var stale := ConquestEvent.new()
	stale.type = ConquestEvent.CONQUEST_COMPLETED
	stale.attempt_id = 1
	stale.wave = 30
	stale.cycle = 0
	stale.identity = &"conquest_completed|a1|w30"
	stale.area_id = &"area_01"
	stale.character_id = &"char_1"
	stale.session_generation = 1
	assert_eq(service.consume_conquest_completed(stale), WorldSelectionService.Result.INVALID_COMPLETION)
	assert_eq(service.retry_bound_run(1, 2).size(), 0, "retry must advance both IDs")
	var retry_events := service.retry_bound_run(2, 2)
	assert_eq(retry_events.size(), 1)
	assert_eq(retry_events[0].type, ConquestEvent.WAVE_STARTED)
	assert_eq(retry_events[0].attempt_id, 2)
	assert_eq(retry_events[0].session_generation, 2)
	assert_eq(service.retry_bound_run(2, 3).size(), 0, "invalid retry leaves the bound run unchanged")
	var events := run.step(true, 0, 0, true)
	var first: ConquestEvent = events[1]
	assert_eq(first.session_generation, 2)
	assert_eq(service.consume_conquest_completed(first), WorldSelectionService.Result.OK)
	assert_eq(service.consume_conquest_completed(first), WorldSelectionService.Result.OK)
	assert_eq(int(state.area_progress(&"area_01")["boss_clears"]), 1)
	service.stop_or_leave()
	assert_eq(service.start(3, 1), WorldSelectionService.Result.OK)
	var rematch_run := ConquestRun.new()
	assert_gt(service.configure_run(rematch_run, &"char_1", 1).size(), 0)
	var rematch_events := rematch_run.step(true, 0, 0, true)
	assert_eq(service.consume_conquest_completed(rematch_events[1]), WorldSelectionService.Result.OK)
	assert_eq(int(state.area_progress(&"area_01")["boss_clears"]), 2)

func test_cleared_frontier_routes_area_catalog_start_to_boss() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.areas[&"area_01"] = {"next_wave": 15, "cleared": true, "boss_clears": 1}
	state.foundation_complete = true
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(4, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_gt(service.configure_run(run, &"char_1", 1).size(), 0)
	assert_eq(run.wave, 30)
	var events := run.step(true, 0, 0, true)
	assert_eq(service.consume_conquest_completed(events[1]), WorldSelectionService.Result.OK)

func test_direct_farm_uses_configured_area_wave() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	state.record_boss_clear(&"area_01", 30, catalog)
	var service := WorldSelectionService.new(catalog, state)
	service.set_character_level(10)
	assert_eq(service.start_farm(2, false, 10), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	var direct_events := service.configure_run(run, &"char_1", 2)
	assert_eq(direct_events.size(), 1)
	assert_eq(direct_events[0].type, ConquestEvent.WAVE_STARTED)
	assert_eq(direct_events[0].wave, 20)
	assert_true(run.farm)
	assert_eq(run.wave, 20)

func test_plain_catalog_direct_farm_repeats_after_120_ticks() -> void:
	var catalog := WorldCatalog.mvp_fixture()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start_farm(1, true, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	var started := service.configure_run(run)
	assert_eq(started.size(), 1)
	assert_eq(run.area_id, &"")
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1)
	for _i in WaveFixture.INTERMISSION_TICKS - 1:
		run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1, "legacy Farm repeat remains pending at +119 ticks")
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 2, "legacy Farm repeats use the 120-tick intermission")

func test_plain_catalog_boss_to_farm_keeps_180_then_repeats_at_120() -> void:
	var catalog := WorldCatalog.mvp_fixture()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 1), WorldSelectionService.Result.OK)
	var run := ConquestRun.new()
	assert_eq(service.configure_run(run).size(), 1)
	for current_wave in range(1, WaveFixture.FINAL_WAVE + 1):
		var events := run.step(true, 0, 0, current_wave == WaveFixture.FINAL_WAVE)
		for event: ConquestEvent in events:
			if event.type == ConquestEvent.CONQUEST_COMPLETED:
				assert_eq(service.consume_conquest_completed(event), WorldSelectionService.Result.OK)
		if current_wave < WaveFixture.FINAL_WAVE:
			for _i in WaveFixture.INTERMISSION_TICKS:
				run.step(true, 0, 0, false)
	assert_false(run.farm)
	assert_eq(run.cycle, 0)
	for _i in WaveFixture.FARM_INTERMISSION_TICKS - 1:
		run.step(true, 0, 0, false)
	assert_false(run.farm, "first boss-to-Farm transition remains pending at +179 ticks")
	run.step(true, 0, 0, false)
	assert_true(run.farm)
	assert_eq(run.cycle, 1)
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1)
	for _i in WaveFixture.INTERMISSION_TICKS - 1:
		run.step(true, 0, 0, false)
	assert_eq(run.cycle, 1, "legacy Farm repeat remains pending at +119 ticks")
	run.step(true, 0, 0, false)
	assert_eq(run.cycle, 2, "legacy post-boss Farm repeats use the 120-tick intermission")
