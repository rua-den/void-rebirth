extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## W4-04 (V101-D74): the respec command on the real rewarded runtime. Mockup profile data only.

const RESPEC := SkillLoadoutTransaction.RESPEC
const NOTHING := SkillLoadoutTransaction.NOTHING_LEARNED
const POOR := SkillLoadoutTransaction.NOT_ENOUGH_GOLD
const MAX_GOLD: int = SaveWireNumbers.MAX_SAFE_INTEGER


func _rich(level: int, learned: Dictionary, loadout: Array, gold: int,
		profession: StringName = &"warrior") -> MvpGame:
	var game := _build(level, learned, loadout, profession)
	return _edit(game, func(row: Dictionary) -> void: row["wallet"]["gold"] = str(gold))


func _gold(game: MvpGame) -> String:
	return game._v101.selected_row()["wallet"]["gold"]


## The full profile with only the four named fields of the hero changed.
func _expected(before: Dictionary, gold: int, points: int) -> Dictionary:
	var out := before.duplicate(true)
	var row: Dictionary = out["characters"]["char_1"]
	row["wallet"]["gold"] = str(gold)
	row["learned_skills"] = {}
	row["skill_points"] = points
	row["skill_loadout"] = []
	return out


func _disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + ProfileSaveStore.FILE_NAME))


func _refused(game: MvpGame, reason: StringName) -> void:
	var before := _durable(game)
	var result := _command(game, RESPEC)
	assert_false(result.accepted)
	assert_eq(result.reason, reason)
	assert_eq(_durable(game), before, "unchanged: " + reason)


func test_respec_at_31_changes_the_four_named_fields_and_nothing_else() -> void:
	if not _guard():
		return
	var game := _build(31, {"warrior_war_cry": 1}, ["warrior_war_cry"])
	# A second character with its own skills and gold, plus mastery, attributes and cogs.
	var data := game._v101.snapshot()
	var row: Dictionary = data["characters"]["char_1"]
	row["wallet"] = {"gold": "1550", "cogs": "77"}
	row["mastery_by_family"] = {"sword": 4200}
	row["attribute_allocations"]["str"] = 6
	row["unspent_attribute_points"] = int(row["earned_attribute_points"]) - 6
	var other := V101ProfileSaveCodec.new_character("char_2", 7)
	other.merge({"class_id": "warrior", "rank_id": "rank_1", "level": 40, "skill_points": 9,
		"learned_skills": {"warrior_war_cry": 1}, "skill_loadout": ["warrior_war_cry"],
		"earned_attribute_points": 215, "unspent_attribute_points": 215,
		"wallet": {"gold": "9999", "cogs": "3"}}, true)
	data["characters"]["char_2"] = other
	data["next_character_counter"] = 3
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	game = _reopen()
	var before := game._v101.snapshot()
	var disk := _disk()
	assert_eq(before["characters"].size(), 2)
	assert_false(before["item_instances"].is_empty())
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["respec_cost"], build["gold"]], [1550, 1550])
	assert_eq([typeof(build["respec_cost"]), typeof(build["gold"])], [TYPE_INT, TYPE_INT])
	_ok(game, RESPEC)
	var expected := _expected(before, 0, 1)
	assert_eq(JSON.stringify(game._v101.snapshot()), JSON.stringify(expected), "memory")
	assert_eq(JSON.stringify(SaveWireNumbers.normalize(_disk())),
		JSON.stringify(SaveWireNumbers.normalize(_expected(disk, 0, 1))), "disk")
	build = game.get_read_model()["skill_build"]
	assert_eq([build["points"], build["learned"], build["loadout"], build["gold"], build["respec_cost"]],
		[1, {}, [], 0, 1550])
	assert_eq(_reopen()._v101.snapshot(), expected)


