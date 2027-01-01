extends GutTest
## V101-D91/D95/D102: a player promotes to Rank II and III through the real rewarded runtime.
## Mockup fixture data only.

const Fixture := preload("res://tests/support/v101_rank_fixture.gd")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"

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


func _fixture(kind: StringName) -> MvpGame:
	var diag := ValidationResult.new()
	assert_true(Fixture.write(_open(), kind, diag), "%s %s" % [kind, diag.summary()])
	return _reopen()


## Writes an edited copy of the current profile and reopens on it.
func _edit(game: MvpGame, change: Callable) -> MvpGame:
	var data := game._v101.snapshot()
	change.call(data["characters"]["char_1"])
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _reopen()


func _bytes() -> String:
	return FileAccess.get_file_as_string(DIRECTORY + "profile.json")


func _offer(game: MvpGame) -> Dictionary:
	return game.request_rank_up(HERO, game._v101.revision())


func _promote(game: MvpGame) -> void:
	var offer := _offer(game)
	assert_true(offer.get("accepted", false), "%s %s" % [offer, game.last_message])
	var done := game.confirm_rank_up(int(offer.get("action_id", 0)))
	assert_true(done.accepted, "%s %s" % [done, game.last_message])


## id -> met, for the requirements the menu lists.
func _requirements(game: MvpGame) -> Dictionary:
	var out := {}
	for entry: Dictionary in game.get_read_model().get("rank_up", {}).get("requirements", []):
		out[String(entry["id"])] = entry["met"]
	return out


func test_the_menu_lists_each_missing_requirement() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv79")
	var model := game.get_read_model()
	assert_eq([model["rank_id"], model["rank_up"]["target_rank"], model["rank_up"]["ready"]],
		["rank_1", "rank_2", false])
	assert_eq(_requirements(game),
		{"level": false, "area_clear": true, "class_fragments": false, "gear_score": true})
	var before := _bytes()
	assert_false(_offer(game).accepted, "a refused promotion offers nothing")
	assert_eq(_bytes(), before)
	_close()
	_wipe()
	game = _fixture(&"lv149")
	assert_eq(game.get_read_model()["rank_up"]["target_rank"], "rank_3")
	assert_eq(_requirements(game),
		{"level": false, "rift_floor": false, "class_fragments": false, "gear_score": true})
	assert_false(_offer(game).accepted)


func test_gear_score_is_read_at_the_moment_of_promotion() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	assert_true(game.get_read_model()["rank_up"]["ready"])
	var diag := ValidationResult.new()
	var offer := game._v101.prepare_rank_up(HERO, game._v101.revision(), true, diag)
	assert_not_null(offer, diag.summary())
	for slot: StringName in [&"weapon", &"chest", &"helmet", &"pants"]:
		assert_true(game.unequip(slot, game._v101.revision()).accepted, game.last_message)
	assert_false(_requirements(game)["gear_score"], "unequipping lowers the score")
	var refused := ValidationResult.new()
	assert_false(game._v101.confirm_rank_up(offer, true, refused), "the old quote cannot promote")
	assert_false(refused.is_valid())
	assert_false(_offer(game).accepted)
	assert_eq(game._v101.selected_row()["rank_id"], "rank_1")


func test_rank_two_refunds_releases_one_level_and_survives_reopen() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	var before := game._v101.selected_row()
	_promote(game)
	var row := game._v101.selected_row()
	assert_eq([row["rank_id"], row["class_id"], row["level"], row["exp"], row["exp_reserve"]],
		["rank_2", "warrior", 81, 0, 0])
	assert_eq([row["earned_attribute_points"], row["unspent_attribute_points"]], [505, 505],
		"495 refunded and 10 for Lv.81")
	for id: StringName in AttributeAllocation.IDS:
		assert_eq(int(row["attribute_allocations"][id]), 0, id)
	assert_eq([row["learned_skills"], row["skill_loadout"], row["wallet"], row["mastery_by_family"]],
		[before["learned_skills"], before["skill_loadout"], before["wallet"], before["mastery_by_family"]])
	var model := game.get_read_model()
	assert_eq([model["rank_id"], model["level"], model["exp_to_next"]], ["rank_2", 81, 688800])
	assert_eq(model["skill_build"]["rank_id"], "rank_2")
	assert_eq(model["rank_up"]["target_rank"], "rank_3")
	var accepted := game._v101.snapshot()
	game = _reopen()
	assert_eq(game._v101.snapshot(), accepted)
	assert_eq(game.get_read_model()["level"], 81)


