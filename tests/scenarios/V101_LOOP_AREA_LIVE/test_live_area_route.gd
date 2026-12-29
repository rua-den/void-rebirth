extends "res://tests/scenarios/V101_LOOP_AREA_LIVE/live_area_rig.gd"
## Area 01 boss clear, level gate, Area 02 run, checkpoint, cold reopen, death and retry, Mire
## Matron, Area 03 unlock. All through the product scene.


func test_area_01_clear_to_area_03_unlock_survives_reopen_and_retry() -> void:
	if not _guard():
		return
	var game := _fresh(null, 20, _boss_next)
	assert_true(game.world_catalog is AreaCatalog, "The product route composes the live areas.")
	assert_eq(game.get_read_model().areas.map(func(row: Dictionary) -> String: return row.area_id),
		["area_01", "area_02", "area_03", "area_04", "area_05", "area_06", "area_07", "area_08"])
	assert_false(_card(game, "area_04")["selectable"])
	assert_false(_card(game, "area_05")["selectable"])
	assert_false(_card(game, "area_06")["selectable"])
	assert_false(_card(game, "area_07")["selectable"])
	assert_false(_card(game, "area_08")["selectable"])
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave], [&"area_01", 30])
	var before := _wallet(game)
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_01")))
	assert_eq(game.loop.state.mode, MODE.ADVANCE_BANNER)
	assert_eq(game.get_read_model().loop.target_name, "Hollow Marsh")
	assert_true(game.loop_go(game.get_read_model().loop.scope).accepted)
	assert_true(_win_until(game, func() -> bool: return _in_area(game, &"area_02")))
	assert_eq(game.selected_area_id, &"area_02")
	assert_eq(game.get_read_model().area_name, "Hollow Marsh")
	assert_true(_stored(game)["world_progress"]["area_unlocks"].has("area_02"), "Unlock is durable first.")
	assert_eq(_milestones(game), ["ms.area_clear.area_01", "ms.first_kill.brute", "ms.first_kill.grunt",
		"ms.first_kill.hollow_warden", "ms.first_kill.swarmer"])
	# 230 of the gain is EXT-72: four first kills (20 each) and the Area 01 clear (150).
	assert_lt(_wallet(game).x - before.x - 230, 300, "The Warden has no first-clear currency bonus.")
	var area_01 := _area(game, "area_01")

	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_02"]["next_wave"]) == 3))
	assert_true(_win_until(game, func() -> bool: return game.director.run.phase == ConquestRun.Phase.INTERMISSION))
	game.step()
	assert_eq(game.save_notice, "", "An Area 02 wave checkpoint is accepted.")
	var saved := _stored(game)
	assert_eq(int(saved["world_progress"]["areas"]["area_02"]["next_wave"]), 3)
	assert_eq(saved["world_progress"]["areas"]["area_01"], area_01, "Area 02 waves never move Area 01.")

	_close(game) # The process ends here: nothing is saved on the way out.
	game = _open()
	var reopened := _stored(game)
	for key: String in ["wallet", "inventory", "exp", "level", "reward_claim_ids", "world_progress"]:
		assert_eq(reopened[key], saved[key], "reopen neither loses nor duplicates " + key)
	assert_eq(game.selected_area_id, &"area_02")
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave], [&"area_02", 3])
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_02"]["next_wave"]) == 4))
	assert_true(_win_until(game, func() -> bool: return game.director.run.phase == ConquestRun.Phase.WAVE))
	_die(game)
	_wait_countdown(game)
	assert_true(_in_area(game, &"area_02"), "The retry stays in Area 02.")
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_02"]["next_wave"]) == 6))

	# Jump to the last ordinary wave, as a save would hold it.
	assert_true(game.return_to_menu().accepted)
	var candidate := game._v101.snapshot()
	candidate["characters"][String(game._v101.selected_id())]["world_progress"]["areas"]["area_02"]["next_wave"] = 20
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_close(game)
	game = _open()
	_start(game)
	assert_eq(game.director.run.wave, 20)
	_die(game)
	_wait_countdown(game)
	assert_true(_win_until(game, func() -> bool: return game.director.run.is_boss_wave() and game.snapshot().actors.size() > 1))
	assert_eq(game.get_read_model().boss.display_name, "Mire Matron")
	before = _wallet(game)
	var reached := ["ms.area_clear.area_01", "ms.first_kill.brute", "ms.first_kill.grunt",
		"ms.first_kill.hollow_warden", "ms.first_kill.spitter", "ms.first_kill.swarmer"]
	assert_eq(_milestones(game), reached)
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_02")), "The clear after a retry counts.")
	reached.append_array(["ms.area_clear.area_02", "ms.first_clear_item.area_02", "ms.first_kill.mire_matron"])
	reached.sort()
	assert_eq(_milestones(game), reached)
	# Less the milestones of this clear: 270 + 36 gold and 54 cogs.
	assert_gte(_wallet(game).x - before.x - 306, 300)
	assert_gte(_wallet(game).y - before.y - 54, 60)
	game.step()
	var row := _stored(game)
	assert_eq(row["world_progress"]["areas"]["area_02"], {"next_wave": 21, "cleared": true, "boss_clears": 1})
	assert_eq(row["world_progress"]["areas"]["area_01"], area_01)
	assert_eq(row["world_progress"]["area_unlocks"], ["area_01", "area_02", "area_03"])
	assert_true(game.return_to_menu().accepted)
	assert_true(_card(game, "area_03").selectable)
	assert_true(game.select_area(&"area_03").accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.final_wave],
		[&"area_03", 1, 21])


