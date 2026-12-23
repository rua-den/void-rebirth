extends "res://tests/scenarios/V101_LOOP_AREA_LIVE/live_area_rig.gd"
## Locked cards, farm and rematch in Area 02, the first-clear bonus with a full Pack, an old
## single-area save and a damaged world block, all on the product route.


func test_locked_areas_are_refused_with_their_reason() -> void:
	if not _guard():
		return
	var game := _fresh(null, 1)
	assert_eq(_card(game, "area_02").lock_reason, "Defeat Hollow Warden  ·  Reach Lv.10")
	assert_eq(_card(game, "area_03").lock_reason, "Defeat Mire Matron  ·  Reach Lv.20")
	assert_eq(game.select_area(&"area_02").reason, &"locked_area")
	assert_eq(game.selected_area_id, &"area_01")
	_close(game)
	game = _open()
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"][String(game._v101.selected_id())]
	_area_01_cleared(row)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_close(game)
	game = _open()
	assert_eq(_card(game, "area_02").lock_reason, "Reach Lv.10")
	assert_false(_card(game, "area_02").selectable)
	assert_eq(game.select_area(&"area_02").reason, &"level_gate")
	var button := (_mains[game] as Node).find_child("Area_area_02", true, false) as Button
	assert_true(button.disabled)
	assert_eq(button.text, "LOCKED  ·  REACH LV.10")


func test_farm_and_rematch_in_area_02_count_each_boss_clear_without_a_second_bonus() -> void:
	if not _guard():
		return
	var game := _fresh(null, 15, _both_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_eq([game.director.run.farm, game.director.run.area_id, game.director.run.wave], [true, &"area_02", 15])
	assert_true(_win_until(game, func() -> bool: return game.director.run.cycle == 2))
	assert_eq(int(game._v101.loop_world()["areas"]["area_02"]["boss_clears"]), 1)
	assert_true(game.return_to_menu().accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_eq([game.director.run.area_id, game.director.run.wave], [&"area_02", 21])
	var before := _wallet(game)
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_02"]["boss_clears"]) == 2))
	# One boss roll: at most 240 gold and 64 cogs at Area 02; a bonus would exceed both floors.
	# Area 02 was cleared before, so its promised item was queued on load.
	assert_eq(_milestones(game), ["ms.first_clear_item.area_02", "ms.first_kill.brute", "ms.first_kill.grunt", "ms.first_kill.mire_matron",
		"ms.first_kill.spitter", "ms.first_kill.swarmer"])
	assert_between(_wallet(game).x - before.x - 36, 160, 240) # 36: first Mire Matron kill.
	assert_between(_wallet(game).y - before.y, 48, 64)
	game.step()
	assert_eq(_area(game, "area_02"), {"next_wave": 21, "cleared": true, "boss_clears": 2})


func test_first_clear_pays_currency_once_and_claims_no_item_with_a_full_pack() -> void:
	if not _guard():
		return
	var game := _fresh(null, 15, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["world_progress"]["areas"]["area_02"]["next_wave"] = 21)
	_fill_pack(game)
	_close(game)
	game = _open()
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	var pack: Array = game._v101.selected_row()["inventory"].duplicate()
	var counter: int = int(game._v101.snapshot()["next_item_counter"])
	var before := _wallet(game)
	assert_eq(_milestones(game), [])
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_02")))
	assert_eq(_milestones(game), ["ms.area_clear.area_02", "ms.first_clear_item.area_02", "ms.first_kill.mire_matron"])
	assert_eq(game._v101.selected_row()["loop"]["bounties"]["chest_queue"],
		[{"chest_id": "first_clear_area_02", "band": 2, "source": "milestone"}], "queued, not lost")
	# Milestones of this clear: 270 + 36 gold and 54 cogs.
	assert_between(_wallet(game).x - before.x - 306, 460, 540) # 300 bonus + the boss roll.
	assert_between(_wallet(game).y - before.y - 54, 108, 124) # 60 bonus + the boss roll.
	game.step()
	var row := _stored(game)
	assert_eq(row["inventory"], pack, "The full Pack is untouched.")
	assert_eq(int(game._v101.snapshot()["next_item_counter"]), counter, "No item was issued or claimed.")
	assert_eq(_events.filter(func(event: Dictionary) -> bool:
		return event.get("loot_status") == LootDelivery.STATUS_ADMITTED).size(), 0)

	# The same publication cannot pay twice.
	var paid := _wallet(game)
	var again := game._v101.note_conquest_completion(game.session.attempt_id(), 21,
		[&"area_01", &"area_02"], &"area_02")
	assert_eq(again, Vector2i.ZERO)
	assert_eq(_wallet(game), paid)


func test_an_old_single_area_save_opens_unchanged() -> void:
	if not _guard():
		return
	# What the single-area W2 route wrote: Area 02 listed by the Warden clear, level still low.
	var game := _fresh(null, 7, _area_01_cleared)
	_close(game)
	var path := DIRECTORY + ProfileSaveStore.FILE_NAME
	var hash_before := FileAccess.get_sha256(path)
	game = _open()
	var model := game.get_read_model()
	assert_eq([model.area_id, model.save_notice], ["area_01", ""])
	assert_false(_card(game, "area_02").selectable)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(FileAccess.get_sha256(path), hash_before)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.farm, game.director.run.wave], [&"area_01", true, 20])


func test_a_damaged_world_block_runs_nothing_and_writes_no_progress() -> void:
	if not _guard():
		return
	var game := _fresh(null, 15, _area_01_cleared)
	var runtime := game._v101
	var row: Dictionary = runtime._profile["characters"][String(runtime.selected_id())]
	row["world_progress"]["areas"]["area_02"] = {"next_wave": "broken"}
	var block: Dictionary = row["world_progress"].duplicate(true)
	assert_null(WorldSelectionService.state_from_block(block, AreaCatalog.live()))
	var path := DIRECTORY + ProfileSaveStore.FILE_NAME
	var hash_before := FileAccess.get_sha256(path)
	assert_false(game.select_area(&"area_01").accepted)
	assert_false(game.start_run(runtime.revision()).accepted)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(runtime.note_conquest_completion(int(row["attempt_counter"]), 3, [], &"area_01"), Vector2i.ZERO)
	assert_eq(runtime.loop_world(), block, "Nothing replaced the damaged block.")
	assert_eq(FileAccess.get_sha256(path), hash_before)
