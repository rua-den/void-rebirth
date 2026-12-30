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


func _farm_with_pack(count: int = V101ProfileItems.PACK_CAPACITY - 1) -> MvpGame:
	var game := _fresh(AreaCatalog.live(), 30, _area_01_cleared)
	var candidate := game._v101.snapshot()
	var diag := ValidationResult.new()
	var id := game._v101.selected_id()
	var items := V101ItemWireCodec.decode(candidate, game._v101._catalog, diag)
	var item := items.item(&"item_2")
	while items.inventory(id).size() < count:
		items = items.stage_admit(id, item.template_id(), item.quality_id(),
			item.main_stats(), item.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate.characters[String(id)].merge(V101ItemWireCodec.encode_location(items, id), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open(AreaCatalog.live())


func _fill_pack_during_farm(game: MvpGame) -> bool:
	game._v101.configure_pickup({"enabled": false})
	_start(game)
	assert_true(game.director.run.farm)
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY - 1)
	var found := _win_until(game, func() -> bool:
		return not game._v101.floor_loot_rows().is_empty())
	assert_true(found, "A real Farm drop is available.")
	if not found:
		return false
	assert_eq(game.director.run.phase, ConquestRun.Phase.WAVE, "Fill the Pack mid-wave.")
	assert_true(game.pick_up_floor_loot(game._v101.floor_loot_rows()[0].floor_id).accepted)
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_false(game.get_read_model().farm_pack_hold)
	return true


func test_full_pack_farm_pause_waits_for_wave_commit_and_resumes_once() -> void:
	if not _guard():
		return
	var game := _farm_with_pack()
	game.configure_stop_on_full_pack(true)
	if not _fill_pack_during_farm(game):
		return

	game.async_boundary_checkpoint = true
	var store := game.profile_store
	var primary := store.save_directory + ProfileSaveStore.FILE_NAME
	var before_bytes := FileAccess.get_file_as_bytes(primary)
	# Keep the real worker pending until observed, with a deadline if it runs synchronously.
	var finish := Semaphore.new()
	store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		var deadline := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < deadline and not finish.try_wait():
			OS.delay_msec(1)
		return true
	var attempt := game.session.attempt_id()
	var completed := _count_events("wave_completed")
	assert_true(_win_until(game, func() -> bool: return _count_events("wave_completed") > completed))
	assert_eq(game.app_state, MvpGame.AppState.PAUSED, "Pause at the completed and paid wave.")
	assert_true(game.get_read_model().get("farm_pack_hold", false))
	assert_true(game.get_simulation_dashboard_model().get("farm_pack_hold", false))
	assert_true(game.get_read_model().checkpoint_pending)
	assert_true(game.get_simulation_dashboard_model().checkpoint_pending)
	var refused := game.set_paused(false)
	assert_eq([refused.accepted, refused.reason], [false, &"checkpoint_pending"])
	finish.post()
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	var held_tick := game.session.host().tick()
	var intermission := game.director.run.intermission_left
	var rewards := _count_events("enemy_reward")
	var paid_profile := game._v101.snapshot()
	assert_gt(rewards, 0)
	assert_eq(game.clock().advance_frame(0.5), 0)
	assert_null(game.step())
	game.advance_loop(5.0)
	assert_eq(game.session.host().tick(), held_tick)
	assert_eq(game.director.run.intermission_left, intermission)
	assert_eq(game.session.attempt_id(), attempt)

	store.wait_async()
	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	game.poll_async_checkpoint()
	assert_true(game.save_notice.begins_with("Save failed"))
	assert_eq(FileAccess.get_file_as_bytes(primary), before_bytes)
	refused = game.set_paused(false)
	assert_eq([refused.accepted, refused.reason], [false, &"save_failed"])
	assert_eq(game.app_state, MvpGame.AppState.PAUSED)
	assert_eq(game._v101.snapshot().characters, paid_profile.characters)
	assert_eq(_count_events("enemy_reward"), rewards)
	assert_eq(_count_events("wave_completed"), completed + 1)

	store.fault_hook = Callable()
	refused = game.set_paused(false)
	assert_eq([refused.accepted, refused.reason], [false, &"pack_full"])
	assert_eq(game._v101.durable_revision(), game._v101.revision())
	assert_ne(FileAccess.get_file_as_bytes(primary), before_bytes)
	assert_true(game.save_notice.is_empty())
	assert_true(game.get_simulation_dashboard_model().farm_pack_hold)
	var salvage_id: StringName = game._v101.inventory_ids().back()
	for id: StringName in game._v101.inventory_ids():
		if game._v101.item(id).quality_id() == &"bronze":
			salvage_id = id
			break
	assert_true(game.salvage_pack_now(salvage_id, game._v101.selected_id(), game._v101.revision()).accepted)
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY - 1)
	assert_true(game.set_paused(false).accepted)
	assert_true(game.set_paused(false).accepted)
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_eq(game.director.run.intermission_left, intermission)
	assert_eq(game.session.host().tick(), held_tick)
	assert_eq(_count_events("enemy_reward"), rewards)
	assert_eq(_count_events("wave_completed"), completed + 1)
	var cycle := game.director.run.cycle
	assert_true(_win_until(game, func() -> bool: return game.director.run.cycle > cycle))
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(_count_events("wave_completed"), completed + 1)

	assert_true(game.return_to_menu().accepted)
	var committed := game._v101.snapshot()
	_close(game)
	game = _open(AreaCatalog.live())
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_eq(game._v101.snapshot().characters, committed.characters)
	assert_eq(_count_events("wave_completed"), completed + 1)