func test_after_promotion_combat_reaches_level_81_and_class_skills_cast() -> void:
	if not _guard():
		return
	var game := _edit(_fixture(&"lv80_ready"), func(row: Dictionary) -> void: row["exp_reserve"] = 0)
	_promote(game)
	assert_eq(int(game._v101.selected_row()["level"]), 80)
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_2")
	game = _edit(game, func(row: Dictionary) -> void: row["exp"] = table.exp_to_next(80) - 1)
	# Area 01: the refunded character has no attributes placed, so Area 08 survival would be luck.
	assert_true(game.select_area(&"area_01").accepted, game.last_message)
	var started := game.start_run(game._v101.revision())
	assert_true(started.accepted, "%s %s" % [started, game.last_message])
	if not started.accepted:
		return
	game.clock().set_process(false)
	assert_eq(game.class_skill_status()["class_slots"].size(), 2)
	var cast := {}
	for ignored: int in 5400:
		for slot: Dictionary in game.class_skill_status().get("class_slots", []):
			if int(slot["cooldown_remaining"]) > 0:
				cast[slot["skill_id"]] = true
		if (int(game._v101.selected_row()["level"]) >= 81 and cast.size() == 2) or game.step() == null:
			break
	assert_eq(cast.size(), 2, "both slotted class skills cast")
	var row := game._v101.selected_row()
	assert_eq(int(row["level"]), 81)
	assert_eq([row["earned_attribute_points"], row["unspent_attribute_points"]], [505, 505])
	assert_true(game.return_to_menu().accepted, game.last_message)
	var accepted := game._v101.snapshot()
	assert_eq(_reopen()._v101.snapshot(), accepted)


func test_a_failed_save_changes_nothing() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	var offer := _offer(game)
	assert_true(offer.accepted, str(offer))
	var before := game._v101.snapshot()
	var revision := game._v101.revision()
	var bytes := _bytes()
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.confirm_rank_up(int(offer.action_id)).accepted)
	game.profile_store.fault_hook = Callable()
	assert_eq(game._v101.snapshot(), before)
	assert_eq(game._v101.revision(), revision)
	assert_eq(_bytes(), bytes)
	_promote(game)
	assert_eq(game._v101.selected_row()["rank_id"], "rank_2")


func _spend(game: MvpGame, attribute: StringName, step: int) -> Dictionary:
	return game.allocate_base_attribute(attribute, HERO, game._v101.revision(), step)


## [placed in `attribute`, unspent]
func _points(game: MvpGame, attribute: StringName) -> Array:
	var row := game._v101.selected_row()
	return [int(row["attribute_allocations"][attribute]), int(row["unspent_attribute_points"])]


## V101-D105: one command places min(step, unspent) in one save and survives a reload.
func test_bulk_allocation_places_the_step_or_what_is_left() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	_promote(game)
	var expected := [[&"str", 1, 1, 504], [&"str", 10, 11, 494], [&"str", 50, 61, 444]]
	for case: Array in expected:
		var revision := game._v101.revision()
		assert_true(_spend(game, case[0], case[1]).accepted, game.last_message)
		assert_eq(_points(game, case[0]), [case[2], case[3]])
		assert_eq(game._v101.revision(), revision + 1, "one save per press")
	assert_eq(game.last_message, "50 attribute points allocated")
	for ignored: int in 8:
		assert_true(_spend(game, &"vit", 50).accepted, game.last_message)
	assert_true(_spend(game, &"agi", 10).accepted)
	assert_true(_spend(game, &"agi", 10).accepted)
	assert_true(_spend(game, &"agi", 10).accepted)
	assert_true(_spend(game, &"agi", 10).accepted)
	assert_eq(_points(game, &"agi"), [40, 4])
	assert_true(_spend(game, &"int", 50).accepted, "fewer than the step left")
	assert_eq(_points(game, &"int"), [4, 0])
	var before := _bytes()
	for step: int in AttributeAllocation.STEPS:
		assert_false(_spend(game, &"str", step).accepted, "nothing left")
	assert_eq(_bytes(), before)
	var accepted := game._v101.snapshot()
	game = _reopen()
	assert_eq(game._v101.snapshot(), accepted)
	assert_eq(_points(game, &"vit"), [400, 0])