func test_one_gold_short_and_nothing_learned_change_nothing() -> void:
	if not _guard():
		return
	var game := _rich(31, {"warrior_war_cry": 1}, ["warrior_war_cry"], 1549)
	_refused(game, POOR)
	game = _edit(game, func(row: Dictionary) -> void:
		row["learned_skills"] = {}
		row["skill_loadout"] = []
		row["skill_points"] = 1)
	# Both refusals apply at 1549 gold and at 0; nothing learned answers first.
	_refused(game, NOTHING)
	game = _edit(game, func(row: Dictionary) -> void: row["wallet"]["gold"] = "0")
	_refused(game, NOTHING)
	game = _edit(game, func(row: Dictionary) -> void: row["wallet"]["gold"] = "100000")
	_refused(game, NOTHING)


func test_earlier_checks_answer_first_and_two_commands_charge_once() -> void:
	if not _guard():
		return
	var game := _rich(31, {}, [], 0) # Would also be refused as nothing learned.
	var scope := _scope(game)
	for wrong: Dictionary in [
			{"character_id": scope["character_id"], "profile_revision": scope["profile_revision"] - 1},
			{"character_id": "char_9", "profile_revision": scope["profile_revision"]}]:
		var before := _durable(game)
		var result := game.skill_command(RESPEC, &"", -1, wrong)
		assert_eq(result.reason, V101LoadoutTransaction.CODE_SCOPE)
		assert_eq(_durable(game), before)
	if not _start(game):
		return
	_refused(game, V101ProfileItems.CODE_BOUNDARY)
	assert_true(game.return_to_menu().accepted, game.last_message)

	game = _edit(game, func(row: Dictionary) -> void:
		row["learned_skills"] = {"warrior_war_cry": 1}
		row["skill_points"] = 0
		row["wallet"]["gold"] = "5000")
	scope = _scope(game)
	assert_true(game.skill_command(RESPEC, &"", -1, scope).accepted, game.last_message)
	assert_eq(_gold(game), "3450")
	var charged := _durable(game)
	assert_eq(game.skill_command(RESPEC, &"", -1, scope).reason, V101LoadoutTransaction.CODE_SCOPE,
		"a repeat of the same click is stale")
	assert_eq(_durable(game), charged)
	_refused(game, NOTHING)
	assert_eq(_gold(game), "3450")


func test_the_price_follows_the_stored_level_and_large_gold_stays_exact() -> void:
	if not _guard():
		return
	var game := _rich(60, {"warrior_war_cry": 2}, ["warrior_war_cry"], 2999)
	_refused(game, POOR)
	game = _edit(game, func(row: Dictionary) -> void: row["wallet"]["gold"] = "3000")
	assert_eq(game.get_read_model()["skill_build"]["respec_cost"], 3000)
	_ok(game, RESPEC)
	assert_eq([_gold(game), game._v101.selected_row()["skill_points"]], ["0", 30])
	game = _edit(game, func(row: Dictionary) -> void:
		row["level"] = 80
		row["earned_attribute_points"] = AttributeAllocation.earned_for(80, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		row["learned_skills"] = {"warrior_war_cry": 1}
		row["skill_points"] = 49
		row["wallet"]["gold"] = str(MAX_GOLD))
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["respec_cost"], build["gold"]], [4000, MAX_GOLD])
	_ok(game, RESPEC)
	assert_eq(_gold(game), "9007199254736991")
	assert_eq(_disk()["characters"]["char_1"]["wallet"]["gold"], "9007199254736991")
	assert_eq(_reopen().get_read_model()["skill_build"]["gold"], 9007199254736991)


