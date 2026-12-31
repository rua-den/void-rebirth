extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## M2.1: five-slot roster, explicit creation and selected-character isolation through the product
## runtime, store and facade. Mock profile data only, inside the runner's disposable namespace.


## A test that stops early must not leave the save blocker behind for the next one.
func after_each() -> void:
	if _owns and DirAccess.dir_exists_absolute(DIRECTORY + "profile.json.tmp"):
		_unblock_saves()
	var w1_route := ProfileSaveStore.V101_DIRECTORY
	if _owns and DirAccess.dir_exists_absolute(w1_route):
		for name: String in DirAccess.get_files_at(w1_route):
			DirAccess.remove_absolute(w1_route + name)
	super.after_each()


func _open(catalog: WorldCatalog = null) -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live() if catalog == null else catalog, null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	game.clock().set_process(false)
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	return game


func _create(game: MvpGame, revision: int = -2) -> Dictionary:
	return game.create_character(game._v101.revision() if revision == -2 else revision)


func _select(game: MvpGame, id: String) -> Dictionary:
	return game.select_character_id(StringName(id), game._v101.revision())


func _text() -> String:
	return FileAccess.get_file_as_string(DIRECTORY + ProfileSaveStore.FILE_NAME)


func _data(game: MvpGame) -> Dictionary:
	return game._v101.snapshot()


func _item_count(game: MvpGame) -> int:
	return game._v101._items.item_ids().size()


func _save(game: MvpGame, candidate: Dictionary) -> void:
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())


## Lv.30 with the Foundation Boss beaten: the existing legal first-advancement prerequisite.
static func _promotable(row: Dictionary) -> void:
	row.level = 30
	row.earned_attribute_points = AttributeAllocation.earned_for(30, AttributeAllocation.BASE)
	row.unspent_attribute_points = row.earned_attribute_points
	_both_cleared(row)
	row.world_progress.areas["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.world_progress.area_unlocks = ["area_01", "area_02", "area_03"]


func _rewards(owner: String) -> Array:
	return _events.filter(func(event: Dictionary) -> bool:
		return event.get("type") == "enemy_reward" and String(event.get("character_id", "")) == owner)


func test_existing_character_keeps_ids_and_four_empty_slots_create_legal_base_rows() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 30, _area_01_cleared)
	var before := _data(game)
	var model := game.get_read_model()
	assert_eq(model.get("roster_slot_limit"), 5)
	assert_eq(model.get("roster_used"), 1)
	assert_eq(before.characters.keys(), ["char_1"], "Opening a profile creates no extra character.")
	var seen: Array = game._v101._items.item_ids()
	for slot: int in range(2, 6):
		var id := "char_%d" % slot
		var result := _create(game)
		assert_true(result.accepted, str(result))
		if not result.accepted:
			return
		var data := _data(game)
		assert_eq(String(game._v101.selected_id()), id, "Creation selects the new character.")
		assert_eq(data.last_character_id, id)
		assert_eq(data.next_character_counter, slot + 1)
		assert_eq(game.app_state, MvpGame.AppState.MENU, "Creation never starts a run.")
		var row: Dictionary = data.characters[id]
		var blank := V101ProfileSaveCodec.new_character(id, int(row.run_seed))
		# Codex discovery of the character's own starters is the only other write.
		for key: String in blank:
			if key not in ["inventory", "collection", "economy"]:
				assert_eq(row[key], blank[key], "%s %s" % [id, key])
		for key: String in ["merchant", "filter", "kills", "pin", "title"]:
			assert_eq(row.economy[key], blank.economy[key], "%s economy.%s" % [id, key])
		assert_eq(row.economy.gear.size(), V101ItemTemplate.TRIAL_FAMILIES.size())
		assert_eq(row.level, 1)
		assert_eq(row.class_id, "base")
		var families: Array = []
		for item_id: StringName in game._v101.inventory_ids():
			assert_does_not_have(seen, item_id, "Starter IDs are never reused.")
			seen.append(item_id)
			families.append(game._v101.item(item_id).template_id())
		assert_eq(families.size(), V101ItemTemplate.TRIAL_FAMILIES.size(), "One trial grant for a new Base.")
		assert_eq(game.get_read_model().roster_used, slot)
	assert_eq(_data(game).characters.char_1, before.characters.char_1, "The existing character is untouched.")
	assert_eq(_item_count(game), 25)
	assert_eq(seen.size(), 25)
	assert_eq(_data(game).next_item_counter, 26)
	for item_id: String in before.item_instances:
		assert_eq(_data(game).item_instances[item_id], before.item_instances[item_id], "Existing item " + item_id)
	var full := _data(game)
	var text := _text()
	var sixth := _create(game)
	assert_false(sixth.accepted)
	assert_eq(sixth.reason, &"roster_full")
	assert_eq(_data(game), full)
	assert_eq(_text(), text, "A refused sixth creation writes nothing.")
	game = _reopen(game)
	assert_eq(_data(game).characters, full.characters)
	assert_eq(game.get_read_model().available_characters.size(), 5)


