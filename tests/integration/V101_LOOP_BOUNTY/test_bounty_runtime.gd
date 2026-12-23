extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## P1-WP09 through the real MvpGame path: board draw, receipt progress, the claim transaction
## and its failures. Card contents are set on the stored save (mockup data) where an oracle
## needs a particular template.


func _card(serial: int, template: String, target: int, progress: int = 0, params: Dictionary = {},
		area: String = "area_01") -> Dictionary:
	return {"bounty_id": "bty_%d" % serial, "template": template, "area": area, "params": params,
		"progress": progress, "target": target, "state": "complete" if progress == target else "active",
		"reward": {"gold": 100, "cogs": 20}}


static func _seed_board(row: Dictionary, cards: Array, extra: Dictionary = {}) -> void:
	var block: Dictionary = row["loop"]["bounties"]
	block["serial"] = 9
	block["active"] = cards
	block.merge(extra, true)


func _board_edit(cards: Array, extra: Dictionary = {}) -> Callable:
	return func(row: Dictionary) -> void: _seed_board(row, cards, extra)


func _block(game: MvpGame) -> Dictionary:
	return _row(game)["loop"]["bounties"]


func _command(game: MvpGame, operation: StringName, id: String) -> Dictionary:
	return game.bounty_command(operation, id, game._v101.selected_id(), game._v101.revision())


func _three_done() -> Array:
	return [_card(1, "salvager", 3, 3), _card(2, "unbroken", 5, 5), _card(3, "prospector", 30, 30)]


func test_first_start_draws_the_board_once_and_keeps_it_across_reopen() -> void:
	if not _guard():
		return
	var game := _boot()
	assert_eq(_block(game)["active"], [], "opening the game draws nothing")
	_start(game)
	assert_eq(_block(game)["active"].size(), 3)
	assert_eq(_block(game)["active"][0]["template"], "armory_trial")
	assert_eq(_stored_row(game)["loop"]["bounties"]["active"], _block(game)["active"])
	assert_true(game.return_to_menu().accepted)
	var block := _block(game).duplicate(true)
	game = _reopen(game)
	assert_eq(_block(game), block)


func test_kill_receipts_advance_once_and_are_saved_with_the_reward() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "hunt_area", 500), _card(2, "prospector", 30000),
		_card(3, "experience", 5000000)]))
	_start(game)
	var gold := _gold(game)
	_kill_until_rewards(game, 7)
	var receipts := _events.filter(func(event: Dictionary) -> bool: return event.get("type") == "enemy_reward")
	var exp := 0
	var coins := 0
	for receipt: Dictionary in receipts:
		exp += int(receipt["exp"])
		coins += int(receipt.get("wallet_credit", {}).get("gold", 0))
	var cards: Array = _block(game)["active"]
	assert_eq(cards[0]["progress"], receipts.size())
	assert_eq(cards[1]["progress"], coins)
	assert_eq(cards[2]["progress"], exp)
	assert_true(_gold(game) >= gold)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"], _block(game))


func test_progress_is_lost_with_its_receipt_when_the_save_fails_and_is_never_doubled() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "hunt_area", 500), _card(2, "unbroken", 50),
		_card(3, "experience", 5000000)]))
	_start(game)
	_block_saves()
	_kill_until_rewards(game, 3)
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_eq(_stored_row(game)["loop"]["bounties"]["active"][0]["progress"], 0)
	assert_eq(_stored_row(game)["reward_claim_ids"], [])
	_unblock_saves()
	assert_true(game.request_focus_checkpoint().succeeded())
	var stored := _stored_row(game)
	assert_eq(stored["loop"]["bounties"]["active"][0]["progress"], _count_events("enemy_reward"))
	game = _reopen(game)
	assert_eq(_block(game)["active"][0]["progress"], stored["loop"]["bounties"]["active"][0]["progress"])


func test_waves_count_and_a_death_resets_the_streak() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "unbroken", 5), _card(2, "frontier", 5, 0, {"wave": 6, "from": 1}),
		_card(3, "salvager", 3)]))
	_start(game)
	assert_true(_win_until(game, func() -> bool: return _block(game)["active"][0]["progress"] >= 2))
	assert_eq(_block(game)["active"][1]["progress"], _block(game)["active"][0]["progress"])
	_die(game)
	assert_eq(_block(game)["active"][0]["progress"], 0)
	assert_eq(_block(game)["active"][1]["progress"], 2, "the frontier keeps what was reached")


func test_boss_clear_and_the_existing_rematch_finish_a_boss_bounty() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		_seed_board(row, [_card(1, "boss_slayer", 1), _card(2, "salvager", 3), _card(3, "prospector", 30000)]))
	assert_true(game.get_read_model()["bounty_board"]["cards"][0]["rematch"])
	assert_true(game.select_area(&"area_01").accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return _block(game)["active"][0]["state"] == "complete"))


