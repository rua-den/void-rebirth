extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## W3-11: a learned passive is in the menu sheet, the live actor, and every reward pairing.


func _defense(stats: Dictionary) -> Array:
	return [stats["physical_def"], stats["magic_def"]]


func test_iron_skin_is_in_the_menu_the_run_and_the_level_up() -> void:
	if not _guard():
		return
	var plain := _defense(_build(80, {}, []).get_read_model()["stats"])
	assert_eq(plain, [52, 26], "growth only")
	_close()
	_wipe()
	var game := _build(80, {"warrior_war_cry": 3, "warrior_iron_skin": 5}, [])
	assert_eq(_defense(game.get_read_model()["stats"]), [56, 28])
	if not _start(game):
		return
	assert_eq(_defense(MvpCombatReadModel.typed_stats(_live(game).final_stats())), [56, 28])
	_close()
	_wipe()
	game = _build(60, {"warrior_war_cry": 3, "warrior_iron_skin": 5}, [])
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), AttributeAllocation.RANK_1)
	game = _edit(game, func(row: Dictionary) -> void: row["exp"] = table.exp_to_next(60) - 1)
	if not _start(game):
		return
	assert_true(_step_until(game, func(_r: StepResult) -> bool:
		return int(game._v101.selected_row()["level"]) == 61), "no level: " + game.last_message)
	var live := MvpCombatReadModel.typed_stats(_live(game).final_stats())
	assert_true(game.return_to_menu().accepted, game.last_message)
	assert_eq(game.get_read_model()["stats"], live, "menu equals live after the level")


func test_an_unarmed_warrior_keeps_the_passive_and_cannot_start() -> void:
	if not _guard():
		return
	var game := _build(80, {"warrior_war_cry": 3, "warrior_iron_skin": 5}, ["warrior_war_cry"])
	assert_true(game.unequip(&"weapon", game._v101.revision()).accepted, game.last_message)
	var model := game.get_read_model()
	assert_eq(_defense(model["stats"]), [56, 28])
	assert_false(model["can_start"])
	assert_false(game.start_run(game._v101.revision()).accepted)
	_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"clear_slot", &"", 0)
