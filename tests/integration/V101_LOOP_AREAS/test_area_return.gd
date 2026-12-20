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
	run.begin(1, 1, 21, 15)
	for wave_index in range(1, 22):
		run.step(true, 0, 0, wave_index == 21)
		if wave_index < 21:
			for _i in WaveFixture.INTERMISSION_TICKS:
				run.step(true, 0, 0, false)
	for _i in WaveFixture.FARM_INTERMISSION_TICKS:
		run.step(true, 0, 0, false)
	assert_true(run.farm)
	assert_eq(run.wave, 15, "A02 farm is wave 15")
	var direct := ConquestRun.new()
	direct.begin_farm(2, 15, 21)
	assert_eq(direct.wave, 15)
