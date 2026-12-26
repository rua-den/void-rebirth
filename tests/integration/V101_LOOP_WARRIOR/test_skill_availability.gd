extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## V101-D61: only a skill with a live combat definition can be learned; a learned one without
## has no effect and never blocks a run.


func test_unavailable_skills_and_professions_keep_their_points() -> void:
	if not _guard():
		return
	var game := _build(60, {}, [])
	for id: StringName in [&"warrior_bloodlust", &"warrior_tremor"]:
		var before := _durable(game)
		assert_eq(_command(game, &"learn", id).reason, SkillLoadoutTransaction.NOT_AVAILABLE, id)
		assert_eq(_durable(game), before)
	assert_eq(_command(game, &"learn", &"warrior_endless_rampage").reason,
		SkillLoadoutTransaction.CAPSTONE_UNAVAILABLE)
	assert_eq(_command(game, &"learn", &"warrior_maelstrom").reason,
		SkillPointLedger.BRANCH_SP_TOO_LOW)
	_close()
	_wipe()
	game = _build(60, {}, [], &"wizard")
	for id: StringName in [&"wizard_attunement", &"wizard_mana_flow"]:
		assert_eq(_command(game, &"learn", id).reason, SkillLoadoutTransaction.NOT_AVAILABLE, id)
	assert_eq(game._v101.selected_row()["skill_points"], 30)


func test_an_existing_save_with_an_undefined_skill_still_runs() -> void:
	if not _guard():
		return
	# Every Warrior active is live, so a Brawler holds the undefined slotted active.
	var plain := _build(60, {}, [], &"brawler").get_read_model()["stats"] as Dictionary
	_close()
	_wipe()
	var game := _build(60, {"brawler_rend": 4, "brawler_predator": 1, "brawler_iron_rush": 1},
		["brawler_iron_rush", "brawler_rend"], &"brawler")
	assert_eq(game.get_read_model()["stats"], plain, "no effect")
	assert_eq(_command(game, &"rank_up", &"brawler_iron_rush").reason, SkillLoadoutTransaction.NOT_AVAILABLE)
	assert_eq(game.get_read_model()["skill_build"]["loadout"], ["brawler_iron_rush", "brawler_rend"])
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_slots"].map(
		func(row: Dictionary) -> StringName: return row["skill_id"]), [&"brawler_rend"])
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		return _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null))
