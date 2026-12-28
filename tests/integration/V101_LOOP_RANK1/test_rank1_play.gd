extends GutTest
## W3-05 (V101-D54): a promoted character plays Areas 01-03 with its career weapon through the
## real rewarded runtime. Mockup profile data only.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
const RESERVE: int = 12500
const ClassPicker := preload("res://game/presentation/screens/classes/class_picker.gd")
const CAREERS: Dictionary = {&"warrior": &"sword", &"archer": &"slingshot", &"wizard": &"wand",
	&"brawler": &"gloves", &"assassin": &"dagger"}

var _owns := false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	return true


func after_each() -> void:
	_close()
	if not _owns:
		return
	_wipe()
	_owns = false


func _close() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()


func _wipe() -> void:
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)


func _open() -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	game.host_loop()
	runtime.offline.utc_now = func(): return 1900000000
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	game.clock().set_process(false)
	return game


func _reopen() -> MvpGame:
	_close()
	return _open()


## Writes an edited copy of the current profile and reopens on it.
func _edit(game: MvpGame, change: Callable) -> MvpGame:
	var data := game._v101.snapshot()
	change.call(data["characters"]["char_1"])
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _reopen()


func _weapon(game: MvpGame, family: StringName) -> StringName:
	for row: Dictionary in game._v101.menu_projection()["inventory"]:
		if row["weapon_family"] == String(family):
			return StringName(row["item_instance_id"])
	return &""


## A Base Lv.30 with its class weapon and the Foundation credit, promoted through the menu commands.
func _promote(profession: StringName) -> MvpGame:
	var game := _open()
	var weapon := _weapon(game, CAREERS[profession])
	assert_true(game.equip(weapon, game._v101.revision()).accepted, game.last_message)
	game = _edit(game, func(row: Dictionary) -> void:
		row["level"] = 30
		row["exp"] = 0
		row["exp_reserve"] = RESERVE
		row["earned_attribute_points"] = 145
		row["unspent_attribute_points"] = 145
		var world: Dictionary = row["world_progress"]
		for id: String in ["area_01", "area_02", "area_03"]:
			world["areas"][id] = {"next_wave": 30 if id == "area_01" else 21, "cleared": true, "boss_clears": 1}
		world["area_unlocks"] = ["area_01", "area_02", "area_03"]
		world["foundation_complete"] = true
		row["mastery_by_family"] = {"sword": 7, "wand": 23})
	var offer := game.request_first_advancement(HERO, profession, game._v101.revision())
	assert_true(offer.get("accepted", false), str(offer))
	assert_true(game.confirm_first_advancement(offer.get("action_id", 0)).accepted, game.last_message)
	assert_eq(game._v101.selected_row()["rank_id"], "rank_1")
	return game


func _stats(game: MvpGame) -> Dictionary:
	return game.get_read_model()["stats"]


func _live(game: MvpGame) -> ActorCombatState:
	return game.session.host().actor_state(game.director.player)


func _start(game: MvpGame) -> bool:
	var started := game.start_run(game._v101.revision())
	assert_true(started.accepted, "%s %s" % [started, game.last_message])
	game.clock().set_process(false)
	return started.accepted


func _step_until(game: MvpGame, done: Callable, limit: int = 5400) -> bool:
	for ignored: int in limit:
		if done.call():
			return true
		if game.step() == null:
			break
	return done.call()


func test_every_career_promotes_starts_gains_level_31_saves_reopens_and_continues() -> void:
	if not _guard():
		return
	for profession: StringName in CAREERS:
		var family: StringName = CAREERS[profession]
		var game := _promote(profession)
		var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), AttributeAllocation.RANK_1)
		game = _edit(game, func(row: Dictionary) -> void: row["exp"] = table.exp_to_next(30) - 1)
		var model := game.get_read_model()
		assert_eq([model["class_id"], model["rank_id"], model["profession"]],
			["base", "rank_1", String(profession)])
		assert_eq(model["exp_to_next"], 115500)
		assert_true(model["can_start"], str(profession))
		var bank: Dictionary = game._v101.selected_row()["mastery_by_family"].duplicate()
		var menu := _stats(game)
		if not _start(game):
			return
		assert_eq(_stats(game), menu, "menu equals live: " + profession)
		assert_eq(game.session.host().equipped_weapon_active_status(game.director.player).get("family"), family)
		assert_true(_step_until(game, func() -> bool: return int(game._v101.selected_row()["level"]) == 31),
			"no level 31 for " + profession)
		var row := game._v101.selected_row()
		assert_eq(row["earned_attribute_points"], 152)
		assert_eq(row["unspent_attribute_points"], 152, "145 refunded and 7 for Lv.31")
		assert_eq(row["skill_points"], 1)
		assert_eq(row["exp_reserve"], RESERVE, "the banked reserve stays banked")
		assert_gt(int(row["mastery_by_family"].get(String(family), 0)), int(bank.get(String(family), 0)),
			"career mastery advances: " + profession)
		for other: String in bank:
			if other != String(family):
				assert_eq(row["mastery_by_family"][other], bank[other], "frozen " + other)
		var live := MvpCombatReadModel.typed_stats(_live(game).final_stats())
		assert_true(game.return_to_menu().accepted, game.last_message)
		assert_eq(_stats(game), live, "menu equals live after the level: " + profession)
		var accepted := game._v101.snapshot()
		game = _reopen()
		assert_eq(game._v101.snapshot(), accepted)
		var exp := int(game._v101.selected_row()["exp"])
		if not _start(game):
			return
		assert_true(_step_until(game, func() -> bool: return int(game._v101.selected_row()["exp"]) > exp))
		assert_true(game.return_to_menu().accepted, game.last_message)
		_close()
		_wipe()


