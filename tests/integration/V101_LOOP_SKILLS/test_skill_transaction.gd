extends GutTest
## W3-06 (V101-D50/D51): learn, rank up and slot through the real rewarded runtime, and the v4
## codec that guards them. Mockup profile data only.

const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
## profession -> [career weapon, a live first-row active]
const CAREERS: Dictionary = {
	&"warrior": [&"sword", &"warrior_war_cry"], &"archer": [&"slingshot", &"archer_volley"],
	&"wizard": [&"wand", &"wizard_arcane_barrage"], &"brawler": [&"gloves", &"brawler_rising_dragon"],
	&"assassin": [&"dagger", &"assassin_crescent_flurry"]}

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
	runtime.offline.utc_now = func(): return 1700000000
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


func _set_level(row: Dictionary, level: int) -> void:
	row["level"] = level
	row["exp"] = 0
	row["earned_attribute_points"] = 145 + 7 * (level - 30)
	row["unspent_attribute_points"] = 145 + 7 * (level - 30)
	row["skill_points"] = level - 30


## A promoted row at `level` holding its career weapon, edited directly into a fresh profile.
func _rank1(profession: StringName, level: int = 40) -> MvpGame:
	var game := _open()
	var weapon: StringName = &""
	for item: Dictionary in game._v101.menu_projection()["inventory"]:
		if item["weapon_family"] == String(CAREERS[profession][0]):
			weapon = StringName(item["item_instance_id"])
	assert_true(game.equip(weapon, game._v101.revision()).accepted, game.last_message)
	return _edit(game, func(row: Dictionary) -> void:
		row["class_id"] = String(profession)
		row["rank_id"] = "rank_1"
		_set_level(row, level))


func _skill(game: MvpGame, operation: StringName, skill: StringName = &"", slot: int = -1) -> ValidationResult:
	var diag := ValidationResult.new()
	var accepted := game._v101.menu_skill(operation, skill, slot, HERO, game._v101.revision(), true, diag)
	assert_eq(accepted, diag.is_valid())
	return diag


func _ok(game: MvpGame, operation: StringName, skill: StringName = &"", slot: int = -1) -> void:
	var revision := game._v101.revision()
	var diag := _skill(game, operation, skill, slot)
	assert_true(diag.is_valid(), "%s %s: %s" % [operation, skill, diag.summary()])
	assert_eq(game._v101.revision(), revision + 1)
	assert_eq(game._v101.durable_revision(), revision + 1)


func _bytes() -> Array[PackedByteArray]:
	return [FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.FILE_NAME),
		FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.BACKUP_NAME)]


func _refused(game: MvpGame, reason: StringName, operation: StringName, skill: StringName = &"",
		slot: int = -1) -> void:
	var before := [game._v101.snapshot(), game._v101.revision(), _bytes()]
	var diag := _skill(game, operation, skill, slot)
	assert_true(diag.has_code(reason), "%s %s expected %s, got %s" % [operation, skill, reason, diag.summary()])
	assert_eq([game._v101.snapshot(), game._v101.revision(), _bytes()], before, "unchanged: " + reason)


func _row(game: MvpGame) -> Dictionary:
	return game._v101.selected_row()


func test_learn_and_rank_cost_one_one_two_two_three() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	assert_eq(_row(game)["skill_points"], 10)
	_ok(game, &"learn", &"warrior_war_cry")
	assert_eq(_row(game)["skill_points"], 9)
	var expected := [8, 6, 4, 1]
	for index: int in expected.size():
		_ok(game, &"rank_up", &"warrior_war_cry")
		assert_eq(_row(game)["skill_points"], expected[index])
		assert_eq(_row(game)["learned_skills"], {"warrior_war_cry": index + 2})
	_refused(game, SkillPointLedger.MAX_RANK, &"rank_up", &"warrior_war_cry")