func test_five_base_slots_and_duplicate_professions_preserve_run_owner() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	assert_true(_create(game).accepted)
	var sword := game._v101.inventory_ids().filter(func(id: StringName) -> bool:
		return game._v101.item(id).template_id() == game._v101.item(&"item_1").template_id())
	assert_eq(sword.size(), 1)
	assert_true(game.equip(sword[0], game._v101.revision()).accepted)
	var seeded := _data(game)
	_promotable(seeded.characters.char_1)
	_promotable(seeded.characters.char_2)
	_save(game, seeded)
	game = _reopen(game)
	for id: String in ["char_1", "char_2"]:
		assert_true(_select(game, id).accepted)
		var other := "char_2" if id == "char_1" else "char_1"
		var untouched: Dictionary = _data(game).characters[other]
		var quote := game.request_first_advancement(StringName(id), &"warrior", game._v101.revision())
		assert_true(quote.accepted, str(quote))
		if not quote.accepted:
			return
		var confirmed := game.confirm_first_advancement(quote.action_id)
		assert_true(confirmed.accepted, str(confirmed))
		assert_eq(_data(game).characters[other], untouched, "Promotion is row-scoped.")
	var promoted := _data(game)
	for id: String in ["char_1", "char_2"]:
		assert_eq(promoted.characters[id].class_id, "warrior")
		assert_eq(promoted.characters[id].rank_id, "rank_1")
	var roster: Array = game.get_read_model().available_characters
	assert_eq(roster.map(func(entry: Dictionary) -> Array: return [entry.character_id, entry.profession]),
		[["char_1", "warrior"], ["char_2", "warrior"]])
	_start(game)
	assert_true(_win_until(game, func() -> bool: return not _rewards("char_2").is_empty()))
	assert_eq(_rewards("char_1"), [], "Only the selected actor earns.")
	assert_true(game.return_to_menu().accepted)
	assert_eq(_data(game).characters.char_1, promoted.characters.char_1)
	assert_ne(_data(game).characters.char_2, promoted.characters.char_2)
	assert_true(_create(game).accepted, "Another character's rank never gates creation.")
	assert_eq(_data(game).characters.char_3.rank_id, "base")
	assert_eq(_data(game).characters.char_3.level, 1)


func test_stale_replayed_creation_and_switching_mint_nothing() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	var revision := game._v101.revision()
	assert_true(_create(game, revision).accepted)
	var data := _data(game)
	var text := _text()
	assert_false(_create(game, revision).accepted, "A replayed command is stale.")
	assert_false(_create(game, -1).accepted)
	assert_eq(_data(game), data)
	assert_eq(_text(), text)
	for repeat: int in 3:
		for id: String in ["char_1", "char_2"]:
			assert_true(_select(game, id).accepted)
	assert_eq(_item_count(game), 10)
	assert_eq(_data(game).next_item_counter, data.next_item_counter)
	assert_eq(_data(game).next_character_counter, data.next_character_counter)
	assert_eq(_data(game).characters, data.characters, "Switching changes only the selection.")
	game = _reopen(game)
	assert_eq(_item_count(game), 10)
	assert_eq(_data(game).characters, data.characters)


