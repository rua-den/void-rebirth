extends GutTest

func test_boss_and_level_gates_can_arrive_in_either_order() -> void:
	var catalog := AreaCatalog.production()
	var state := WorldProgressionState.initial()
	var service := WorldSelectionService.new(catalog, state)
	assert_eq(service.start(1, 1), WorldSelectionService.Result.OK)
	var event := ConquestEvent.new()
	event.type = ConquestEvent.CONQUEST_COMPLETED
	event.attempt_id = 1
	event.wave = 30
	event.identity = &"conquest_completed|a1|w30"
	assert_eq(service.consume_conquest_completed(event, 1), WorldSelectionService.Result.OK)
	assert_false(state.contains(&"area_02"))
	service.set_character_level(10)
	assert_true(state.contains(&"area_02"))
	service.stop_or_leave()
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.OK)
	assert_eq(service.start(2, 10), WorldSelectionService.Result.OK)
	event = ConquestEvent.new()
	event.type = ConquestEvent.CONQUEST_COMPLETED
	event.attempt_id = 2
	event.wave = 21
	event.identity = &"conquest_completed|a2|w21"
	assert_eq(service.consume_conquest_completed(event, 10), WorldSelectionService.Result.OK)
	assert_false(state.contains(&"area_03"))
	service.set_character_level(20)
	assert_true(state.contains(&"area_03"))