func test_the_warrior_core_passive_counts_in_the_menu_and_in_the_run() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	# Growth alone is 452; Iron Will (+5% Max HP) makes 474.
	assert_eq(_stats(game)["max_hp"], 474)
	if not _start(game):
		return
	assert_eq(_live(game).max_hp(), 474)
	assert_eq(_live(game).hp(), 474)
	assert_eq(_stats(game)["max_hp"], 474)
	assert_true(game.return_to_menu().accepted)
	var weapon := StringName(game._v101.equipped_items()[&"weapon"])
	assert_true(game.unequip(&"weapon", game._v101.revision()).accepted, game.last_message)
	assert_eq(_stats(game)["max_hp"], 474, "the unarmed menu keeps the core")
	assert_true(game.equip(weapon, game._v101.revision()).accepted, game.last_message)


func test_menu_commands_and_the_off_career_rules() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	var sword := StringName(game._v101.equipped_items()[&"weapon"])
	var wand := _weapon(game, &"wand")
	assert_false(game.equip(wand, game._v101.revision()).accepted, "a wand is not a Warrior weapon")
	assert_eq(game._v101.equipped_items()[&"weapon"], sword)
	var before := int(_stats(game)["max_hp"])
	assert_true(game.allocate_base_attribute(&"vit", HERO, game._v101.revision()).accepted, game.last_message)
	assert_gt(int(_stats(game)["max_hp"]), before)
	assert_eq(game._v101.selected_row()["unspent_attribute_points"], 144)
	assert_false(game._v101.protects_last_weapon(wand))
	assert_true(game.salvage_pack_now(wand, HERO, game._v101.revision()).accepted)
	assert_true(game.unequip(&"weapon", game._v101.revision()).accepted)
	assert_true(game._v101.protects_last_weapon(sword), "the only career weapon is kept")
	assert_false(game.get_read_model()["can_start"])
	assert_false(game.start_run(game._v101.revision()).accepted)


