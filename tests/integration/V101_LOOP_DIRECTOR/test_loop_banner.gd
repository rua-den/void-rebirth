extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Advance banner (T5-T7), death while the gate is pending, and the checkpoint failure rule.


func _to_banner(edit_settings: Dictionary = {}) -> MvpGame:
	var game := _fresh(_two_areas(), 30, _boss_next)
	if not edit_settings.is_empty():
		assert_true(game.set_loop_settings(edit_settings).accepted)
	_start(game)
	assert_eq(_mode(game), MODE.BOSS)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.ADVANCE_BANNER))
	return game


func _advanced(game: MvpGame) -> bool:
	return game.selected_area_id == &"area_02" and not game.director.run.farm


func test_banner_counts_simulation_ticks_and_advances_at_a_cycle_boundary() -> void:
	if not _guard():
		return
	var game := _to_banner()
	assert_eq(game.loop.state.banner_to, &"area_02")
	assert_eq(_record(game)["last_state"], "FARM", "The banner persists as FARM.")
	assert_eq(_stored_record(game)["last_state"], "FARM")
	var model: Dictionary = game.get_read_model().loop
	assert_eq(model.mode, "ADVANCE_BANNER")
	assert_true(model.go_available)
	for frame: int in 40:
		game.advance_loop(FRAME)
	assert_eq(game.loop.state.banner_ticks_left, 600, "Frames never move the banner.")
	var attempt := game.session.attempt_id()
	assert_true(_win_until(game, func() -> bool: return _advanced(game)), "T5")
	assert_eq(game.session.attempt_id(), attempt + 1)
	assert_eq(game.director.run.wave, 1)
	assert_eq(_mode(game), MODE.CONQUEST)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(_record(game)["last_area"], "area_02")
	assert_eq(_stored_record(game)["last_state"], "CONQUEST")


func test_go_advances_early_once_and_stale_views_are_refused() -> void:
	if not _guard():
		return
	var game := _to_banner()
	var scope: Dictionary = game.get_read_model().loop.scope
	assert_false(game.loop_go({"character_id": scope.character_id, "attempt": scope.attempt - 1}).accepted)
	assert_false(game.loop.state.banner_go_requested)
	assert_true(game.loop_go(scope).accepted, "T7")
	assert_false(game.loop_go(scope).accepted, "Double Go is ignored.")
	assert_true(_win_until(game, func() -> bool: return _advanced(game), 1200))
	assert_false(game.loop_go(scope).accepted, "The old attempt's button cannot act.")


func test_stay_keeps_farming_with_a_go_chip() -> void:
	if not _guard():
		return
	var game := _to_banner()
	var scope: Dictionary = game.get_read_model().loop.scope
	assert_true(game.loop_stay(scope).accepted)
	assert_eq(_mode(game), MODE.FARM)
	assert_true(game.get_read_model().loop.go_available)
	assert_true(_win_until(game, func() -> bool: return game.director.run.farm and game.loop.state.cycle >= 3))
	assert_false(_advanced(game), "Stay never advances by itself.")
	assert_true(game.loop_go(game.get_read_model().loop.scope).accepted)
	assert_true(_win_until(game, func() -> bool: return _advanced(game)))


func test_expiry_with_auto_advance_off_stays_until_go() -> void:
	if not _guard():
		return
	var game := _to_banner({"auto_advance": false})
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM), "T6")
	assert_true(_win_until(game, func() -> bool: return game.director.run.farm and game.loop.state.cycle >= 3))
	assert_false(_advanced(game))
	assert_true(game.get_read_model().loop.go_available)
	assert_true(game.return_to_menu().accepted)
	_start(game)
	assert_eq(_mode(game), MODE.FARM)
	assert_true(game.get_read_model().loop.go_available, "The chip returns with the farm, no banner.")


func test_death_while_the_gate_is_pending_cancels_the_banner_and_farms_again() -> void:
	if not _guard():
		return
	var game := _to_banner()
	assert_true(_win_until(game, func() -> bool: return game.director.run.farm and game.director.run.phase == ConquestRun.Phase.WAVE))
	assert_eq(_mode(game), MODE.ADVANCE_BANNER)
	_die(game)
	assert_eq(_mode(game), MODE.RETRY_COUNTDOWN)
	assert_eq(game.loop.state.banner_to, &"")
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.director.run.farm)
	assert_eq(game.selected_area_id, &"area_01")
	assert_true(game._v101.loop_world()["area_unlocks"].has("area_02"), "The unlock stays committed.")


func test_failed_checkpoint_before_an_advance_keeps_farming() -> void:
	if not _guard():
		return
	var game := _to_banner()
	assert_true(game.loop_go(game.get_read_model().loop.scope).accepted)
	var attempt := game.session.attempt_id()
	var clears := int(game._v101.loop_world()["areas"]["area_01"]["boss_clears"])
	var arm := func() -> void: game.profile_store.fault_hook = func(_phase: String) -> bool: return true
	arm.call()
	assert_true(_win_until(game, func() -> bool: return game.loop.state.mode == MODE.FARM, 1500))
	assert_eq(game.session.attempt_id(), attempt, "No restart without a durable save.")
	assert_eq(game.selected_area_id, &"area_01")
	assert_ne(game.save_notice, "")
	game.profile_store.fault_hook = Callable()
	assert_eq(int(game._v101.loop_world()["areas"]["area_01"]["boss_clears"]), clears)
	assert_true(game.loop_go(game.get_read_model().loop.scope).accepted)
	assert_true(_win_until(game, func() -> bool: return _advanced(game)))
