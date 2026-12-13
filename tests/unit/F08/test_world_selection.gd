extends GutTest


func _service() -> WorldSelectionService:
	var catalog := WorldCatalog.mvp_fixture()
	assert_true(catalog.configure())
	return WorldSelectionService.new(catalog, WorldProgressionState.initial())


func test_placeholder_is_visible_unlocked_but_cannot_select_or_start() -> void:
	var service := _service()
	assert_true(service.can_display(&"area_02"))
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.LOCKED_AREA)
	service.progression.unlock(&"area_02", service.catalog)
	assert_true(service.can_display(&"area_02"))
	assert_false(service.can_select(&"area_02"))
	assert_eq(service.select(&"area_02"), WorldSelectionService.Result.UNPLAYABLE_AREA)
	assert_eq(service.selected_area_id, &"area_01")


func test_conquest_unlock_is_current_attempt_idempotent_and_does_not_select() -> void:
	var service := _service()
	assert_eq(service.start(7), WorldSelectionService.Result.OK)
	var event := ConquestEvent.new()
	event.type = ConquestEvent.CONQUEST_COMPLETED
	event.attempt_id = 7
	event.wave = WaveFixture.FINAL_WAVE
	event.identity = &"conquest_completed|a7|w30"
	assert_eq(service.consume_conquest_completed(event), WorldSelectionService.Result.OK)
	assert_true(service.progression.contains(&"area_02"))
	assert_eq(service.selected_area_id, &"area_01")
	assert_eq(service.consume_conquest_completed(event), WorldSelectionService.Result.OK)
	assert_eq(service.progression.snapshot(), [&"area_01", &"area_02"])


func test_stale_or_unrelated_completion_and_midrun_selection_are_rejected() -> void:
	var service := _service()
	service.start(2)
	var event := ConquestEvent.new()
	event.type = ConquestEvent.CONQUEST_COMPLETED
	event.attempt_id = 1
	event.wave = WaveFixture.FINAL_WAVE
	event.identity = &"stale"
	assert_eq(service.consume_conquest_completed(event), WorldSelectionService.Result.INVALID_COMPLETION)
	assert_eq(service.select(&"area_01"), WorldSelectionService.Result.NOT_MENU)
	assert_false(service.progression.contains(&"area_02"))


func test_invalid_restore_preserves_existing_valid_unlock_set() -> void:
	var service := _service()
	var before := service.progression.snapshot()
	assert_false(service.progression.restore([&"area_01", &"missing"], service.catalog))
	assert_eq(service.progression.snapshot(), before)
	assert_false(service.progression.restore([&"area_01", &"area_01"], service.catalog))
	assert_eq(service.progression.snapshot(), before)


func test_character_owned_unlock_state_is_required_before_farm_menu_start() -> void:
	var first_character := _service()
	var second_character := _service()
	assert_eq(first_character.start_farm(1, false), WorldSelectionService.Result.LOCKED_AREA)
	assert_eq(first_character.start_farm(1, true), WorldSelectionService.Result.OK)
	assert_eq(first_character.active_run_mode, WorldSelectionService.RunMode.FARM)
	assert_false(second_character.progression.contains(&"area_02"), "each character restores its own unlock ids")