func test_every_ledger_rejection_changes_nothing() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	_ok(game, &"learn", &"warrior_war_cry")
	_refused(game, SkillPointLedger.UNKNOWN_SKILL, &"learn", &"warrior_nope")
	_refused(game, SkillPointLedger.UNKNOWN_SKILL, &"learn", &"archer_volley")
	_refused(game, SkillPointLedger.UNKNOWN_SKILL, &"learn", &"warrior_iron_will")
	_refused(game, SkillPointLedger.ALREADY_LEARNED, &"learn", &"warrior_war_cry")
	_refused(game, SkillPointLedger.NOT_LEARNED, &"rank_up", &"warrior_whirl")
	_refused(game, SkillPointLedger.LEVEL_TOO_LOW, &"learn", &"warrior_whirl")
	_refused(game, SkillPointLedger.BRANCH_SP_TOO_LOW, &"learn", &"warrior_iron_skin")
	_refused(game, SkillPointLedger.LEVEL_TOO_LOW, &"learn", &"warrior_endless_rampage")
	_refused(game, SkillPointLedger.NOT_LEARNED, &"rank_up", &"warrior_endless_rampage")
	_refused(game, SkillLoadoutTransaction.UNKNOWN_OPERATION, &"forget", &"warrior_war_cry")
	for ignored: int in 4:
		_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", &"warrior_rending_slash")
	_refused(game, SkillPointLedger.NOT_ENOUGH_POINTS, &"learn", &"warrior_earthsplitter")
	_refused(game, SkillPointLedger.NOT_ENOUGH_POINTS, &"rank_up", &"warrior_rending_slash")


func test_slot_rules_and_clearing_moves_the_second_up() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	_ok(game, &"learn", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", &"warrior_iron_skin")
	_ok(game, &"learn", &"warrior_rending_slash")
	_ok(game, &"learn", &"warrior_earthsplitter")
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"set_slot", &"warrior_war_cry", 1)
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"set_slot", &"warrior_war_cry", -1)
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"clear_slot", &"", 0)
	_ok(game, &"set_slot", &"warrior_war_cry", 0)
	_refused(game, SkillLoadoutRules.DUPLICATE_SKILL, &"set_slot", &"warrior_war_cry", 1)
	_refused(game, SkillLoadoutRules.NOT_ACTIVE, &"set_slot", &"warrior_iron_skin", 1)
	_refused(game, SkillLoadoutRules.NOT_LEARNED, &"set_slot", &"warrior_whirl", 1)
	_refused(game, SkillLoadoutRules.UNKNOWN_SKILL, &"set_slot", &"archer_volley", 1)
	_ok(game, &"set_slot", &"warrior_rending_slash", 1)
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"set_slot", &"warrior_earthsplitter", 2)
	_ok(game, &"set_slot", &"warrior_earthsplitter", 0)
	assert_eq(_row(game)["skill_loadout"], ["warrior_earthsplitter", "warrior_rending_slash"])
	_ok(game, &"clear_slot", &"", 0)
	assert_eq(_row(game)["skill_loadout"], ["warrior_rending_slash"])
	_refused(game, SkillLoadoutRules.BAD_SLOT, &"clear_slot", &"", 1)
	var accepted := game._v101.snapshot()
	assert_eq(_reopen()._v101.snapshot(), accepted)


func test_base_in_run_stale_and_wrong_character_are_refused() -> void:
	if not _guard():
		return
	var game := _open()
	_refused(game, SkillLoadoutTransaction.NOT_RANK_1, &"learn", &"warrior_war_cry")
	_close()
	_wipe()
	game = _rank1(&"warrior")
	var before := [game._v101.snapshot(), game._v101.revision(), _bytes()]
	var diag := ValidationResult.new()
	assert_false(game._v101.menu_skill(&"learn", &"warrior_war_cry", -1, HERO, game._v101.revision() - 1,
		true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE), "stale revision")
	diag = ValidationResult.new()
	assert_false(game._v101.menu_skill(&"learn", &"warrior_war_cry", -1, &"char_9", game._v101.revision(),
		true, diag))
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE), "other character")
	assert_eq([game._v101.snapshot(), game._v101.revision(), _bytes()], before)
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	before = [game._v101.snapshot(), game._v101.revision(), _bytes()]
	diag = ValidationResult.new()
	assert_false(game._v101.menu_skill(&"learn", &"warrior_war_cry", -1, HERO, game._v101.revision(),
		false, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_BOUNDARY), diag.summary())
	assert_eq([game._v101.snapshot(), game._v101.revision(), _bytes()], before)
	assert_true(game.return_to_menu().accepted, game.last_message)