func test_salvage_progress_is_part_of_the_salvage_commit() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "salvager", 3), _card(2, "unbroken", 5),
		_card(3, "prospector", 30)]))
	var offer := game.request_pack_salvage(&"item_2", game._v101.selected_id(), game._v101.revision())
	assert_true(game.confirm_pack_salvage(offer.action_id).accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"]["active"][0]["progress"], 1)


func test_claim_is_durable_once_and_rejects_stale_or_repeated_commands() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit(_three_done()))
	var goals: Dictionary = game.get_read_model()["loop_goals"]
	assert_eq(goals["claimable_bounty"]["id"], "bty_1")
	var gold := _gold(game)
	var revision := game._v101.revision()
	assert_false(game.bounty_command(&"claim", "bty_1", &"char_9", revision).accepted, "wrong character")
	assert_true(game.bounty_command(&"claim", "bty_1", game._v101.selected_id(), revision).accepted)
	assert_eq(_gold(game), gold + 100)
	assert_false(game.bounty_command(&"claim", "bty_1", game._v101.selected_id(), revision).accepted, "stale")
	assert_false(_command(game, &"claim", "bty_1").accepted, "already claimed")
	assert_eq(_gold(game), gold + 100)
	game = _reopen(game)
	assert_eq(_gold(game), gold + 100)
	assert_eq(_block(game)["claimed_ids"], ["bty_1"])
	assert_eq(_block(game)["active"].size(), 3)
	assert_false(_command(game, &"claim", "bty_1").accepted)


func test_failed_claim_save_changes_nothing_and_retries_once() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit(_three_done(), {"claimed_total": 4, "claimed_ids": []}))
	var gold := _gold(game)
	var before := _block(game).duplicate(true)
	_block_saves()
	assert_false(_command(game, &"claim", "bty_1").accepted)
	assert_eq(_block(game), before)
	assert_eq(_gold(game), gold)
	assert_eq(_count_events("bounty_claimed"), 0)
	_unblock_saves()
	assert_true(_command(game, &"claim", "bty_1").accepted)
	assert_eq(_gold(game), gold + 100)
	assert_eq(_block(game)["claimed_total"], 5)
	assert_eq(_block(game)["chest_queue"].size(), 1)
	assert_eq(_count_events("bounty_claimed"), 1)


func test_reroll_costs_25_gold_and_needs_them() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "salvager", 3), _card(2, "unbroken", 5),
		_card(3, "prospector", 30)]))
	assert_false(_command(game, &"reroll", "bty_1").accepted, "no gold")
	var candidate := game._v101.snapshot()
	candidate["characters"]["char_1"]["wallet"]["gold"] = "30"
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	assert_true(_command(game, &"reroll", "bty_1").accepted)
	assert_eq(_gold(game), 5)
	assert_false(_block(game)["active"][0]["template"] == "salvager")
	assert_eq(_block(game)["last_rerolled_id"], "salvager")
	assert_eq(_stored_row(game)["loop"]["bounties"], _block(game))


func _chests(count: int) -> Array:
	var out: Array = []
	for index: int in count:
		out.append({"chest_id": "chest_%d" % (index + 1), "band": 1, "source": "bounty"})
	return out


func test_chest_opens_into_one_silver_item_exactly_once() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "salvager", 3), _card(2, "unbroken", 5),
		_card(3, "prospector", 30)], {"chest_queue": _chests(5), "chest_serial": 5, "pending_chests": 1}))
	_block_saves()
	assert_false(_command(game, &"open_chest", "chest_1").accepted)
	assert_eq(_block(game)["chest_queue"].size(), 5)
	assert_eq(game._v101.inventory_ids().size(), 4)
	_unblock_saves()
	assert_true(_command(game, &"open_chest", "chest_1").accepted)
	var pack := game._v101.inventory_ids()
	assert_eq(pack.size(), 5)
	assert_eq(game._v101.item(pack.back()).quality_id(), &"silver")
	assert_eq(_block(game)["chest_queue"].size(), 5, "the waiting chest took the free place")
	assert_eq(_block(game)["pending_chests"], 0)
	assert_eq(_block(game)["chest_queue"].back()["chest_id"], "chest_6")
	assert_false(_command(game, &"open_chest", "chest_1").accepted)
	assert_true(_milestones(game).has("ms.first_silver"))
	var item := String(pack.back())
	game = _reopen(game)
	assert_eq(game._v101.inventory_ids().size(), 5)
	assert_eq(String(game._v101.inventory_ids().back()), item)


func test_full_pack_keeps_the_chest_queued() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit(_three_done(), {"chest_queue": _chests(1), "chest_serial": 1}))
	var candidate := game._v101.snapshot()
	var row: Dictionary = candidate["characters"]["char_1"]
	while row["inventory"].size() < V101ProfileItems.PACK_CAPACITY:
		var id := "item_%d" % int(candidate["next_item_counter"])
		var copy: Dictionary = candidate["item_instances"]["item_2"].duplicate(true)
		copy["instance_id"] = id
		candidate["item_instances"][id] = copy
		row["inventory"].append(id)
		candidate["next_item_counter"] = int(candidate["next_item_counter"]) + 1
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	var before := _block(game).duplicate(true)
	assert_true(game.get_read_model()["bounty_board"]["pack_full"])
	assert_false(_command(game, &"open_chest", "chest_1").accepted)
	assert_eq(_block(game), before)
	assert_true(game.last_message.contains("Pack full"), game.last_message)