func test_learning_again_after_reopen_and_a_run_without_slots() -> void:
	if not _guard():
		return
	var game := _rich(60, {"warrior_war_cry": 3, "warrior_iron_skin": 1, "warrior_rending_slash": 1},
		["warrior_war_cry", "warrior_rending_slash"], 3000)
	_ok(game, RESPEC)
	game = _reopen()
	if not _start(game):
		return
	assert_eq(game.class_skill_status()["class_slots"], [])
	assert_true(game.return_to_menu().accepted, game.last_message)
	_ok(game, &"learn", &"warrior_rending_slash")
	_ok(game, &"set_slot", &"warrior_rending_slash", 0)
	game = _reopen()
	var row := game._v101.selected_row()
	assert_eq([row["learned_skills"], row["skill_loadout"], row["skill_points"]],
		[{"warrior_rending_slash": 1}, ["warrior_rending_slash"], 29])


func test_a_learned_skill_without_a_combat_definition_is_refunded() -> void:
	if not _guard():
		return
	assert_false(ClassSkillCompiler.has_live_definition(&"assassin_shadowstep"), "precondition")
	var game := _rich(31, {"assassin_shadowstep": 1}, ["assassin_shadowstep"], 1550, &"assassin")
	_ok(game, RESPEC)
	var row := game._v101.selected_row()
	assert_eq([row["learned_skills"], row["skill_loadout"], row["skill_points"], row["wallet"]["gold"]],
		[{}, [], 1, "0"])


## A build without any skill knowledge rejects a learned skill, and opens the respecced save.
func test_the_respecced_save_opens_without_a_skill_catalog() -> void:
	if not _guard():
		return
	var game := _rich(31, {"warrior_war_cry": 1}, ["warrior_war_cry"], 1550)
	var catalog: Dictionary = game._v101._catalog
	var path := DIRECTORY + ProfileSaveStore.FILE_NAME
	var learned: Dictionary = V101ProfileSaveCodec.decode(FileAccess.get_file_as_string(path), catalog)
	assert_false(learned["diagnostics"].is_valid(), "the check can fail")
	_ok(game, RESPEC)
	var decoded: Dictionary = V101ProfileSaveCodec.decode(FileAccess.get_file_as_string(path), catalog)
	assert_true(decoded["diagnostics"].is_valid(), decoded["diagnostics"].summary())


## Every phase a save from a healthy profile passes, plus the two candidate reads.
func test_a_failed_save_keeps_everything_and_the_retry_charges_once() -> void:
	if not _guard():
		return
	var phases: Array[String] = ["before_candidate_read_primary", "before_candidate_read_backup",
		"after_temp_write", "after_temp_verify", "after_primary_to_backup"]
	for phase: String in phases:
		var game := _rich(31, {"warrior_war_cry": 1}, ["warrior_war_cry"], 4000)
		_fail_then_retry(game, phase)
		_close()
		_wipe()


func _fail_then_retry(game: MvpGame, phase: String) -> void:
	var before := game._v101.snapshot()
	var revision := game._v101.revision()
	var hits: Array[String] = []
	game.profile_store.fault_hook = func(at: String) -> bool:
		if at == phase:
			hits.append(at)
		return at == phase
	assert_false(_command(game, RESPEC).accepted, phase)
	assert_false(hits.is_empty(), "the phase was reached: " + phase)
	assert_eq([game._v101.snapshot(), game._v101.revision()], [before, revision], phase)
	# Disk: a reader of these files still gets the previous profile.
	game.profile_store.fault_hook = Callable()
	var loaded := game.profile_store.load_snapshot()
	assert_true(loaded.has_profile(), phase + " " + loaded.diagnostics.summary())
	assert_eq(loaded.snapshot.duplicate_data(), before, "disk: " + phase)
	_ok(game, RESPEC)
	var expected := _expected(before, 2450, 1)
	assert_eq(game._v101.snapshot(), expected, phase)
	assert_eq(_reopen()._v101.snapshot(), expected, "charged once: " + phase)


