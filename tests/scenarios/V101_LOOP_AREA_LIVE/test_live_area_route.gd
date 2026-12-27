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