func test_return_to_menu_and_tenth_cycle_auto_claim_use_the_same_claim() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		_seed_board(row, _three_done()))
	assert_true(game.select_area(&"area_01").accepted)
	_start(game)
	var gold := _gold(game)
	game._v101.auto_claim_bounties()
	assert_eq(_block(game)["claimed_total"], 3)
	assert_true(_gold(game) >= gold + 300)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"], _block(game))
	assert_eq(_block(game)["claimed_total"], 3, "nothing is claimed twice")


func test_each_character_keeps_its_own_board() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit(_three_done()))
	var candidate := game._v101.snapshot()
	var other: Dictionary = V101ProfileSaveCodec.new_character("char_2", 41)
	candidate["characters"]["char_2"] = other
	candidate["next_character_counter"] = 3
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	var first := _block(game).duplicate(true)
	assert_true(game.select_character_id(&"char_2", game._v101.revision()).accepted)
	assert_false(game.bounty_command(&"claim", "bty_1", &"char_1", game._v101.revision()).accepted)
	assert_true(_command(game, &"draw", "").accepted)
	assert_eq(_block(game)["active"].size(), 3)
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted)
	assert_eq(_block(game), first)


func test_malformed_board_fails_closed() -> void:
	if not _guard():
		return
	var game := _boot()
	var candidate := game._v101.snapshot()
	_close(game)
	candidate["characters"]["char_1"]["loop"]["bounties"]["active"] = [_card(1, "salvager", 3)]
	var text := JSON.stringify(candidate)
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	var file := FileAccess.open(DIRECTORY + "profile.json", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var runtime := V101W2RewardComposer.create_approved(ValidationResult.new())
	var cold := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(cold)
	cold.host_loop()
	assert_false(cold.initialize().has_profile())
	assert_true(_stored_texts().has(text))


static func _make_rank1(row: Dictionary) -> void:
	row["class_id"] = "warrior"
	row["rank_id"] = "rank_1"
	row["level"] = 30
	row["earned_attribute_points"] = AttributeAllocation.earned_for(30, &"rank_1")
	row["unspent_attribute_points"] = row["earned_attribute_points"]
	_area_01_cleared(row)


func test_rank_one_claims_and_opens_what_is_left_and_draws_replacements() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_seed_board(row, _three_done(), {"chest_queue": _chests(1), "chest_serial": 1})
		_make_rank1(row))
	var model := game.get_read_model()
	assert_false(game._v101.has_selected_base())
	assert_eq(model["loop_goals"]["claimable_bounty"]["id"], "bty_1")
	assert_true(model["bounty_board"]["can_reroll"])
	assert_false(model["milestones"].is_empty())
	var gold := _gold(game)
	assert_true(_command(game, &"claim", "bty_1").accepted, game.last_message)
	assert_eq(_gold(game), gold + 100)
	assert_ne(_block(game)["active"][0]["template"], BountyBoard.SPENT)
	assert_eq(_block(game)["active"].size(), 3)
	assert_false(_command(game, &"claim", "bty_1").accepted)
	assert_false(_command(game, &"claim", _block(game)["active"][0]["bounty_id"]).accepted)
	assert_true(_command(game, &"reroll", _block(game)["active"][0]["bounty_id"]).accepted)
	assert_true(_command(game, &"open_chest", "chest_1").accepted, game.last_message)
	assert_eq(_block(game)["chest_queue"], [])
	var block := _block(game).duplicate(true)
	assert_true(_command(game, &"draw", "").accepted)
	assert_eq(_block(game), block)
	game = _reopen(game)
	assert_eq(_block(game), block)


## A loop write the codec refuses (here a counter pushed past the safe integer range) is dropped;
## the kill rewards are published and saved all the same.
func test_refused_loop_write_keeps_the_kill_rewards() -> void:
	if not _guard():
		return
	var game := _boot(1, _board_edit([_card(1, "multi_kill", 5, 0, {"attempt": 1,
		"tick": SaveWireNumbers.MAX_SAFE_INTEGER, "count": SaveWireNumbers.MAX_SAFE_INTEGER}),
		_card(2, "hunt_area", 500), _card(3, "prospector", 30000)]))
	_start(game)
	_kill_until_rewards(game, 2)
	assert_eq(_block(game)["active"][1]["progress"], 0, "the refused write is dropped whole")
	assert_eq(_row(game)["reward_claim_ids"].size(), _count_events("enemy_reward"))
	assert_eq(_milestones(game), [], "no milestone is recorded without its board")
	assert_true(game.return_to_menu().accepted, game.last_message)
	assert_gte(_stored_row(game)["exp"] + _stored_row(game)["level"] * 1000000, 1000000 + 100)
