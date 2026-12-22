extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Review round 1: streak and hint across Director farms, failed saves around RETURN TO MENU and
## advances, AreaCatalog gates, post-boss RETRY and cadence determinism (LOOP_SYSTEMS 1.9.2).

const ViewModel = preload("res://game/presentation/hud/loop_view_model.gd")
const HINT_TEXT := "Auto farm  ·  get stronger, then push on"


func _strip(game: MvpGame) -> String:
	return String(ViewModel.status(game.get_read_model())["text"])


func _fail_write(game: MvpGame, index: int) -> Array[int]:
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(stage: String) -> bool:
		if stage != "after_temp_verify":
			return false
		writes[0] += 1
		return writes[0] == index
	return writes


func _limit_zero(row: Dictionary) -> void:
	row["loop"]["director"]["settings"]["retry_limit"] = 0


## Area 01 cleared, Area 02 (data-joined) selected and started as a conquest.
func _second_area_conquest(limit: int) -> MvpGame:
	var game := _fresh(_two_areas(), 30, func(row: Dictionary):
		_area_01_cleared(row)
		row["loop"]["director"]["settings"]["retry_limit"] = limit)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_eq(game.selected_area_id, &"area_02")
	return game


func test_fallback_farm_keeps_the_streak_and_shows_the_hint() -> void:
	if not _guard():
		return
	var game := _second_area_conquest(0)
	_die(game)
	_wait_countdown(game)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(_stored_record(game)["death_streak"], 1)
	assert_eq(_strip(game), HINT_TEXT)


func test_farm_demotion_keeps_the_streak_and_shows_the_hint() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _both_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	for death: int in 3:
		assert_eq(game.selected_area_id, &"area_02")
		_die(game)
		_wait_countdown(game)
		game.advance_loop(0.0)
		assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.selected_area_id, &"area_01", "T13")
	assert_eq(_stored_record(game)["death_streak"], 3)
	assert_eq(_strip(game), HINT_TEXT)


func test_menu_during_countdown_keeps_the_streak_until_a_manual_conquest_start() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	_die(game)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_stored_record(game)["death_streak"], 1)
	_start(game)
	assert_eq(game.loop.state.death_streak, 0)
	assert_eq(String(game.loop.state.hint_id), "")
	assert_eq(_stored_record(game)["death_streak"], 0)
	# The bare "Auto run" chip is hidden in a plain conquest (screen polish, round 4).
	assert_false(ViewModel.status(game.get_read_model())["visible"])


func test_exhausted_retries_without_a_farm_explain_the_defeat_screen() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _limit_zero)
	_start(game)
	_die(game)
	assert_eq(_mode(game), MODE.IDLE_MENU)
	assert_eq(_strip(game), "Get stronger, then push on")


func test_failed_return_to_menu_keeps_the_countdown() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	_die(game)
	_fail_write(game, 1)
	assert_false(game.return_to_menu().accepted)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(_mode(game), MODE.RETRY_COUNTDOWN)
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_failed_return_to_menu_keeps_a_held_command() -> void:
	if not _guard():
		return
	var game := _second_area_conquest(0)
	_die(game)
	_fail_write(game, 2)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_false(game.loop._command.is_empty(), "Held after the failed reservation.")
	_fail_write(game, 1)
	assert_false(game.return_to_menu().accepted)
	assert_false(game.loop._command.is_empty())
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.selected_area_id, &"area_01")


## Write 1 is the loop_advance checkpoint; 2 and 3 are the reservation's primary and backup.
func test_failed_reservation_after_death_never_reaches_the_menu(write: int = use_parameters([2, 3])) -> void:
	if not _guard():
		return
	var game := _second_area_conquest(0)
	_die(game)
	var writes := _fail_write(game, write)
	game.advance_loop(0.0)
	assert_gte(writes[0], write)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_string_contains(game.last_message, "Save failed")
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.selected_area_id, &"area_01")
	assert_true(game.director.run.farm)
	assert_eq(game._v101.selected_attempt_counter(), game.session.attempt_id())


