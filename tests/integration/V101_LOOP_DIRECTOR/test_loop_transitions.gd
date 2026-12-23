extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## LOOP_SYSTEMS 1.4 transition rows through the real facade, runtime and simulation.

const LoopViewModel = preload("res://game/presentation/hud/loop_view_model.gd")


func test_start_and_wave_clear_keep_running_and_persist() -> void:
	if not _guard():
		return
	var game := _fresh()
	assert_eq(_record(game)["last_state"], "IDLE_MENU")
	_start(game)
	assert_eq(_mode(game), MODE.CONQUEST, "T1")
	assert_eq(_stored_record(game)["last_state"], "CONQUEST", "The attempt reservation carries the start.")
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 3))
	assert_eq(_mode(game), MODE.CONQUEST, "T2")
	assert_eq(game.loop.state.wave, 3)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_terminal_wave_enters_boss_then_farm_and_farm_cycles_continue() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, func(row): row["world_progress"]["areas"]["area_01"]["next_wave"] = 29)
	_start(game)
	assert_eq(_mode(game), MODE.CONQUEST)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.BOSS), "T3")
	assert_eq(game.loop.state.wave, 30)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM), "T4")
	assert_eq(_count_events("loop_advance_banner"), 0, "Area 02 is not playable content.")
	assert_true(game._v101.loop_world()["areas"]["area_01"]["cleared"])
	assert_eq(_record(game)["last_state"], "FARM")
	assert_true(_win_until(game, func() -> bool: return game.director.run.farm and game.loop.state.cycle >= 3), "T11")
	assert_eq(_mode(game), MODE.FARM)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_false(game.get_read_model().loop.go_available)


func test_death_counts_down_and_retries_the_same_wave_then_stops_without_a_cleared_area() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	for retry: int in [1, 2]:
		var attempt := game.session.attempt_id()
		_die(game)
		assert_eq(_mode(game), MODE.RETRY_COUNTDOWN, "T8")
		assert_eq(game.loop.state.death_streak, retry)
		assert_eq(game.loop.state.retry_ticks_left, 180)
		for frame: int in 11:
			game.advance_loop(FRAME)
		assert_eq(game.app_state, MvpGame.AppState.FAILED, "Not before 3 s at 1x.")
		game.advance_loop(FRAME)
		assert_eq(game.app_state, MvpGame.AppState.RUNNING, "T9")
		assert_gt(game.session.attempt_id(), attempt)
		assert_eq(game.director.run.wave, 1)
		assert_eq(_mode(game), MODE.CONQUEST)
	_die(game)
	assert_eq(_mode(game), MODE.IDLE_MENU, "T10 with no cleared area keeps the defeat screen.")
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	for frame: int in 80:
		game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(_stored_record(game)["last_state"], "IDLE_MENU")
	assert_eq(_stored_record(game)["death_streak"], 3)


## Frames of 1/60 s from the death until the run is back.
func _frames_to_restart(game: MvpGame) -> int:
	for frame: int in 400:
		if game.app_state != MvpGame.AppState.FAILED:
			return frame
		game.advance_loop(1.0 / 60.0)
	return -1


func _countdown_text(game: MvpGame) -> String:
	return String(LoopViewModel.status(game.get_read_model())["text"])


## Owner approved 2026-12-23: the countdown is 3 real seconds at every HUD speed.
func test_countdown_is_three_real_seconds_at_every_speed_and_the_text_matches() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	assert_true(game.set_loop_settings({"retry_limit": 5}).accepted)
	for scale: int in [1, 2, 4]:
		assert_true(game.set_time_scale(scale).accepted)
		_die(game)
		assert_string_contains(_countdown_text(game), "in 3 s")
		for frame: int in 61:
			game.advance_loop(1.0 / 60.0)
		assert_eq(game.app_state, MvpGame.AppState.FAILED, "%dx: CANCEL is still reachable after 1 s." % scale)
		assert_string_contains(_countdown_text(game), "in 2 s")
		assert_almost_eq(61 + _frames_to_restart(game), 180, 1, "%dx" % scale)


func test_farm_countdown_is_three_real_seconds_at_four_times_speed() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _area_01_cleared)
	_start(game)
	assert_eq(_mode(game), MODE.FARM)
	assert_true(game.set_time_scale(4).accepted)
	_die(game)
	assert_eq(_countdown_text(game), "Farm restarts in 3 s")
	for frame: int in 61:
		game.advance_loop(1.0 / 60.0)
	assert_eq(_countdown_text(game), "Farm restarts in 2 s")
	assert_almost_eq(61 + _frames_to_restart(game), 180, 1)