static func _quarry_last_ordinary(row: Dictionary) -> void:
	_both_cleared(row)
	row["world_progress"]["area_unlocks"].append("area_03")
	row["world_progress"]["areas"]["area_03"] = {"next_wave": 20, "cleared": false, "boss_clears": 0}


func _settled_arena(main: Control) -> Dictionary:
	main.call("_refresh",main.get("_game").get_read_model())
	await wait_process_frames(4)
	main.call("_fit_arena")
	for i in 12:
		main.call("_advance_arena_camera", 0.1)
	var view: ArenaView = main.get("_arena_view")
	var zone: Rect2 = main.get("_content").get_global_rect()
	var ground := Rect2(-view.arena.half_extents, view.arena.half_extents*2.0)
	var footprint := Rect2(view.position + ground.position*view.scale, ground.size*view.scale)
	assert_true(zone.grow(1.0).encloses(footprint), "playfield is inside free HUD zone")
	var exit: Button = main.find_child("ReturnToMenu",true,false)
	assert_not_null(exit)
	return {"scale":view.scale, "position":view.position, "zone":zone, "ground":footprint,
		"exit_x":exit.global_position.x,"footer_height":main.get("_footer").size.y}


## Optional official X11 framebuffer evidence. The ordinary headless suite never
## calls this route; capture is restricted to an explicit disposable output folder.
func _capture_quarry(stage: String) -> void:
	var folder := OS.get_environment("VOID_BOSS_CAPTURE_DIR")
	if folder.is_empty():
		return
	assert_ne(DisplayServer.get_name(), "headless", "must have a real renderer")
	await RenderingServer.frame_post_draw
	var image := get_tree().root.get_texture().get_image()
	assert_not_null(image)
	if image == null:
		return
	var dims := OS.get_environment("VOID_BOSS_CAPTURE_DIMS").split("x")
	var requested := Vector2i(int(dims[0]),int(dims[1]))
	var window_size := DisplayServer.window_get_size()
	assert_eq(window_size, requested, "actual X11 client window size")
	# Project canvas_items/keep retains the 1920:1080 content aspect. A
	# 1920x1061 physical client therefore has an actual 1886x1061 viewport
	# framebuffer and 17px black side bands; do not rescale or pad the PNG.
	var logical := Vector2(1920.0,1080.0)
	var ratio := minf(float(requested.x)/logical.x,float(requested.y)/logical.y)
	var viewport_size := Vector2i((logical*ratio+Vector2.ONE*0.001).floor())
	assert_eq(image.get_size(), viewport_size, "actual rendered aspect-kept content")
	print("QUARRY_FRAMEBUFFER ",JSON.stringify({"stage":stage,"requested_window":str(requested),
		"actual_window":str(window_size),"actual_content":str(image.get_size()),
		"letterbox_total":str(window_size-image.get_size()),"locale":TranslationServer.get_locale()}))
	assert_eq(image.save_png(folder.path_join(stage+".png")),OK)