func test_a_failed_save_publishes_nothing_and_the_retry_spends_once() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	var store := game.profile_store
	var before := game._v101.snapshot()
	var revision := game._v101.revision()
	for phase: String in ["after_temp_write", "after_temp_verify"]:
		store.fault_hook = func(at: String) -> bool: return at == phase
		var failed := _skill(game, &"learn", &"warrior_war_cry")
		assert_false(failed.is_valid(), phase)
		assert_eq([game._v101.snapshot(), game._v101.revision()], [before, revision])
	store.fault_hook = Callable()
	assert_true(game._v101.menu_skill(&"learn", &"warrior_war_cry", -1, HERO, revision, true,
		ValidationResult.new()), "the same revision works")
	assert_eq(_row(game)["skill_points"], 9)
	game = _reopen()
	assert_eq(_row(game)["skill_points"], 9)
	assert_eq(_row(game)["learned_skills"], {"warrior_war_cry": 1})


func test_every_career_saves_reopens_and_continues() -> void:
	if not _guard():
		return
	for profession: StringName in CAREERS:
		var active: StringName = CAREERS[profession][1]
		var game := _rank1(profession)
		assert_true(ClassSkillCompiler.has_live_definition(active), str(profession))
		_ok(game, &"learn", active)
		_ok(game, &"rank_up", active)
		_ok(game, &"set_slot", active, 0)
		var accepted := game._v101.snapshot()
		game = _reopen()
		assert_eq(game._v101.snapshot(), accepted, str(profession))
		assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
		game.clock().set_process(false)
		var exp := int(_row(game)["exp"])
		for ignored: int in 5400:
			if int(_row(game)["exp"]) > exp or game.step() == null:
				break
		assert_gt(int(_row(game)["exp"]), exp, "rewards still publish: " + profession)
		assert_true(game.return_to_menu().accepted, game.last_message)
		game = _reopen()
		assert_eq(_row(game)["learned_skills"], {String(active): 2})
		assert_eq(_row(game)["skill_loadout"], [String(active)])
		assert_eq(_row(game)["skill_points"], 8)
		_close()
		_wipe()


