extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## The guaranteed Silver item of the Area 02 and 03 first clears (WORLD_AND_LOOT 3.2, 3.3, 5.8,
## 5.9): queued with its marker exactly once, opened into one item. Mockup save data.

const AREA_02_CHEST := {"chest_id": "first_clear_area_02", "band": 2, "source": "milestone"}
const AREA_03_CHEST := {"chest_id": "first_clear_area_03", "band": 3, "source": "milestone"}


static func _cleared_through(row: Dictionary, last: int) -> void:
	_area_01_cleared(row)
	var unlocks: Array = ["area_01"]
	for number: int in range(2, last + 1):
		unlocks.append("area_%02d" % number)
		row["world_progress"]["areas"]["area_%02d" % number] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row["world_progress"]["area_unlocks"] = unlocks


func _queue(game: MvpGame) -> Array:
	return _row(game)["loop"]["bounties"]["chest_queue"]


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
	assert_eq(game.get_read_model()["loop_goals"]["first_clear_items"], [])


func test_an_earlier_clear_is_queued_once_and_opens_into_one_silver_item() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 3))
	assert_eq(_queue(game), [AREA_02_CHEST, AREA_03_CHEST])
	assert_eq(_markers(game), ["ms.first_clear_item.area_02", "ms.first_clear_item.area_03"])
	assert_eq(game.get_read_model()["loop_goals"]["unopened_chests"], 2)
	assert_eq(game.get_read_model()["bounty_board"]["chests"][0]["label"], "Hollow Marsh first clear")
	assert_eq(_stored_row(game)["loop"]["bounties"]["chest_queue"], [], "loading writes nothing by itself")

	game = _reopen(game) # Killed before any write: derived again, not doubled.
	assert_eq(_queue(game), [AREA_02_CHEST, AREA_03_CHEST])

	_block_saves()
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_eq(_queue(game).size(), 2)
	assert_eq(game._v101.inventory_ids().size(), 4)
	_unblock_saves()
	assert_true(_open_chest(game, "first_clear_area_02").accepted, game.last_message)
	assert_eq(game._v101.inventory_ids().size(), 5)
	var item: StringName = game._v101.inventory_ids().back()
	assert_eq(game._v101.item(item).quality_id(), &"silver")
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_eq(_stored_row(game)["loop"]["bounties"]["chest_queue"], [AREA_03_CHEST])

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
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_eq(_queue(game), [AREA_02_CHEST])
	assert_true(game.last_message.contains("Pack full"), game.last_message)


func test_a_full_queue_only_delays_the_item() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void:
		_cleared_through(row, 3)
		row["loop"]["bounties"]["chest_queue"] = _bounty_chests(4)
		row["loop"]["bounties"]["chest_serial"] = 4)
	assert_eq(_queue(game).size(), 5)
	assert_eq(_queue(game).back(), AREA_02_CHEST)
	var goals: Dictionary = game.get_read_model()["loop_goals"]
	assert_eq(goals["unopened_chests"], 6)
	assert_eq(goals["first_clear_items"], [{"area_id": "area_02", "state": "queued"},
		{"area_id": "area_03", "state": "waiting"}])
	assert_eq(game.get_read_model()["bounty_board"]["first_clear_waiting"], ["Bone Quarry"])
	assert_eq(_markers(game), ["ms.first_clear_item.area_02"], "no marker without its chest")
	assert_true(_open_chest(game, "chest_1").accepted, game.last_message)
	assert_eq(_queue(game).back(), AREA_03_CHEST)
	game = _reopen(game)
	assert_eq(_queue(game).size(), 5)
	assert_eq(_markers(game).size(), 2)


func test_each_character_is_owed_its_own_items() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary) -> void: _cleared_through(row, 2))
	var candidate := game._v101.snapshot()
	candidate["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 41)
	candidate["next_character_counter"] = 3
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	game = _reopen(game)
	assert_true(game.select_character_id(&"char_2", game._v101.revision()).accepted)
	assert_eq(_queue(game), [])
	assert_false(_open_chest(game, "first_clear_area_02").accepted)
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted)
	assert_eq(_queue(game), [AREA_02_CHEST])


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