func test_retry_farm_and_the_base_area_unlock_rules() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	game = _edit(game, func(row: Dictionary) -> void:
		row["world_progress"]["areas"]["area_02"] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
		row["world_progress"]["areas"]["area_03"] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
		row["world_progress"]["area_unlocks"] = ["area_01", "area_02"])
	assert_false(game.select_area(&"area_03").accepted, "Area 02 is not cleared")
	assert_true(game.select_area(&"area_02").accepted, game.last_message)
	assert_true(game.select_area(&"area_01").accepted)
	if not _start(game):
		return
	assert_true(game.director.run.farm, "a cleared area farms")
	var hero := _live(game)
	assert_true(_step_until(game, func() -> bool:
		return game.session.snapshot().actors.any(func(body: CombatantSnapshot) -> bool:
			return body.team == Combatant.Team.ENEMY)))
	var foe: ActorRef
	for body: CombatantSnapshot in game.session.snapshot().actors:
		if body.team == Combatant.Team.ENEMY:
			foe = body.actor.actor
	assert_true(hero.apply_damage(DamageRequest.create_v101(foe, game.director.player,
		StatBlock.create(1, 100000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)).killed)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_true(game.retry().accepted, game.last_message)
	game.clock().set_process(false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(_live(game).max_hp(), 474)
	assert_true(game.return_to_menu().accepted)


func test_the_bounty_board_draws_for_rank_one_and_recovers_spent_and_empty_boards() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	var spent := func(serial: int) -> Dictionary:
		return {"bounty_id": "bty_%d" % serial, "template": BountyBoard.SPENT, "area": "area_01", "params": {},
			"progress": 0, "target": 1, "state": "active", "reward": {"gold": 0, "cogs": 0}}
	var kept := {"bounty_id": "bty_3", "template": "salvager", "area": "area_01", "params": {},
		"progress": 3, "target": 3, "state": "complete", "reward": {"gold": 100, "cogs": 20}}
	var chest := {"chest_id": "chest_1", "band": 1, "source": "bounty"}
	game = _edit(game, func(row: Dictionary) -> void:
		var block: Dictionary = row["loop"]["bounties"]
		block["serial"] = 9
		block["chest_serial"] = 1
		block["chest_queue"] = [chest.duplicate()]
		block["pending_chests"] = 1
		block["active"] = [spent.call(1), spent.call(2), kept.duplicate(true)])
	assert_true(game.bounty_command(&"draw", "", HERO, game._v101.revision()).accepted, game.last_message)
	var block: Dictionary = game._v101.selected_row()["loop"]["bounties"]
	for index: int in 2:
		assert_ne(block["active"][index]["template"], BountyBoard.SPENT)
		assert_ne(block["active"][index]["template"], "armory_trial")
	assert_eq(block["active"][2], kept, "the claimable card stays")
	assert_eq(block["chest_queue"][0], chest, "the unopened chest stays, ahead of the owed first clears")
	assert_eq(block["pending_chests"], 1)
	assert_true(game.bounty_command(&"claim", "bty_3", HERO, game._v101.revision()).accepted, game.last_message)
	block = game._v101.selected_row()["loop"]["bounties"]
	assert_ne(block["active"][2]["template"], BountyBoard.SPENT)
	assert_ne(block["active"][2]["bounty_id"], "bty_3")
	game = _edit(game, func(row: Dictionary) -> void: row["loop"]["bounties"]["active"] = [])
	if not _start(game):
		return
	var cards: Array = game._v101.selected_row()["loop"]["bounties"]["active"]
	assert_eq(cards.size(), 3)
	for card: Dictionary in cards:
		assert_false(card["template"] in [BountyBoard.SPENT, "armory_trial"], card["template"])
	assert_true(game.return_to_menu().accepted)


func test_the_roster_keeps_rank_one_selectable_beside_a_base_character() -> void:
	if not _guard():
		return
	var game := _promote(&"wizard")
	var data := game._v101.snapshot()
	data["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 789)
	data["next_character_counter"] = 3
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(data)).succeeded())
	game = _reopen()
	var entries := ClassPicker.ready_base_entries(game.get_read_model())
	assert_eq(entries.map(func(entry: Dictionary) -> String: return entry["character_id"]), ["char_1", "char_2"])
	assert_eq(entries[0]["profession"], "wizard")
	assert_false(entries[1].has("profession"))
	assert_true(game.select_character_id(&"char_2", game._v101.revision()).accepted)
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted, game.last_message)
	if not _start(game):
		return
	assert_true(game.return_to_menu().accepted)


func test_tampered_rank_one_rows_are_still_refused() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	var good := game._v101.snapshot()
	var wand := String(_weapon(game, &"wand"))
	var store := game.profile_store
	var cases: Array[Callable] = [
		func(row: Dictionary) -> void: row["class_id"] = "base",
		func(row: Dictionary) -> void: row["level"] = 29,
		func(row: Dictionary) -> void: row["level"] = 81,
		func(row: Dictionary) -> void: row["rank_id"] = "rank_2",
		func(row: Dictionary) -> void: row["unspent_attribute_points"] = 152,
		func(row: Dictionary) -> void: row["skill_loadout"] = ["warrior_war_cry"],
		func(row: Dictionary) -> void:
			row["inventory"].erase(wand)
			row["inventory"].append(row["equipment"]["weapon"])
			row["equipment"]["weapon"] = wand]
	for index: int in cases.size():
		var bad: Dictionary = good.duplicate(true)
		cases[index].call(bad["characters"]["char_1"])
		assert_false(store.save_snapshot(SaveSnapshot.create(bad)).succeeded()
			and V101ItemWireCodec.decode(bad, game._v101._catalog, ValidationResult.new()) != null,
			"case %d" % index)


