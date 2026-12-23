extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## The guaranteed Silver item of the Area 02 and 03 first clears (WORLD_AND_LOOT 3.2, 3.3, 5.8,
## 5.9): queued with its marker exactly once, opened into one item. A save that cleared an area
## on an earlier build is only listed as openable until a command writes it. Mockup save data.

const AREA_02_CHEST := {"chest_id": "first_clear_area_02", "band": 2, "source": "milestone"}
const AREA_03_CHEST := {"chest_id": "first_clear_area_03", "band": 3, "source": "milestone"}


static func _cleared_through(row: Dictionary, last: int) -> void:
	_area_01_cleared(row)
	var unlocks: Array = ["area_01"]
	for number: int in range(2, last + 1):
		unlocks.append("area_%02d" % number)
		row["world_progress"]["areas"]["area_%02d" % number] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row["world_progress"]["area_unlocks"] = unlocks


## The file as it is: an in-memory change must not leak into a fixture.
func _stored_profile(game: MvpGame) -> Dictionary:
	var diag := ValidationResult.new()
	var primary := game.profile_store.capture_verified_v101_primary(diag)
	assert_not_null(primary, diag.summary())
	return {} if primary == null else primary.data()


func _queue(game: MvpGame) -> Array:
	return _row(game)["loop"]["bounties"]["chest_queue"]


## The chests the panel offers, including owed ones that no write has queued yet.
func _listed(game: MvpGame) -> Array:
	return game.get_read_model()["bounty_board"]["chests"].map(
		func(chest: Dictionary) -> String: return chest["chest_id"])


## The owner route with the Rank I capability, over the same disposable save.
func _reopen_ranked(game: MvpGame) -> MvpGame:
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var ranked := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(ranked)
	assert_true(ranked.host_loop())
	var opened := ranked.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	ranked.clock().set_process(false)
	return ranked


func _assert_nothing_to_write(game: MvpGame) -> void:
	assert_false(game._v101.has_checkpoint_changes(), "loading or selecting changes nothing")
	assert_eq(game._v101.durable_revision(), game._v101.revision())


func _markers(game: MvpGame) -> Array:
	return _milestones(game).filter(func(id: String) -> bool: return id.begins_with("ms.first_clear_item."))


func _open_chest(game: MvpGame, chest_id: String) -> Dictionary:
	return game.bounty_command(&"open_chest", chest_id, game._v101.selected_id(), game._v101.revision())


static func _bounty_chests(count: int) -> Array:
	var out: Array = []
	for index: int in count:
		out.append({"chest_id": "chest_%d" % (index + 1), "band": 1, "source": "bounty"})
	return out


func test_area_01_owes_nothing() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _area_01_cleared(row))
	assert_eq(_queue(game), [])
	assert_eq(_markers(game), [])
	assert_eq(_listed(game), [])
	assert_eq(game.get_read_model()["loop_goals"]["first_clear_items"], [])


func test_an_earlier_clear_is_listed_once_and_opens_into_one_silver_item() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 3))
	_assert_nothing_to_write(game)
	assert_eq(_queue(game), [])
	assert_eq(_markers(game), [])
	assert_eq(_listed(game), ["first_clear_area_02", "first_clear_area_03"])
	assert_eq(game.get_read_model()["loop_goals"]["unopened_chests"], 2)
	assert_eq(game.get_read_model()["bounty_board"]["chests"][0]["label"], "Hollow Marsh first clear")
	assert_eq(_stored_row(game)["loop"]["bounties"]["chest_queue"], [], "loading writes nothing by itself")

	game = _reopen(game) # Killed before any write: derived again, not doubled.
	assert_eq(_listed(game), ["first_clear_area_02", "first_clear_area_03"])

	_block_saves()
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	_assert_nothing_to_write(game)
	assert_eq(_listed(game).size(), 2)
	assert_eq(game._v101.inventory_ids().size(), 4)
	_unblock_saves()
	assert_true(_open_chest(game, "first_clear_area_02").accepted, game.last_message)
	assert_eq(game._v101.inventory_ids().size(), 5)
	var item: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(item).quality_id(), &"silver")
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"]["chest_queue"], [AREA_03_CHEST])
	assert_eq(_markers(game), ["ms.first_clear_item.area_02", "ms.first_clear_item.area_03"])

	game = _reopen(game) # Killed after the open.
	assert_eq(_queue(game), [AREA_03_CHEST])
	assert_eq(game._v101.inventory_ids().size(), 5)
	assert_true(_open_chest(game, "first_clear_area_03").accepted, game.last_message)
	game = _reopen(game)
	assert_eq(_queue(game), [])
	assert_eq(game._v101.inventory_ids().size(), 6)


func test_a_full_pack_keeps_the_item_queued() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 2))
	var candidate := _stored_profile(game)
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
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_true(game.last_message.contains("Pack full"), game.last_message)
	_assert_nothing_to_write(game)
	assert_eq(_listed(game), ["first_clear_area_02"])
	assert_eq(_markers(game), [])
	game = _reopen(game)
	assert_eq(_listed(game), ["first_clear_area_02"], "still owed")