func test_countdown_freezes_on_pause_clamps_long_frames_and_can_be_cancelled() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	assert_true(game.set_time_scale(4).accepted)
	_die(game)
	game.clock().set_manual_pause(true)
	for frame: int in 40:
		game.advance_loop(FRAME)
	assert_eq(game.loop.state.retry_ticks_left, 180, "Frozen while presentation is paused.")
	game.clock().set_manual_pause(false)
	game.advance_loop(10.0)
	assert_eq(game.loop.state.retry_ticks_left, 165, "A hitch counts 0.25 s at most, at any speed.")
	for frame: int in 10:
		game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "3 real seconds at 4x.")
	_die(game)
	var scope: Dictionary = game.get_read_model().loop.scope
	assert_false(game.loop_cancel_retry({"character_id": "x", "attempt": 0}).accepted)
	assert_true(game.loop_cancel_retry(scope).accepted)
	for frame: int in 40:
		game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(_stored_record(game)["last_state"], "IDLE_MENU")
	assert_true(game.retry().accepted, "The manual button still works.")
	assert_eq(_mode(game), MODE.CONQUEST)


func test_auto_retry_off_and_manual_retry_issue_one_attempt() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	_die(game)
	var attempt := game.session.attempt_id()
	assert_true(game.retry().accepted)
	assert_eq(game.session.attempt_id(), attempt + 1)
	assert_eq(_mode(game), MODE.CONQUEST)
	for frame: int in 40:
		game.advance_loop(FRAME)
	assert_eq(game.session.attempt_id(), attempt + 1, "The countdown's command died with the manual retry.")
	assert_true(game.set_loop_settings({"auto_retry": false}).accepted, "Settable during combat.")
	_die(game)
	assert_eq(_mode(game), MODE.IDLE_MENU)


func test_retry_limit_zero_falls_back_to_the_best_farm() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _area_01_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_eq(_mode(game), MODE.CONQUEST)
	assert_eq(game.loop.state.area_id, &"area_02")
	assert_true(game.set_loop_settings({"retry_limit": 0}).accepted)
	_die(game)
	assert_eq(_mode(game), MODE.FARM)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "T10")
	assert_true(game.director.run.farm)
	assert_eq(game.selected_area_id, &"area_01")
	assert_string_contains(game.last_message, "Get stronger")
	assert_eq(_count_events("loop_fallback"), 1)
	assert_eq(_record(game)["last_area"], "area_01")
	assert_true(game._v101.loop_world()["area_unlocks"].has("area_02"), "The unlock is untouched.")


func test_stay_menu_fallback_shows_the_defeat_screen() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _area_01_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	assert_true(game.set_loop_settings({"retry_limit": 0, "fallback_mode": "stay_menu"}).accepted, "Settable from the menu.")
	_start(game)
	_die(game)
	for frame: int in 40:
		game.advance_loop(FRAME)
	assert_eq(_mode(game), MODE.IDLE_MENU)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)


func test_farm_deaths_restart_and_the_third_one_demotes() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _both_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_eq(_mode(game), MODE.FARM)
	for death: int in [1, 2]:
		_die(game)
		assert_eq(_mode(game), MODE.RETRY_COUNTDOWN, "T12")
		assert_eq(_record(game)["last_state"], "FARM")
		_wait_countdown(game)
		assert_eq(game.app_state, MvpGame.AppState.RUNNING)
		assert_true(game.director.run.farm)
		assert_eq(game.loop.state.area_id, &"area_02")
	_die(game)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "T13")
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(game.loop.state.area_id, &"area_01")
	for death: int in 4:
		_die(game)
		_wait_countdown(game)
		assert_eq(game.app_state, MvpGame.AppState.RUNNING, "Area 01 farm never goes idle.")


func test_boss_rematch_returns_to_farm_on_clear_and_on_death() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _area_01_cleared)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_eq(_mode(game), MODE.BOSS_REMATCH, "T15")
	assert_eq(game.director.run.wave, 30)
	assert_eq(_stored_record(game)["last_state"], "BOSS_REMATCH")
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM), "T16 clear")
	assert_true(_win_until(game, func() -> bool: return game.director.run.farm))
	assert_true(game.return_to_menu().accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	_die(game)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "T16 death, no retry loop")
	assert_true(game.director.run.farm)
	assert_eq(_mode(game), MODE.FARM)