func test_failed_reservation_on_an_advance_stays_in_the_farm(write: int = use_parameters([2, 3])) -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _boss_next)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.ADVANCE_BANNER))
	assert_true(game.loop_go(game.get_read_model()["loop"]["scope"]).accepted)
	for index: int in 6000:
		_kill_enemies(game)
		game.step()
		if not game.loop._command.is_empty():
			break
		game.advance_loop(0.0)
	assert_eq(game.loop._command.get("kind"), &"conquest")
	var attempt := game.session.attempt_id()
	_fail_write(game, write)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.session.attempt_id(), attempt, "The farm run was not torn down.")
	assert_eq(game._v101.selected_attempt_counter(), attempt)
	# Still the farm run: GO stays requested, so the banner state survives the rollback.
	assert_has([MODE.FARM, MODE.ADVANCE_BANNER], _mode(game))
	assert_true(game.director.run.farm)
	assert_eq(game.selected_area_id, &"area_01")
	_events.clear()
	assert_true(_win_until(game, func() -> bool: return _count_events("enemy_reward") > 0))
	assert_false(game.last_message.begins_with("Reward rejected"))
	assert_true(_win_until(game, func() -> bool: return game.selected_area_id == &"area_02"), "Asked again.")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_steps_without_loop_input_do_not_copy_the_profile() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _boss_next)
	_start(game)
	for index: int in 3:
		game.step()
	var reads := game.loop.profile_reads
	for index: int in 30:
		game.step()
	assert_eq(game.loop.profile_reads, reads)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.ADVANCE_BANNER))
	game.step()
	reads = game.loop.profile_reads
	var revision := game._v101.revision()
	for index: int in 30:
		game.step()
	if game._v101.revision() == revision:
		assert_eq(game.loop.profile_reads, reads)


func test_area_catalog_gate_waits_for_the_level_and_binds_the_planned_area() -> void:
	if not _guard():
		return
	var catalog := AreaCatalog.production()
	var gate: int = catalog.find(&"area_02").unlock_min_level
	var edit := func(row: Dictionary):
		_area_01_cleared(row)
		row["world_progress"]["area_unlocks"] = ["area_01"]
	var low := _fresh(catalog, gate - 1, edit)
	_start(low)
	assert_false(low.get_read_model()["loop"]["go_available"])
	assert_false(low.select_area(&"area_02").accepted)
	_close(low)
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	var game := _fresh(AreaCatalog.production(), gate, edit)
	var bound: Array[StringName] = []
	game.run_area_binder = func(_director: ConquestDirector, area: StringName): bound.append(area)
	_start(game)
	assert_eq(bound, [&"area_01"] as Array[StringName])
	assert_true(game.director.run.farm)
	assert_true(game.loop_go(game.get_read_model()["loop"]["scope"]).accepted)
	assert_true(_win_until(game, func() -> bool: return game.selected_area_id == &"area_02"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(bound.back(), &"area_02")
	assert_eq(game._world_selection.active_area_id, &"area_02")


func test_manual_retry_after_the_boss_kill_farms() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _boss_next)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM))
	assert_false(game.director.run.farm)
	_die(game)
	assert_true(game.retry().accepted)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.director.run.farm)
	assert_eq(_mode(game), MODE.FARM)


## A boss kill, the farm, one death and its countdown, driven by the real clock.
func _transition_log(scale: int, frame: float) -> Array:
	var game := _fresh(null, 30, func(row: Dictionary):
		_boss_next(row)
		row["run_seed"] = 20261223)
	var log: Array = []
	var record := func(event: Dictionary):
		if String(event.get("type", "")).begins_with("loop_"):
			log.append([event["type"], String(event.get("from", "")), String(event.get("to", "")),
				String(event.get("reason", "")), game.director.run.wave, game.director.run.cycle])
	game.event_published.connect(record)
	_start(game)
	assert_true(game.set_time_scale(scale).accepted)
	var died: Array[bool] = [false]
	var script_step := func(_result: StepResult):
		if not game.director.run.farm and _mode(game) != MODE.RETRY_COUNTDOWN:
			_kill_enemies(game)
		elif game.director.run.farm and game.director.run.cycle < 2:
			_kill_enemies(game)
		elif game.director.run.farm and not died[0]:
			died[0] = true
			_strike(game, ActorRef.create(game._player.generation, 999999), game._player)
	game.session.stepped.connect(script_step)
	var first := game.session.attempt_id()
	var restarted := func() -> bool:
		return game.session.attempt_id() != first and game.app_state == MvpGame.AppState.RUNNING
	for index: int in 40000:
		if restarted.call():
			break
		game.clock().advance_frame(frame)
		game.advance_loop(frame)
	assert_true(restarted.call(), "%dx" % scale)
	# The lambdas capture the game they are connected to; unhook them or it never frees.
	game.event_published.disconnect(record)
	game.session.stepped.disconnect(script_step)
	_close(game)
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	return log


func test_transition_log_is_identical_at_1x_and_4x_and_across_cadences() -> void:
	if not _guard():
		return
	var base := _transition_log(1, 1.0 / 60.0)
	assert_gt(base.size(), 2)
	assert_eq(_transition_log(4, 1.0 / 60.0), base)
	assert_eq(_transition_log(4, 1.0 / 20.0), base)