func test_bulk_allocation_refuses_other_amounts_and_a_failed_save() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	_promote(game)
	var before := game._v101.snapshot()
	var revision := game._v101.revision()
	var bytes := _bytes()
	for step: int in [0, -1, 2, 505, 506]:
		assert_false(_spend(game, &"str", step).accepted, str(step))
	assert_false(_spend(game, &"luck", 10).accepted)
	var ledger := AttributeAllocation.restore(81, &"rank_2", 505, {&"str": 0, &"agi": 0, &"vit": 0, &"int": 0},
		505, ValidationResult.new())
	assert_false(ledger.allocate(&"str", 506), "the ledger itself refuses an over-spend")
	assert_eq(ledger.unspent(), 505)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(_spend(game, &"str", 50).accepted)
	game.profile_store.fault_hook = Callable()
	assert_eq(game._v101.snapshot(), before)
	assert_eq(game._v101.revision(), revision)
	assert_eq(_bytes(), bytes)
	assert_true(_spend(game, &"str", 50).accepted, game.last_message)
	assert_eq(_points(game, &"str"), [50, 455])


func test_rank_three_takes_the_same_path() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv150_ready")
	assert_true(game.get_read_model()["rank_up"]["ready"], str(game.get_read_model()["rank_up"]))
	_promote(game)
	var row := game._v101.selected_row()
	assert_eq([row["rank_id"], row["level"], row["exp_reserve"]], ["rank_3", 151, 0])
	assert_eq([row["earned_attribute_points"], row["unspent_attribute_points"]], [1205, 1205])
	assert_false(game.get_read_model().has("rank_up"), "Rank III is the top")
	assert_true(game.select_area(&"area_08").accepted, game.last_message)
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	assert_eq(game.class_skill_status()["class_slots"].size(), 2)
	for ignored: int in 60:
		game.step()
	assert_true(game.return_to_menu().accepted, game.last_message)
	var accepted := game._v101.snapshot()
	assert_eq(_reopen()._v101.snapshot(), accepted)


## Wave 5 proof in one route: promote at Lv.150, fill the fourth slot, earn Lv.151 in combat
## and reload.
func test_rank_three_fills_four_slots_earns_level_151_and_reloads() -> void:
	if not _guard():
		return
	var game := _edit(_fixture(&"lv150_ready"), func(row: Dictionary) -> void: row["exp_reserve"] = 0)
	_promote(game)
	assert_eq(int(game._v101.selected_row()["level"]), 150)
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_3")
	game = _edit(game, func(row: Dictionary) -> void:
		_learn_every_active(row)
		row["exp"] = table.exp_to_next(150) - 1)
	var order: Array = game._v101.selected_row()["learned_skills"].keys().filter(
		func(id: String) -> bool: return V101SkillCatalog.find(StringName(id)).kind == SkillNodeDef.ACTIVE)
	order.sort()
	order = order.slice(0, 4)
	var scope := {"character_id": String(HERO), "profile_revision": game._v101.revision()}
	assert_true(game.apply_skill_loadout(order, scope).accepted, game.last_message)
	assert_true(game.select_area(&"area_01").accepted, game.last_message)
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	assert_eq(game.class_skill_status()["class_slots"].size(), 4)
	var cast := {}
	for ignored: int in 7200:
		for slot: Dictionary in game.class_skill_status().get("class_slots", []):
			if int(slot["cooldown_remaining"]) > 0:
				cast[String(slot["skill_id"])] = true
		if (int(game._v101.selected_row()["level"]) >= 151 and cast.size() == 4) or game.step() == null:
			break
	assert_eq(cast.size(), 4, "every slot casts: %s" % [cast.keys()])
	assert_true(game.return_to_menu().accepted, game.last_message)
	var accepted := game._v101.snapshot()
	game = _reopen()
	assert_eq(game._v101.snapshot(), accepted)
	var row := game._v101.selected_row()
	assert_eq([row["rank_id"], row["level"], Array(row["skill_loadout"])], ["rank_3", 151, order])
	assert_eq([row["earned_attribute_points"], row["unspent_attribute_points"]], [1205, 1205])


## A Rank II save that already holds three slots spawns with all three.
func test_a_third_slotted_skill_does_not_block_a_rank_two_start() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	_promote(game)
	game = _edit(game, _slot_a_third)
	assert_eq(game._v101.selected_row()["skill_loadout"].size(), 3)
	assert_true(game.select_area(&"area_08").accepted, game.last_message)
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	assert_eq(game.class_skill_status()["class_slots"].size(), 3)


func _slot_a_third(row: Dictionary) -> void:
	for skill: SkillNodeDef in V101SkillCatalog.for_class(&"warrior"):
		if skill.kind != SkillNodeDef.ACTIVE or row["skill_loadout"].has(String(skill.skill_id)):
			continue
		var learned := SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.LEARN, skill.skill_id)
		if not learned.accepted:
			continue
		var slotted := SkillLoadoutTransaction.stage(learned.row, SkillLoadoutTransaction.SET_SLOT,
			skill.skill_id, 2)
		if slotted.accepted:
			row.merge(slotted.row, true)
			return