func test_a_level_up_after_learning_commits_earned_minus_spent_and_stats_do_not_move() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), AttributeAllocation.RANK_1)
	game = _edit(game, func(row: Dictionary) -> void: row["exp"] = table.exp_to_next(40) - 1)
	var menu: Dictionary = game.get_read_model()["stats"]
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	var live := MvpCombatReadModel.typed_stats(game.session.host().actor_state(game.director.player).final_stats())
	assert_true(game.return_to_menu().accepted, game.last_message)
	_ok(game, &"learn", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", &"warrior_iron_skin")
	_ok(game, &"set_slot", &"warrior_war_cry", 0)
	assert_eq(game.get_read_model()["stats"], menu)
	assert_true(game.start_run(game._v101.revision()).accepted, game.last_message)
	game.clock().set_process(false)
	var hero := game.session.host().actor_state(game.director.player)
	assert_eq(MvpCombatReadModel.typed_stats(hero.final_stats()), live)
	for ignored: int in 5400:
		if int(_row(game)["level"]) == 41 or game.step() == null:
			break
	assert_eq(_row(game)["level"], 41)
	assert_eq(_row(game)["skill_points"], 6, "11 earned, 5 spent")
	assert_true(game.return_to_menu().accepted, game.last_message)
	game = _reopen()
	assert_eq(_row(game)["level"], 41)
	assert_eq(_row(game)["skill_points"], 6)


## Areas 04-08 are still reserved, so no clear can add a point yet: a stale in-memory value
## shows that the completion recomputes it from the level and the learned skills.
func test_a_conquest_completion_recomputes_the_skill_points() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior")
	_ok(game, &"learn", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"rank_up", &"warrior_war_cry")
	game._v101._profile["characters"]["char_1"]["skill_points"] = 0
	var revision := game._v101.revision()
	game._v101.note_conquest_completion(game._v101.selected_attempt_counter(), 1)
	assert_eq(game._v101.revision(), revision + 1, "the completion published")
	assert_eq(_row(game)["skill_points"], 6, "10 earned, 4 spent")


func test_tampered_rows_are_refused_and_never_written() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior", 80)
	_ok(game, &"learn", &"warrior_war_cry")
	for ignored: int in 4:
		_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", &"warrior_whirl")
	_ok(game, &"set_slot", &"warrior_war_cry", 0)
	_ok(game, &"set_slot", &"warrior_whirl", 1)
	var good := game._v101.snapshot()
	var store := game.profile_store
	assert_true(store.validate_v101_candidate(good).is_valid())
	# 50 earned, 10 spent; each case keeps the points consistent except the two point cases.
	var cases: Dictionary = {
		"one point more": func(row: Dictionary) -> void: row["skill_points"] = 41,
		"one point less": func(row: Dictionary) -> void: row["skill_points"] = 39,
		"unreachable gate": func(row: Dictionary) -> void:
			row["learned_skills"] = {"warrior_bloodlust": 1}
			row["skill_loadout"] = []
			row["skill_points"] = 49,
		"rank 0": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_rending_slash"] = 0,
		"rank 6": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_war_cry"] = 6,
		"capstone": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_maelstrom"] = 1
			row["skill_points"] = 37,
		"foreign class": func(row: Dictionary) -> void:
			row["learned_skills"]["archer_volley"] = 1
			row["skill_points"] = 39,
		"three slots": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_rending_slash"] = 1
			row["skill_points"] = 39
			row["skill_loadout"].append("warrior_rending_slash"),
		"slot not learned": func(row: Dictionary) -> void:
			row["skill_loadout"] = ["warrior_earthsplitter"],
		"string rank": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_war_cry"] = "5",
		# Truncated to the stored rank 5 this row would be valid.
		"fractional rank": func(row: Dictionary) -> void:
			row["learned_skills"]["warrior_war_cry"] = 5.5,
		"world as text": func(row: Dictionary) -> void:
			row["world_progress"] = "area_01",
		"world as list": func(row: Dictionary) -> void:
			row["world_progress"] = [],
	}
	var disk := _bytes()
	for label: String in cases:
		var bad := good.duplicate(true)
		cases[label].call(bad["characters"]["char_1"])
		assert_false(store.save_snapshot(SaveSnapshot.create(bad)).succeeded(), label)
		assert_eq(_bytes(), disk, label)
		var decoded := V101ProfileSaveCodec.decode(JSON.stringify(bad), game._v101._catalog,
			V101SkillCatalog.save_projection())
		assert_false(decoded["diagnostics"].is_valid(), "decode: " + label)
	# The same bytes on disk are not loaded either.
	var forged := good.duplicate(true)
	forged["characters"]["char_1"]["skill_points"] = 41
	var diag: ValidationResult = V101ProfileSaveCodec.decode(JSON.stringify(forged), game._v101._catalog,
		V101SkillCatalog.save_projection())["diagnostics"]
	assert_false(diag.is_valid())


func test_previous_version_and_promotion_rows_keep_loading() -> void:
	if not _guard():
		return
	var game := _rank1(&"warrior", 30)
	var catalog: Dictionary = game._v101._catalog
	var old := V2Shape.from_v4(game._v101.snapshot())
	var decoded := V101ProfileSaveCodec.decode(JSON.stringify(old), catalog)
	assert_true(decoded["diagnostics"].is_valid(), decoded["diagnostics"].summary())
	assert_eq(decoded["data"]["save_version"], V101ProfileSaveCodec.SAVE_VERSION)
	assert_true(V101ProfileSaveCodec.validate(game._v101.snapshot(), catalog).is_valid())


func test_the_stager_is_detached() -> void:
	var row := V101ProfileSaveCodec.new_character("char_1", 1)
	row.merge({"class_id": "warrior", "rank_id": "rank_1", "level": 40, "skill_points": 10}, true)
	var before := row.duplicate(true)
	var staged := SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.LEARN, &"warrior_war_cry")
	assert_true(staged.accepted, str(staged.reason))
	assert_eq(staged.row["learned_skills"], {"warrior_war_cry": 1})
	assert_eq(staged.row["skill_points"], 9)
	assert_eq(row, before)
	row["skill_points"] = 11
	assert_eq(SkillLoadoutTransaction.stage(row, SkillLoadoutTransaction.LEARN, &"warrior_war_cry").reason,
		SkillLoadoutTransaction.INVALID_ROW)


