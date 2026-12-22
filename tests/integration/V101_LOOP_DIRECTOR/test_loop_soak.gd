extends "res://tests/integration/V101_LOOP_DIRECTOR/loop_rig.gd"
## A long run of mixed wins and deaths. Its own script so it keeps the normal suite deadline.


func _has_next_action(game: MvpGame) -> bool:
	if game.app_state == MvpGame.AppState.RUNNING:
		return _mode(game) != MODE.IDLE_MENU and _mode(game) != MODE.RETRY_COUNTDOWN
	return game.app_state == MvpGame.AppState.FAILED \
		and (_mode(game) == MODE.RETRY_COUNTDOWN or not game.loop.pending_command().is_empty())


## Area 01 is cleared and a second area exists, so no outcome may leave the player waiting.
func test_soak_never_reaches_a_state_without_a_next_action() -> void:
	if not _guard():
		return
	var game := _fresh(_two_areas(), 30, _boss_next)
	_start(game)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var cleared := false
	var seen: Dictionary = {}
	for outcome: int in 80:
		if game.app_state == MvpGame.AppState.FAILED:
			_wait_countdown(game)
			game.advance_loop(0.0)
		elif rng.randi_range(0, 3) == 0:
			_die(game)
		else:
			var attempt := game.session.attempt_id()
			var wave := game.director.run.wave
			var cycle := game.director.run.cycle
			var moved := func() -> bool:
				return game.session.attempt_id() != attempt or game.director.run.wave != wave \
					or game.director.run.cycle != cycle
			_win_until(game, moved)
		seen[_mode(game)] = true
		cleared = cleared or bool(game._v101.loop_world()["areas"]["area_01"]["cleared"])
		if cleared:
			assert_true(_has_next_action(game), "outcome %d mode %s app %d" % [outcome, game.loop.state.mode_name(), game.app_state])
		if not is_passing():
			break
		# The only idle end allowed is the confirmed defeat screen before any clear.
		if not cleared and game.app_state == MvpGame.AppState.FAILED and _mode(game) == MODE.IDLE_MENU:
			assert_true(game.retry().accepted)
	assert_true(cleared, "The soak reached the clear.")
	assert_true(seen.has(MODE.FARM) and seen.has(MODE.RETRY_COUNTDOWN) and seen.has(MODE.CONQUEST))