## The finite entitlement M2.1 opens, pinned as it behaves today: per new character five bronze
## starters (1 Gold, 1 Cog each) and its own first-salvage milestone. Report changes to the owner.
func test_salvaged_starters_are_never_granted_again() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	var first: Dictionary = _data(game).characters.char_1
	assert_true(_create(game).accepted)
	for item_id: StringName in game._v101.inventory_ids():
		var result := game.salvage_pack_now(item_id, &"char_2", game._v101.revision())
		assert_true(result.accepted, str(result))
		assert_eq([result.get("gold"), result.get("cogs")], [1, 1])
	assert_eq(game._v101.inventory_ids(), [] as Array[StringName])
	assert_eq(_data(game).characters.char_2.wallet, {"gold": "25", "cogs": "5"})
	assert_eq(_data(game).characters.char_1, first)
	var counter: int = _data(game).next_item_counter
	for id: String in ["char_1", "char_2"]:
		assert_true(_select(game, id).accepted)
	game = _reopen(game)
	assert_eq(game._v101.selected_id(), &"char_2")
	assert_eq(game._v101.inventory_ids(), [] as Array[StringName])
	assert_eq(_data(game).next_item_counter, counter)
	assert_eq(_item_count(game), 5, "Only the first character's starters remain.")


func test_starter_catalog_route_creates_through_the_same_checkpoint() -> void:
	if not _guard():
		return
	var diag := ValidationResult.new()
	var catalog := V101W1BattleContent.item_catalog()
	var store := ProfileSaveStore.create_v101(catalog, diag)
	var runtime := V101ProfileRuntime.create(store, catalog, diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return
	assert_true(runtime.initialize(3).has_profile())
	assert_false(runtime.create_character(runtime.revision(), false, 4, ValidationResult.new()),
		"Creation needs the safe menu boundary.")
	assert_true(runtime.create_character(runtime.revision(), true, 4, diag), diag.summary())
	assert_eq(runtime.selected_id(), &"char_2")
	var data := runtime.snapshot()
	assert_eq(data.characters.char_2.run_seed, 4)
	assert_eq(data.characters.char_2.inventory.size(), V101W1BattleContent.FAMILIES.size())
	assert_eq(data.item_instances.size(), 2 * V101W1BattleContent.FAMILIES.size())


func test_failed_save_leaves_roster_and_selection_untouched() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	var before := _data(game)
	var revision := game._v101.revision()
	_block_saves()
	assert_false(_create(game).accepted)
	_unblock_saves()
	assert_eq(_data(game), before)
	assert_eq(game._v101.revision(), revision)
	assert_eq(game._v101.selected_id(), &"char_1")
	assert_eq(_item_count(game), 5)
	assert_true(_create(game).accepted, "The failed attempt consumed no ID.")
	assert_eq(game._v101.selected_id(), &"char_2")
	assert_eq(_data(game).next_character_counter, 3)
	var created := _data(game)
	_block_saves()
	assert_false(_select(game, "char_1").accepted)
	_unblock_saves()
	assert_eq(game._v101.selected_id(), &"char_2")
	assert_eq(_data(game), created)


func test_oversized_roster_keeps_every_row_and_refuses_creation() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	var candidate := _data(game)
	for slot: int in range(2, 7):
		candidate.characters["char_%d" % slot] = V101ProfileSaveCodec.new_character("char_%d" % slot, 40 + slot)
	candidate.next_character_counter = 7
	_save(game, candidate)
	game = _reopen(game)
	assert_eq(game.get_read_model().get("roster_used"), 6)
	assert_eq(game.get_read_model().available_characters.size(), 6)
	var refused := _create(game)
	assert_false(refused.accepted)
	assert_eq(refused.reason, &"roster_full")
	for slot: int in range(1, 7):
		assert_true(_select(game, "char_%d" % slot).accepted)
	assert_eq(_data(game).characters.size(), 6, "No row is discarded.")


func test_run_refuses_roster_commands_and_rewards_stay_with_their_owner() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 30, _area_01_cleared)
	assert_true(_create(game).accepted)
	var wand_owner := _data(game).characters.char_2 as Dictionary
	assert_true(_select(game, "char_1").accepted)
	var before: Dictionary = _data(game).characters.char_1
	_start(game)
	assert_true(_win_until(game, func() -> bool: return not _rewards("char_1").is_empty()))
	var old_step := game.step()
	assert_not_null(old_step)
	assert_false(_create(game).accepted, "The roster changes only at the menu boundary.")
	assert_false(_select(game, "char_2").accepted)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game._v101.selected_id(), &"char_1")
	assert_true(game.return_to_menu().accepted)
	var earned: Dictionary = _data(game).characters.char_1
	var reserve := 0
	for receipt: Dictionary in _rewards("char_1"):
		reserve += int(receipt.exp)
	assert_gt(reserve, 0)
	assert_eq(earned.exp_reserve - before.exp_reserve, reserve, "Earned XP is stored once.")
	assert_eq(_stored_row(game).exp_reserve, earned.exp_reserve)
	assert_true(_select(game, "char_2").accepted)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_null(game.step(), "The next character needs an explicit start.")
	var switched := _data(game)
	assert_eq(switched.characters.char_1, earned)
	assert_eq(switched.characters.char_2, wand_owner)
	var blade: StringName = game._v101.inventory_ids()[0]
	assert_true(game.equip(blade, game._v101.revision()).accepted)
	_start(game)
	var running := _data(game)
	var diag := ValidationResult.new()
	assert_eq(game._v101.apply_conquest_rewards(old_step, game.director, game._player,
		ExpFixtureData.w1_table(), RandomNumberGenerator.new(), diag), [] as Array[Dictionary])
	assert_false(diag.is_valid(), "A step of the previous owner is rejected.")
	var events := _events.size()
	game._on_phase5_pre_spawn(old_step)
	game._on_stepped(old_step)
	assert_eq(_events.size(), events)
	assert_eq(_data(game), running)