func test_a_full_queue_only_delays_the_item() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_cleared_through(row, 3)
		row["loop"]["bounties"]["chest_queue"] = _bounty_chests(4)
		row["loop"]["bounties"]["chest_serial"] = 4)
	_assert_nothing_to_write(game)
	assert_eq(_listed(game), ["chest_1", "chest_2", "chest_3", "chest_4", "first_clear_area_02"])
	var goals: Dictionary = game.get_read_model()["loop_goals"]
	assert_eq(goals["unopened_chests"], 6)
	assert_eq(goals["first_clear_items"], [{"area_id": "area_02", "state": "queued"},
		{"area_id": "area_03", "state": "waiting"}])
	assert_eq(game.get_read_model()["bounty_board"]["first_clear_waiting"], ["Bone Quarry"])
	assert_eq(_markers(game), [])
	assert_true(_open_chest(game, "chest_1").accepted, game.last_message)
	assert_eq(_queue(game).back(), AREA_03_CHEST)
	game = _reopen(game)
	assert_eq(_queue(game).size(), 5)
	assert_eq(_markers(game).size(), 2)


func test_each_character_is_owed_its_own_items() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 2))
	var candidate := _stored_profile(game)
	candidate["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 41)
	candidate["next_character_counter"] = 3
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	assert_true(game.select_character_id(&"char_2", game._v101.revision()).accepted)
	assert_eq(_listed(game), [])
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted)
	_assert_nothing_to_write(game)
	assert_eq(_listed(game), ["first_clear_area_02"])


## R2: a clear made on an earlier build must not hold the Rank I choice behind an unsaved chest.
func test_an_earlier_clear_leaves_the_rank_choice_eligible_after_load_and_switch() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 2))
	var candidate := _stored_profile(game)
	candidate["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 41)
	candidate["next_character_counter"] = 3
	candidate["last_character_id"] = "char_2"
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen_ranked(game)
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted)
	assert_eq(game._v101.first_advancement_status().get("reason"), &"eligible", "after a switch")
	_assert_nothing_to_write(game)
	game = _reopen_ranked(game)
	var status := game._v101.first_advancement_status()
	assert_eq(status.get("reason"), &"eligible", "after a load")
	assert_eq(status.get("foundation"), &"durable_clear")
	_assert_nothing_to_write(game)
	var diag := ValidationResult.new()
	var offer := game._v101.prepare_first_advancement(&"char_1", &"warrior", game._v101.revision(), true, diag)
	assert_not_null(offer, diag.summary())
	if offer == null:
		return
	assert_true(game._v101.confirm_first_advancement(offer, true, diag), diag.summary())
	assert_eq(_listed(game), ["first_clear_area_02"], "the item is still owed after the choice")


## R1: a Rank I save made on the earlier build, with Area 02 already cleared.
func test_a_rank_one_save_with_an_earlier_clear_reloads_clean_and_opens_it_once() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_cleared_through(row, 2)
		row["class_id"] = "warrior"
		row["rank_id"] = "rank_1")
	for reload: int in 2:
		game = _reopen_ranked(game)
		_assert_nothing_to_write(game)
		var status := game._v101.first_advancement_status()
		assert_eq(status.get("reason"), &"already_specialized", "reload %d" % reload)
		assert_true(status.get("verified_primary"), "the Base selector needs a verified primary")
		assert_eq(_listed(game), ["first_clear_area_02"])
	assert_true(_open_chest(game, "first_clear_area_02").accepted, game.last_message)
	_assert_nothing_to_write(game)
	assert_eq(game._v101.inventory_ids().size(), 5)
	game = _reopen_ranked(game)
	assert_eq(_listed(game), [])
	assert_eq(_queue(game), [])
	assert_eq(_markers(game), ["ms.first_clear_item.area_02"])
	assert_eq(game._v101.inventory_ids().size(), 5)
	assert_false(_open_chest(game, "first_clear_area_02").accepted)


## The clear itself: chest, marker and clear are saved together, and Farm never adds another.
func test_the_clear_queues_the_item_and_clearing_again_adds_nothing() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_area_01_cleared(row)
		row["world_progress"]["areas"]["area_02"] = {"next_wave": 21, "cleared": false, "boss_clears": 0})
	var attempt := game._v101.selected_attempt_counter()
	game._v101.note_conquest_completion(attempt, 21, [&"area_01", &"area_02", &"area_03"], &"area_02")
	assert_eq(_queue(game), [AREA_02_CHEST])
	assert_eq(_stored_row(game)["loop"]["bounties"]["chest_queue"], [], "killed now, the clear is lost with it")
	var lost := _reopen(game)
	assert_eq(_queue(lost), [])
	assert_eq(_markers(lost), [])
	lost._v101.note_conquest_completion(attempt, 21, [&"area_01", &"area_02", &"area_03"], &"area_02")
	assert_true(lost._v101.checkpoint_current().succeeded())
	game = _reopen(lost)
	assert_eq(_queue(game), [AREA_02_CHEST])
	assert_eq(_row(game)["world_progress"]["areas"]["area_02"]["cleared"], true)
	assert_true(_open_chest(game, "first_clear_area_02").accepted, game.last_message)
	game._v101.note_conquest_completion(game._v101.selected_attempt_counter(), 21,
		[&"area_01", &"area_02", &"area_03"], &"area_02")
	assert_eq(_queue(game), [], "a boss rematch or Farm clear adds nothing")