func test_full_pack_farm_defaults_to_continuing() -> void:
	if not _guard():
		return
	var game := _farm_with_pack()
	if not _fill_pack_during_farm(game):
		return
	var attempt := game.session.attempt_id()
	var cycle := game.director.run.cycle
	var rewards := _count_events("enemy_reward")
	assert_true(_win_until(game, func() -> bool: return game.director.run.cycle > cycle))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_eq(game.session.attempt_id(), attempt)
	assert_gt(_count_events("enemy_reward"), rewards, "Full Pack does not stop XP and currency rewards.")
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	assert_not_null(game.step(), "The next wave can start with the default setting.")


func test_full_pack_farm_disabling_the_preference_still_requires_durable_resume() -> void:
	if not _guard():
		return
	var game := _farm_with_pack(V101ProfileItems.PACK_CAPACITY)
	game.configure_stop_on_full_pack(true)
	_start(game)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_true(_win_until(game, func() -> bool: return game.get_simulation_dashboard_model().farm_pack_hold))
	var held_tick := game.session.host().tick()
	var paid := _count_events("wave_completed")
	game.configure_stop_on_full_pack(false)
	assert_true(game.get_simulation_dashboard_model().farm_pack_hold, "Disabling the preference does not resume automatically.")
	assert_eq(game.clock().advance_frame(0.5), 0)
	assert_eq(game.set_paused(false).reason, &"save_failed")
	assert_eq(game.session.host().tick(), held_tick)
	game.profile_store.fault_hook = Callable()
	assert_true(game.set_paused(false).accepted, "Once the wave is durable, an explicit Resume honors the disabled preference.")
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(game._v101.durable_revision(), game._v101.revision())
	assert_eq(game.session.host().tick(), held_tick)
	assert_eq(_count_events("wave_completed"), paid)


func test_full_pack_farm_hold_yields_to_death_and_boss_rematch() -> void:
	if not _guard():
		return
	var game := _farm_with_pack(V101ProfileItems.PACK_CAPACITY)
	game.configure_stop_on_full_pack(true)
	_start(game)
	var reached := _win_until(game, func() -> bool:
		return game.session.spawner().pending_count() == 0 and game.get_read_model().enemies.size() > 0)
	assert_true(reached, "All authored wave spawns have been admitted.")
	if not reached:
		return
	var completed := _count_events("wave_completed")
	_kill_enemies(game)
	_die(game)
	assert_eq(_count_events("wave_completed"), completed, "Simultaneous death takes precedence over the clear.")
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_true(game.return_to_menu().accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_eq(_mode(game), MODE.BOSS_REMATCH)
	assert_true(_win_until(game, func() -> bool: return _mode(game) == MODE.FARM))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	assert_eq(game._v101.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
