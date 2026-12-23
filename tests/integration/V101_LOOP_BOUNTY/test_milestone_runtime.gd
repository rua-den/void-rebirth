extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## P1-WP10 through the real MvpGame path: grants happen once, in the transaction that earns
## them, and survive a failed save, a cold reopen and a repeated clear.


func test_first_kill_pays_once_and_survives_a_cold_reopen() -> void:
	if not _guard():
		return
	var game := _boot()
	_start(game)
	_kill_until_rewards(game, 1)
	assert_true(_milestones(game).has("ms.first_kill.grunt"))
	assert_eq(_unlock_events("ms.first_kill.grunt"), 1)
	_kill_until_rewards(game, 6)
	assert_eq(_unlock_events("ms.first_kill.grunt"), 1)
	assert_true(game.return_to_menu().accepted)
	var wallet: Dictionary = _row(game)["wallet"]
	var ids: Array = _milestones(game).duplicate()
	game = _reopen(game)
	assert_eq(_row(game)["wallet"], wallet)
	assert_eq(_milestones(game), ids)
	_events.clear()
	_start(game)
	_kill_until_rewards(game, 2)
	assert_eq(_unlock_events("ms.first_kill.grunt"), 0, "never paid again")
	game.return_to_menu()


func test_grant_is_saved_with_its_receipt_or_not_at_all() -> void:
	if not _guard():
		return
	var game := _boot()
	_start(game)
	var before := _stored_row(game)
	_block_saves()
	_kill_until_rewards(game, 1)
	assert_false(game.request_focus_checkpoint().succeeded())
	var during := _stored_row(game)
	assert_eq(during["wallet"], before["wallet"])
	assert_eq(during["collection"], before["collection"])
	_unblock_saves()
	assert_true(game.request_focus_checkpoint().succeeded())
	var after := _stored_row(game)
	assert_eq(after["wallet"], _row(game)["wallet"])
	assert_true(after["collection"]["milestones"].has("ms.first_kill.grunt"))
	game.return_to_menu()


func test_first_area_clear_pays_once_in_the_clear_transaction() -> void:
	if not _guard():
		return
	var game := _boot(30, _boss_next)
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _row(game)["world_progress"]["areas"]["area_01"]["cleared"]))
	assert_true(_milestones(game).has("ms.area_clear.area_01"))
	assert_false(_milestones(game).has("ms.foundation"), "EXT-05: only the Area 03 boss")
	assert_eq(_unlock_events("ms.area_clear.area_01"), 1)
	assert_eq(_unlock_events("ms.foundation"), 0)
	assert_true(game.return_to_menu().accepted)
	var stored := _stored_row(game)
	assert_true(stored["world_progress"]["areas"]["area_01"]["cleared"])
	assert_true(stored["collection"]["milestones"].has("ms.area_clear.area_01"))
	# Rematch of the cleared boss is a new clear, but never a new milestone.
	var gold := _gold(game)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool:
		return int(_row(game)["world_progress"]["areas"]["area_01"]["boss_clears"]) >= 2))
	assert_eq(_unlock_events("ms.area_clear.area_01"), 1)
	assert_true(_gold(game) >= gold)
	game.return_to_menu()


func test_facts_reached_before_the_save_grew_blocks_are_not_paid() -> void:
	if not _guard():
		return
	var game := _boot(20, _area_01_cleared)
	assert_eq(_milestones(game), [])
	_start(game)
	_kill_until_rewards(game, 2)
	for id: String in ["ms.level.10", "ms.level.20", "ms.area_clear.area_01"]:
		assert_false(_milestones(game).has(id), id)
	game.return_to_menu()


func test_first_salvage_pays_with_the_salvage_commit() -> void:
	if not _guard():
		return
	var game := _boot()
	var gold := _gold(game)
	var offer := game.request_pack_salvage(&"item_2", game._v101.selected_id(), game._v101.revision())
	assert_true(offer.accepted, str(offer))
	assert_true(game.confirm_pack_salvage(offer.action_id).accepted)
	assert_true(_milestones(game).has("ms.first_salvage"))
	assert_eq(_gold(game), gold + 1 + 20, "Bronze salvage pays 1, the milestone 20")
	assert_eq(_stored_row(game)["collection"], _row(game)["collection"])
	assert_eq(_unlock_events("ms.first_salvage"), 1)


func test_malformed_collection_block_fails_closed() -> void:
	if not _guard():
		return
	var game := _boot()
	var path := DIRECTORY + "profile.json"
	_close(game)
	var broken := JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	broken["characters"]["char_1"]["collection"] = {"milestones": ["not an id"]}
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	var text := FileAccess.get_file_as_string(path)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	var cold := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(cold)
	cold.host_loop()
	assert_false(cold.initialize().has_profile())
	assert_true(_stored_texts().has(text), "the original bytes are preserved, not repaired")