## V101-D97: every class slot of the rank is filled by the menu command, saved, reloaded and
## bound in slot order. Cast order itself is pinned on the host (test_class_auto_cast_host.gd).
func test_three_and_four_slots_are_applied_saved_reloaded_and_cast() -> void:
	for row: Array in [[&"lv80_ready", 3], [&"lv150_ready", 4]]:
		if not _guard():
			return
		var game := _fixture(row[0])
		_promote(game)
		game = _edit(game, _learn_every_active)
		var order: Array = game._v101.selected_row()["learned_skills"].keys().filter(
			func(id: String) -> bool: return V101SkillCatalog.find(StringName(id)).kind == SkillNodeDef.ACTIVE)
		order.sort()
		order.reverse()
		order = order.slice(0, row[1])
		assert_eq(order.size(), row[1])
		var scope := {"character_id": String(HERO), "profile_revision": game._v101.revision()}
		var applied := game.apply_skill_loadout(order, scope)
		assert_true(applied.accepted, "%s %s" % [applied, game.last_message])
		game = _reopen()
		assert_eq(Array(game._v101.selected_row()["skill_loadout"]), order)
		assert_eq(game.get_read_model()["tactics"]["slots"], order)
		assert_true(game.select_area(&"area_01").accepted, game.last_message)
		assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
		game.clock().set_process(false)
		assert_eq(game.class_skill_status()["class_slots"].map(
			func(slot: Dictionary) -> String: return String(slot["skill_id"])), order)
		var cast := {}
		for ignored: int in 7200:
			for slot: Dictionary in game.class_skill_status().get("class_slots", []):
				if int(slot["cooldown_remaining"]) > 0:
					cast[String(slot["skill_id"])] = true
			if cast.size() == order.size() or game.step() == null:
				break
		assert_eq(cast.size(), order.size(), "every slot casts: %s" % [cast.keys()])
		assert_true(game.return_to_menu().accepted, game.last_message)
		_close()
		_wipe()


## Every class active, with the passives and ranks its branch gate asks for.
func _learn_every_active(row: Dictionary) -> void:
	var progressed := true
	while progressed:
		progressed = false
		for skill: SkillNodeDef in V101SkillCatalog.for_class(&"warrior"):
			if skill.kind == SkillNodeDef.CAPSTONE:
				continue
			var learned := SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.LEARN, skill.skill_id)
			if not learned.accepted:
				learned = SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.RANK_UP, skill.skill_id)
			if learned.accepted:
				row.merge(learned.row, true)
				progressed = true


func test_confirming_the_same_promotion_twice_is_refused() -> void:
	if not _guard():
		return
	var game := _fixture(&"lv80_ready")
	var offer := _offer(game)
	assert_true(offer.accepted, str(offer))
	assert_true(game.confirm_rank_up(int(offer.action_id)).accepted, game.last_message)
	var before := game._v101.snapshot()
	var bytes := _bytes()
	var again := game.confirm_rank_up(int(offer.action_id))
	assert_eq([again.accepted, again.reason], [false, &"rank_up_stale"])
	assert_eq(game._v101.snapshot(), before)
	assert_eq(_bytes(), bytes)


## V101-D95: the promotion buys five levels; EXP earned afterwards levels the character and
## leaves the rest of the bank alone.
func test_rank_two_earns_xp_while_more_than_five_levels_stay_banked() -> void:
	if not _guard():
		return
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_2")
	var banked := table.exp_to_next(80) * 8 + 1234
	var game := _edit(_fixture(&"lv80_ready"), func(row: Dictionary) -> void: row["exp_reserve"] = banked)
	_promote(game)
	var left := banked - table.exp_to_next(80) * 5
	var row := game._v101.selected_row()
	assert_eq([row["level"], row["exp"], row["exp_reserve"]], [85, 0, left])
	game = _edit(game, func(edited: Dictionary) -> void: edited["exp"] = table.exp_to_next(85) - 1)
	assert_true(game.select_area(&"area_01").accepted, game.last_message)
	var started := game.start_run(game._v101.revision())
	assert_true(started.accepted, "%s %s" % [started, game.last_message])
	if not started.accepted:
		return
	game.clock().set_process(false)
	for ignored: int in 5400:
		if int(game._v101.selected_row()["level"]) > 85 or game.step() == null:
			break
	assert_true(game.return_to_menu().accepted, game.last_message)
	row = game._v101.selected_row()
	assert_eq([row["level"], row["exp_reserve"]], [86, left])
	assert_gt(int(row["exp"]), 0)
	var accepted := game._v101.snapshot()
	assert_eq(_reopen()._v101.snapshot(), accepted)