func _staging_row() -> Dictionary:
	return {"rank_id": "rank_1", "class_id": "warrior", "level": 40,
		"world_progress": {"areas": {}}, "skill_points": 4,
		"learned_skills": {"warrior_war_cry": 3, "warrior_iron_skin": 1, "warrior_rending_slash": 1},
		"skill_loadout": ["warrior_war_cry", "warrior_rending_slash"], "wallet": {"gold": "121"}}


func test_complete_loadout_stages_swap_and_empty_as_detached_rows_without_spend() -> void:
	var original := _staging_row()
	var before := original.duplicate(true)
	var swap := [&"warrior_rending_slash", "warrior_war_cry"]
	var staged := SkillLoadoutTransaction.stage_loadout(original, swap)
	assert_true(staged.accepted, String(staged.reason))
	var expected := before.duplicate(true)
	expected["skill_loadout"] = ["warrior_rending_slash", "warrior_war_cry"]
	assert_eq(staged.row, expected)
	for id: Variant in staged.row["skill_loadout"]:
		assert_eq(typeof(id), TYPE_STRING, "save wire")
	swap.clear()
	assert_eq(staged.row["skill_loadout"], expected["skill_loadout"])
	staged.row["learned_skills"].clear()
	assert_eq(original, before)
	var empty := SkillLoadoutTransaction.stage_loadout(original, [])
	assert_true(empty.accepted, String(empty.reason))
	expected["skill_loadout"] = []
	assert_eq(empty.row, expected)


func test_complete_loadout_rejects_duplicate_gap_foreign_passive_and_unlearned() -> void:
	var original := _staging_row()
	var before := original.duplicate(true)
	var cases := [
		[["warrior_war_cry", &"warrior_war_cry"], SkillLoadoutRules.DUPLICATE_SKILL],
		[[null, &"warrior_war_cry"], SkillLoadoutRules.UNKNOWN_SKILL],
		[["", &"warrior_war_cry"], SkillLoadoutRules.UNKNOWN_SKILL],
		[[42], SkillLoadoutRules.UNKNOWN_SKILL],
		[[&"sword_active"], SkillLoadoutRules.UNKNOWN_SKILL],
		[[&"archer_volley"], SkillLoadoutRules.UNKNOWN_SKILL],
		[[&"warrior_whirl"], SkillLoadoutRules.NOT_LEARNED],
		[[&"warrior_iron_skin"], SkillLoadoutRules.NOT_ACTIVE],
		[[1, 2, 3], SkillLoadoutRules.TOO_MANY_SLOTS],
	]
	for entry: Array in cases:
		var staged := SkillLoadoutTransaction.stage_loadout(original, entry[0])
		assert_eq(staged.reason, entry[1], str(entry[0]))
		assert_eq(staged.row, {})
		assert_eq(original, before)
	assert_eq(SkillLoadoutTransaction.stage_loadout({"rank_id": "base"}, []).reason,
		SkillLoadoutTransaction.NOT_RANK_1)
	assert_eq(SkillLoadoutTransaction.stage_loadout({"rank_id": "rank_1"}, []).reason,
		SkillLoadoutTransaction.INVALID_ROW)