func test_roster_commands_are_refused_while_a_run_is_starting() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 1)
	assert_true(_create(game).accepted)
	assert_true(_select(game, "char_1").accepted)
	var nested: Array[Dictionary] = []
	var reenter := func(_event: Dictionary) -> void:
		if nested.is_empty():
			nested.append(_select(game, "char_2"))
			nested.append(_create(game))
	game.event_published.connect(reenter)
	_start(game)
	game.event_published.disconnect(reenter)
	assert_eq(nested.size(), 2, "The start publishes synchronously.")
	for result: Dictionary in nested:
		assert_false(result.accepted, str(result))
	assert_eq(game._v101.selected_id(), &"char_1")
	assert_eq(game._run_character_id, &"char_1")
	assert_eq(_data(game).characters.size(), 2)


func test_switching_settles_no_time_away() -> void:
	if not _guard():
		return
	var game := _fresh(AreaCatalog.live(), 30, _area_01_cleared)
	assert_true(_create(game).accepted)
	var candidate := _data(game)
	_area_01_cleared(candidate.characters.char_2)
	for id: String in ["char_1", "char_2"]:
		for sample: int in 5:
			assert_true(V101ProfileRuntime.Offline.record(candidate.characters[id].offline, "area_01", [900, 90, 90], 600))
	_save(game, candidate)
	game = _reopen(game)
	var rows: Dictionary = _data(game).characters
	var later := int(Time.get_unix_time_from_system()) + 7200
	game._v101.offline.utc_now = func() -> int: return later
	for id: String in ["char_1", "char_2", "char_1"]:
		assert_true(_select(game, id).accepted)
	assert_eq(_data(game).characters, rows)
	assert_eq(_data(game).offline_clock.last_grant_id, "")