func test_quarry_boss_reveal_defeat_auto_retry_and_pack_keep_camera_stable() -> void:
	if not _guard():
		return
	var game := _fresh(null,30,_quarry_last_ordinary)
	var previous_locale := TranslationServer.get_locale()
	var capture_locale := OS.get_environment("VOID_BOSS_CAPTURE_LOCALE")
	if not capture_locale.is_empty():
		preload("res://game/presentation/ui/shared/vietnamese.gd").apply(1 if capture_locale=="vi" else 0)
	assert_true(game.select_area(&"area_03").accepted)
	_start(game)
	assert_eq(game.director.run.wave,20)
	var main: Control = _mains[game]
	var ordinary := await _settled_arena(main)
	await _capture_quarry("01-wave20")
	main.call("_toggle_inventory")
	var with_pack := await _settled_arena(main)
	await _capture_quarry("02-wave20-pack")
	assert_eq(with_pack.scale,ordinary.scale,"Pack open must not change zoom")
	assert_eq(with_pack.position,ordinary.position,"Pack open must not move arena")
	assert_true(_win_until(game,func()->bool:
		return bool(game.get_read_model().boss.get("present",false))))
	assert_eq(game.get_read_model().boss.display_name,"Quarry Colossus")
	assert_eq(game.director.run.wave,21)
	var boss := await _settled_arena(main)
	await _capture_quarry("03-boss21-pack")
	# Same boss phase: the test clock is paused, only the real Pack toggle
	# changes presentation. The owner can now inspect the revealed boss.
	var boss_tick: int = game.snapshot().tick
	main.call("_toggle_inventory")
	var closed_boss := await _settled_arena(main)
	await _capture_quarry("03b-boss21-closed")
	assert_eq(game.snapshot().tick,boss_tick,"same boss combat phase")
	assert_eq(closed_boss.scale,boss.scale,"closing Pack does not change camera")
	assert_eq(closed_boss.position,boss.position,"closing Pack does not move camera")
	main.call("_toggle_inventory") # preserve the original Pack-open defeat route
	await _settled_arena(main)
	print("QUARRY_CAMERA ordinary=",ordinary," boss=",boss)
	assert_eq(boss.scale,ordinary.scale,"boss reveal must not change zoom")
	assert_eq(boss.position,ordinary.position,"boss reveal must not move arena")
	_die(game)
	var failed := await _settled_arena(main)
	await _capture_quarry("04-failed21")
	print("QUARRY_CAMERA failed=",failed)
	assert_eq(failed.scale,boss.scale,"failed auto-retry keeps zoom")
	assert_eq(failed.position,boss.position,"failed auto-retry keeps position")
	assert_eq(failed.exit_x,boss.exit_x,"exit remains at left anchor")
	assert_eq(failed.footer_height,boss.footer_height,"failure retains Base footer height")
	_wait_countdown(game)
	assert_eq(game.app_state,MvpGame.AppState.RUNNING)
	assert_eq(game.director.run.wave,21)
	var retry := await _settled_arena(main)
	await _capture_quarry("05-retry21")
	assert_eq(retry.scale,boss.scale,"retry keeps zoom")
	assert_eq(retry.position,boss.position,"retry keeps position")
	assert_true(game.return_to_menu().accepted)
	await wait_process_frames(4)
	assert_false(main.get("_camera").has_value(),"menu clears camera")
	assert_false(main.get("_arena_view").visible)
	TranslationServer.set_locale(previous_locale)
