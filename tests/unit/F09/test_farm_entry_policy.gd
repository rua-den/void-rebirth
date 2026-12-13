extends GutTest


func test_menu_farm_entry_requires_playable_conquered_area() -> void:
	assert_eq(FarmEntryPolicy.can_start_from_menu(&"area_01", true, false), FarmEntryPolicy.Result.NOT_CONQUERED)
	assert_eq(FarmEntryPolicy.can_start_from_menu(&"area_01", true, true), FarmEntryPolicy.Result.OK)
	assert_eq(FarmEntryPolicy.can_start_from_menu(&"area_02", false, true), FarmEntryPolicy.Result.AREA_NOT_PLAYABLE)


func test_farm_is_owned_by_conquest_run_and_never_auto_escalates() -> void:
	var run := ConquestRun.new()
	run.begin(1, 30, 30)
	var completed: Array[ConquestEvent] = run.step(true, 0, 0, true)
	assert_eq(completed[1].type, ConquestEvent.CONQUEST_COMPLETED)
	assert_true(run.conquered())
	for _i: int in WaveFixture.FARM_INTERMISSION_TICKS:
		run.step(true, 0, 0, false)
	assert_true(run.farm)
	assert_eq([run.wave, run.cycle], [WaveFixture.FARM_WAVE, 1])
	assert_eq(FarmEntryPolicy.validate_active_run(run, &"area_01", true), FarmEntryPolicy.Result.OK)
	assert_eq(ArenaDefinition.fixture().enemy_cap, 10, "existing spawn service owns the active enemy bound")


func test_farm_cycles_reuse_authored_composition_but_have_distinct_spawn_ids() -> void:
	var first_rng := RandomNumberGenerator.new()
	first_rng.seed = 2401
	var second_rng := RandomNumberGenerator.new()
	second_rng.seed = 2401
	var first: Array[WaveEntry] = WaveSchedule.build_ordinary(WaveFixture.FARM_WAVE, 1, first_rng)
	var second: Array[WaveEntry] = WaveSchedule.build_ordinary(WaveFixture.FARM_WAVE, 2, second_rng)
	assert_eq(first.size(), second.size())
	for i: int in first.size():
		assert_eq(first[i].profile_id, second[i].profile_id, "same authored schedule and seed")
		assert_ne(first[i].spawn_id, second[i].spawn_id, "cycle index prevents old spawn identity reuse")
	assert_eq(WaveFixture.FARM_INTERMISSION_TICKS, 180)


func test_farm_death_retry_restarts_same_cycle_in_existing_run_state_machine() -> void:
	var run := ConquestRun.new()
	run.begin(1, 1, 1)
	run.step(true, 0, 0, true)
	for _i: int in WaveFixture.FARM_INTERMISSION_TICKS:
		run.step(true, 0, 0, false)
	run.step(true, 0, 0, false)
	for _i: int in WaveFixture.INTERMISSION_TICKS:
		run.step(true, 0, 0, false)
	assert_eq([run.wave, run.cycle, run.farm], [WaveFixture.FARM_WAVE, 2, true])
	run.step(false, 0, 0, false)
	assert_eq(run.retry(2).size(), 1)
	assert_eq([run.wave, run.cycle, run.farm, run.attempt_id], [WaveFixture.FARM_WAVE, 2, true, 2])
