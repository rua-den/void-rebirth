extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## Menu, reopen, stale commands, reward identity and intermission deaths.


func _assert_menu_holds(game: MvpGame) -> void:
	var attempt := game._v101.selected_attempt_counter()
	for frame: int in 60:
		game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(game._v101.selected_attempt_counter(), attempt, "Nothing starts from the menu.")
	assert_eq(_mode(game), MODE.IDLE_MENU)
	assert_eq(_stored_record(game)["last_state"], "IDLE_MENU")


func test_return_to_menu_from_every_running_state() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _boss_next)
	_start(game)
	assert_eq(_mode(game), MODE.BOSS)
	assert_true(game.return_to_menu().accepted)
	_assert_menu_holds(game)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.ADVANCE_BANNER))
	assert_true(game.return_to_menu().accepted)
	_assert_menu_holds(game)
	_start(game)
	assert_eq(_mode(game), MODE.FARM)
	assert_true(game.return_to_menu().accepted)
	_assert_menu_holds(game)
	_start(game)
	_die(game)
	assert_eq(_mode(game), MODE.RETRY_COUNTDOWN)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_stored_record(game)["death_streak"], 1, "T14 keeps the streak.")
	_assert_menu_holds(game)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_eq(_mode(game), MODE.CONQUEST)
	assert_true(game.return_to_menu().accepted)
	_assert_menu_holds(game)


func test_stale_retry_never_touches_a_newer_attempt() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	_die(game)
	game.advance_loop(FRAME)
	assert_true(game.return_to_menu().accepted)
	_start(game)
	var attempt := game.session.attempt_id()
	var generation := game.session.generation()
	for frame: int in 60:
		game.advance_loop(FRAME)
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(game.session.generation(), generation)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_failed_reservation_restarts_the_countdown_instead_of_going_idle() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	_die(game)
	game.profile_store.fault_hook = func(_phase: String) -> bool: return true
	for frame: int in 13:
		game.advance_loop(FRAME)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(_mode(game), MODE.RETRY_COUNTDOWN)
	game.profile_store.fault_hook = Callable()
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_cold_reopen_from_each_persisted_state_waits_on_the_menu() -> void:
	if not _guard():
		return
	var game := _fresh()
	for expected: String in ["IDLE_MENU", "CONQUEST", "FARM", "BOSS_REMATCH"]:
		if expected == "FARM":
			_close(game)
			DirAccess.remove_absolute(DIRECTORY + ProfileSaveStore.FILE_NAME)
			DirAccess.remove_absolute(DIRECTORY + ProfileSaveStore.BACKUP_NAME)
			game = _fresh(null, 30, _area_01_cleared)
		if expected == "CONQUEST" or expected == "FARM":
			_start(game)
			assert_true(game.request_quit_checkpoint().succeeded())
		elif expected == "BOSS_REMATCH":
			assert_true(game.return_to_menu().accepted)
			assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
		_close(game)
		game = _open()
		assert_eq(_record(game)["last_state"], expected)
		assert_eq(game.app_state, MvpGame.AppState.MENU)
		assert_false(game.resume_on_launch().accepted, "Default off.")
		for frame: int in 20:
			game.advance_loop(FRAME)
		assert_eq(game.app_state, MvpGame.AppState.MENU)
		assert_eq(game.selected_area_id, &"area_01")
		if expected != "IDLE_MENU":
			_start(game)
			assert_eq(_record(game)["last_state"], expected, "CONTINUE resumes the stored mode.")
			assert_true(game.request_quit_checkpoint().succeeded())