## Without a load in between: the same store retries over what the failure left behind.
func test_a_retry_straight_after_each_failure_works() -> void:
	if not _guard():
		return
	for phase: String in ["after_temp_write", "after_temp_verify", "after_primary_to_backup"]:
		var game := _rich(31, {"warrior_war_cry": 1}, ["warrior_war_cry"], 4000)
		game.profile_store.fault_hook = func(at: String) -> bool: return at == phase
		assert_false(_command(game, RESPEC).accepted, phase)
		game.profile_store.fault_hook = Callable()
		_ok(game, RESPEC)
		assert_eq(_reopen()._v101.selected_row()["wallet"]["gold"], "2450", phase)
		_close()
		_wipe()


## The promotion is the commit point: an interruption after it is a saved respec.
func test_an_interruption_after_the_commit_point_is_a_saved_respec() -> void:
	if not _guard():
		return
	var game := _rich(31, {"warrior_war_cry": 1}, ["warrior_war_cry"], 4000)
	var before := game._v101.snapshot()
	game.profile_store.fault_hook = func(at: String) -> bool: return at == "after_temp_to_primary"
	_ok(game, RESPEC)
	game.profile_store.fault_hook = Callable()
	assert_eq(game._v101.snapshot(), _expected(before, 2450, 1))
	assert_eq(_reopen()._v101.snapshot(), _expected(before, 2450, 1))


## Pure stager: earned points after a respec match the ledger at every Rank I level, with and
## without a bonus area.
func test_every_level_from_30_to_80_refunds_to_the_earned_points() -> void:
	var tree := V101SkillCatalog.for_class(&"warrior")
	for cleared: Array in [[], ["area_04"]]:
		for level: int in range(30, 81):
			var earned := SkillPointLedger.earned_for(level, AttributeAllocation.RANK_1, cleared)
			# Spend as much as the real ledger allows at this level, capstones excluded.
			var ledger := SkillPointLedger.restore(tree, &"warrior", AttributeAllocation.RANK_1, level,
				cleared, {}, earned, ValidationResult.new())
			for ignored: int in 5:
				for node: SkillNodeDef in tree:
					if node.kind in [SkillNodeDef.ACTIVE, SkillNodeDef.PASSIVE]:
						if ledger.rank_of(node.skill_id) == 0:
							ledger.learn(node.skill_id)
						else:
							ledger.rank_up(node.skill_id)
			var learned := ledger.learned()
			var row := V101ProfileSaveCodec.new_character("char_1", 1)
			row.merge({"class_id": "warrior", "rank_id": "rank_1", "level": level,
				"skill_points": ledger.unspent(), "learned_skills": learned,
				"wallet": {"gold": "1000000", "cogs": "0"}}, true)
			if not cleared.is_empty():
				row["world_progress"] = {"areas": {"area_04": {"cleared": true}}}
			var before := row.duplicate(true)
			var staged := SkillLoadoutTransaction.stage(row, RESPEC)
			assert_eq(row, before, "detached")
			if learned.is_empty():
				assert_eq([level, staged.reason, staged.row], [30, NOTHING, {}], str(level))
				continue
			assert_true(staged.accepted, "%d %s" % [level, staged.reason])
			assert_eq([staged.row["skill_points"], staged.row["wallet"]["gold"]],
				[earned, str(1000000 - 50 * level)], str(level))
			assert_not_null(V101ProfileSaveCodec.skill_ledger(staged.row, ValidationResult.new()), str(level))


func test_a_wallet_that_is_not_an_exact_decimal_is_not_spent() -> void:
	var row := V101ProfileSaveCodec.new_character("char_1", 1)
	row.merge({"class_id": "warrior", "rank_id": "rank_1", "level": 31, "skill_points": 0,
		"learned_skills": {"warrior_war_cry": 1}}, true)
	for gold: Variant in ["", "-1", "01550", "1550.0", "99999999999999999999", 1550, null]:
		row["wallet"] = {"gold": gold, "cogs": "0"}
		var staged := SkillLoadoutTransaction.stage(row, RESPEC)
		assert_eq([staged.reason, staged.row], [SkillLoadoutTransaction.INVALID_ROW, {}], str(gold))