func test_the_reward_producer_accepts_only_the_rows_own_rank_and_cap() -> void:
	if not _guard():
		return
	var diag := ValidationResult.new()
	var game := _promote(&"warrior")
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(policy.catalog(diag),
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights())
	var claims: Array[Dictionary] = [{"actor_id": 2, "character_id": HERO, "attempt_id": 1,
		"spawn_id": &"w1c0s0", "profile_id": &"grunt", "scale_wave": 1, "farm": false, "origin_family": &""}]
	var base_table := ExpFixtureData.w1_table()
	var rank_table := ExpFixtureData.for_rank(base_table, AttributeAllocation.RANK_1)
	var stage := func(rank: String, table: LevelingTable) -> Dictionary:
		var data := game._v101.snapshot()
		var row: Dictionary = data["characters"]["char_1"]
		row["rank_id"] = rank
		row["attempt_counter"] = 1
		if rank == "base":
			row["class_id"] = "base"
			row["earned_attribute_points"] = 145
		var result := ValidationResult.new()
		var owner := V101ItemWireCodec.decode(game._v101.snapshot(), game._v101._catalog, result)
		return V101ConquestRewards.stage(data, owner, claims, table, pilot, RandomNumberGenerator.new(), result)
	assert_false(stage.call("rank_1", rank_table).is_empty())
	assert_false(stage.call("base", base_table).is_empty())
	assert_true(stage.call("rank_1", base_table).is_empty())
	assert_true(stage.call("base", rank_table).is_empty())
	assert_true(stage.call("rank_2", rank_table).is_empty())


const Rules = preload("res://game/controllers/idle/tactics_rules.gd")
const Evaluator = preload("res://game/controllers/idle/tactics_evaluator.gd")


func test_tactics_retarget_hold_and_fallback_use_one_snapshot() -> void:
	var config := {"auto": true, "preference": "balanced", "custom_rules": [
		{"id": "r1", "enabled": true, "when": [Rules.clause("target_is", "any")],
			"then": Rules.clause("retarget", "boss_first")},
		{"id": "r2", "enabled": true, "when": [Rules.clause("target_is", "boss"),
			Rules.clause("self_hp_below", 30)], "then": Rules.clause("hold", "class_1")},
		{"id": "r3", "enabled": true, "when": [Rules.clause("enemies_within", 100, 3),
			Rules.clause("slot_ready", "class_2")], "then": Rules.clause("cast", "class_2")}]}
	assert_true(Rules.valid(config, true))
	var snap := {"hp": 29, "max_hp": 100, "foes": [], "current": 1, "reach": 100}
	for id: int in [3, 2, 1]:
		snap.foes.append({"id": id, "eligible": true, "distance": 40, "boss": id != 1,
			"blocks": {"class_1": "", "class_2": "", "weapon": ""}})
	var before := snap.duplicate(true)
	var choice := Evaluator.evaluate(config, snap)
	assert_eq([choice.target, choice.cast, choice.held, choice.first, choice.fallback],
		[2, "class_2", ["class_1"], "r1", false])
	assert_eq(Evaluator.evaluate(config, snap), choice)
	assert_eq(snap, before)
	snap.foes[1].blocks.erase("class_2")
	choice = Evaluator.evaluate(config, snap)
	assert_true(choice.fallback)
	assert_eq(choice.cast, "weapon")
	snap.hp = 30
	assert_eq(Evaluator.evaluate(config, snap).cast, "class_1")
	config.auto = false
	assert_eq(Evaluator.evaluate(config, snap).target, 0)
	config.auto = true
	snap.hp = 0
	assert_eq(Evaluator.evaluate(config, snap).cast, "")
	var rows: Array = config.custom_rules
	rows[0].id = "r2"
	assert_false(Rules.valid(config, true))
	rows[0].id = "r1"
	rows[1].when[1].pct = 31
	assert_false(Rules.valid(config, true))
	rows[1].when[1].pct = 30
	rows[1].then.expression = "invalid"
	assert_false(Rules.valid(config, true))


func test_tactics_rejects_stale_and_failed_commands_then_reopens() -> void:
	if not _guard():
		return
	var game := _promote(&"warrior")
	var id := game._v101.selected_id()
	var revision := game._v101.revision()
	var saved := game._v101.snapshot()
	var draft := {"auto": true, "preference": "aggressive", "custom_rules": Rules.defaults("warrior")}
	assert_false(game.apply_tactics(id, revision - 1, draft))
	assert_false(game.apply_tactics(&"char_99", revision, draft))
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.apply_tactics(id, revision, draft))
	assert_eq(game._v101.snapshot(), saved)
	game.profile_store.fault_hook = Callable()
	assert_true(game.apply_tactics(id, revision, draft))
	saved.characters[String(id)].tactical_rules = draft.duplicate(true)
	draft.custom_rules.clear()
	assert_false(game.get_read_model().tactics.draft.custom_rules.is_empty())
	assert_eq(game._v101.snapshot(), saved)
	if not _start(game):
		return
	assert_false(game.apply_tactics(id, revision, draft))
	assert_true(_step_until(game, func() -> bool: return game._tactics[id].decision_tick >= 0, 600))
	assert_eq(game._tactics[id].decision_tick % 6, game._player.actor_id % 6)
	game = _reopen()
	assert_eq(game.get_read_model().tactics.draft, saved.characters[String(id)].tactical_rules)