func test_resume_on_launch_is_opt_in_and_never_resumes_a_menu_exit() -> void:
	if not _guard():
		return
	var game := _fresh()
	assert_true(game.set_loop_settings({"resume_on_launch": true}).accepted)
	_close(game)
	game = _open()
	assert_false(game.resume_on_launch().accepted, "Left from the menu.")
	_start(game)
	assert_true(game.request_quit_checkpoint().succeeded())
	_close(game)
	game = _open()
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_true(game.resume_on_launch().accepted)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func test_an_unplayable_last_area_resolves_without_changing_the_unlock() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, func(row):
		_area_01_cleared(row)
		row["loop"]["director"]["last_area"] = "area_02"
		row["loop"]["director"]["last_state"] = "FARM"
		row["loop"]["director"]["death_streak"] = 99)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(_record(game)["last_area"], "area_02", "Opening writes nothing.")
	_start(game)
	assert_eq(_mode(game), MODE.FARM)
	assert_eq(_record(game)["last_area"], "area_01")
	assert_eq(game._v101.loop_world()["area_unlocks"], ["area_01", "area_02"])


func test_focus_checkpoint_carries_the_loop_state_and_bad_settings_are_refused() -> void:
	if not _guard():
		return
	var game := _fresh()
	assert_true(game.set_loop_settings({"retry_limit": 99}).accepted)
	assert_eq(_stored_record(game)["settings"]["retry_limit"], 5)
	assert_false(game.set_loop_settings({"banner_ticks": 1}).accepted)
	assert_false(game.set_loop_settings({"auto_retry": "yes"}).accepted)
	_start(game)
	_die(game)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(_stored_record(game)["death_streak"], 1)
	assert_eq(_stored_record(game)["last_state"], "CONQUEST", "A countdown persists as its run.")


func _claims(game: MvpGame) -> Array:
	return game._v101.snapshot()["characters"][String(game._v101.selected_id())]["reward_claim_ids"]


func _assert_unique(values: Array, what: String) -> void:
	var seen: Dictionary = {}
	for value: Variant in values:
		assert_false(seen.has(value), what + " duplicated: " + str(value))
		seen[value] = true


## Real kills, so real reward receipts, across retries, a fallback and farm restarts.
func test_restarts_never_grant_a_reward_twice() -> void:
	if not _guard():
		return
	var game := _fresh()
	var rewards: Array[String] = []
	game.event_published.connect(func(event: Dictionary):
		if event.get("type") == "enemy_reward":
			rewards.append("%s|%s" % [event.attempt_id, event.spawn_id]))
	_start(game)
	for cycle: int in 2:
		var before := rewards.size()
		for index: int in 3000:
			if rewards.size() >= before + 3 or game.app_state != MvpGame.AppState.RUNNING:
				break
			game.step()
		assert_gte(rewards.size(), before + 3, "Real rewarded kills.")
		_die(game)
		var owned := game._v101.inventory_ids().size()
		var level: int = game.get_read_model().level
		var exp_before: int = game.get_read_model().exp
		_wait_countdown(game)
		assert_eq(game.app_state, MvpGame.AppState.RUNNING)
		assert_eq(game._v101.inventory_ids().size(), owned, "A restart grants nothing.")
		assert_eq(game.get_read_model().level, level)
		assert_eq(game.get_read_model().exp, exp_before)
	_assert_unique(rewards, "reward")
	_assert_unique(_claims(game), "claim")
	_assert_unique(game._v101.inventory_ids(), "item")


## The Director counts the next wave as soon as one completes, while the run still replays the
## finished one. A death in that gap must still be handled.
func test_death_during_an_intermission_is_retried() -> void:
	if not _guard():
		return
	var game := _fresh()
	_start(game)
	assert_true(_win_until(game, func() -> bool: return game.director.run.phase == ConquestRun.Phase.INTERMISSION))
	_die(game)
	assert_eq(_mode(game), MODE.RETRY_COUNTDOWN)
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.loop.state.wave, game.director.run.wave)
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 3))
	assert_eq(_mode(game), MODE.CONQUEST)


func test_death_after_the_boss_kill_farms_the_cleared_area() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _boss_next)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM))
	assert_false(game.director.run.farm, "Still in the post-boss intermission.")
	_die(game)
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.director.run.farm)
	assert_eq(_mode(game), MODE.FARM)
