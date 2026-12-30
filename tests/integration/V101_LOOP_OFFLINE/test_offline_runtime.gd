extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

var _utc := 1900000000


func test_simulated_farm_records_only_after_rest_and_settles_once() -> void:
	if not _guard():
		return
	var game := _boot(1, _area_01_cleared)
	var clock := game._v101.offline
	clock.utc_now = func(): return _utc
	clock.uptime = func(): return (_utc - 1900000000) * 1000
	assert_true(game.select_area(&"area_01").accepted)
	_start(game)
	assert_true(game.director.run.farm)
	assert_true(_win_until(game, func(): return game.director.run.phase == ConquestRun.Phase.INTERMISSION, 40000))
	assert_eq(game._v101.farm_progress().count, 0)
	assert_true(game.set_time_scale(4).accepted)
	assert_true(_win_until(game, func(): return game.director.run.cycle >= 6, 80000))
	var progress := game._v101.farm_progress()
	assert_eq(progress.area, "area_01")
	assert_eq(progress.count, 5)
	if progress.count != 5:
		return
	assert_gt(progress.rates[0], 0)
	assert_eq(_stored_row(game).offline, _row(game).offline)
	assert_true(game.suspend_away())
	var old := _row(game)
	_utc += 3600
	assert_true(game.resume_away())
	var summary := game.take_away_summary()
	assert_eq(summary.xp, progress.rates[0] * 108)
	assert_eq(_row(game).mastery_by_family, old.mastery_by_family)
	assert_eq(_row(game).economy, old.economy)
	assert_eq(_row(game).inventory, old.inventory)
	assert_eq(game.session.host().actor_state(game._player).level(), _row(game).level)
	assert_true(game.resume_away())
	assert_eq(game.take_away_summary(), {})
	assert_eq(_row(game), _stored_row(game))


func test_cold_launch_uses_durable_anchor_and_rejects_replay() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary):
		# V8 balances already credited under the former eight-hour cap belong to the player.
		row.exp_reserve = 5388768
		row.wallet.gold = "30240"
		row.wallet.cogs = "6912"
		_area_01_cleared(row)
		for i: int in 5:
			V101ProfileRuntime.Offline.record(row.offline, "area_01", [16092, 92, 21], 2580))
	game._v101.offline.utc_now = func(): return _utc
	assert_true(game.request_quit_checkpoint().succeeded())
	var anchor := _utc
	var prior := _stored_row(game)
	assert_eq([prior.exp_reserve, prior.wallet.gold, prior.wallet.cogs], [5388768, "30240", "6912"])
	_utc += 259200
	game = _reopen_at_utc(game)
	var report := game.take_away_summary()
	assert_eq([report.get("seconds"), report.get("xp"), report.get("gold"), report.get("cogs")],
		[14400, 2694384, 15120, 3456])
	assert_eq(game.take_away_summary(), {})
	var after := _stored_row(game)
	assert_eq(after.exp_reserve, prior.exp_reserve + 2694384)
	assert_eq(int(after.wallet.gold), int(prior.wallet.gold) + 15120)
	assert_eq(int(after.wallet.cogs), int(prior.wallet.cogs) + 3456)
	var receipt := {"last_seen_utc": _utc, "max_seen_utc": _utc, "active": true,
		"last_grant_id": "offline|%d" % anchor, "recipient": String(game._v101.selected_id())}
	for reopen: int in 3:
		var persisted := game.profile_store.capture_verified_v101_primary(ValidationResult.new())
		assert_not_null(persisted)
		if persisted == null:
			return
		assert_eq(persisted.data().offline_clock, receipt, "durable clock %d" % reopen)
		assert_eq(_stored_row(game), after)
		if reopen < 2:
			game = _reopen_at_utc(game)
			assert_eq(game.take_away_summary(), {})


func _reopen_at_utc(game: MvpGame) -> MvpGame:
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	game = MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	game._v101.offline.utc_now = func(): return _utc
	assert_true(game.initialize().has_profile())
	return game
