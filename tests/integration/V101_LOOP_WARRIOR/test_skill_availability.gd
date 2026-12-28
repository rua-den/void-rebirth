extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## V101-D61: only a skill with a live combat definition can be learned; a learned one without
## has no effect and never blocks a run.


func test_unavailable_skills_and_professions_keep_their_points() -> void:
	if not _guard():
		return
	var game := _build(60, {}, [])
	var before := _durable(game)
	assert_eq(_command(game, &"learn", &"warrior_tremor").reason, SkillLoadoutTransaction.NOT_AVAILABLE)
	assert_eq(_durable(game), before)
	assert_eq(_command(game, &"learn", &"warrior_endless_rampage").reason,
		SkillLoadoutTransaction.CAPSTONE_UNAVAILABLE)
	assert_eq(_command(game, &"learn", &"warrior_maelstrom").reason,
		SkillPointLedger.BRANCH_SP_TOO_LOW)
	_close()
	_wipe()
	game = _build(60, {}, [], &"wizard")
	assert_eq(_command(game, &"learn", &"wizard_mana_flow").reason, SkillPointLedger.BRANCH_SP_TOO_LOW)
	assert_eq(game._v101.selected_row()["skill_points"], 30)


func test_an_existing_save_with_an_undefined_skill_still_runs() -> void:
	if not _guard():
		return
	# An Assassin holds a reserved active next to a playable one.
	var plain := _build(60, {}, [], &"assassin").get_read_model()["stats"] as Dictionary
	_close()
	_wipe()
	var game := _build(60, {"assassin_fan_of_knives": 4, "assassin_shadowstep": 4, "assassin_backstab": 1},
		["assassin_shadowstep", "assassin_fan_of_knives"], &"assassin")
	assert_eq(game.get_read_model()["stats"], plain, "no effect")
	assert_eq(_command(game, &"rank_up", &"assassin_shadowstep").reason, SkillLoadoutTransaction.NOT_AVAILABLE)
	assert_eq(game.get_read_model()["skill_build"]["loadout"], ["assassin_shadowstep", "assassin_fan_of_knives"])
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_slots"].map(
		func(row: Dictionary) -> StringName: return row["skill_id"]), [&"assassin_fan_of_knives"])
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		return _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null))


func test_mana_flow_scales_only_timed_regeneration_and_survives_reload() -> void:
	if not _guard():
		return
	var game := _build(60, {"wizard_arcane_barrage": 3}, ["wizard_arcane_barrage"], &"wizard")
	for expected: int in [440, 448, 456, 464, 480]:
		_ok(game, &"learn" if expected == 440 else &"rank_up", &"wizard_mana_flow")
		game = _reopen()
		var diag := ValidationResult.new()
		var binding := game._v101.playtest_binding(diag)
		assert_true(diag.is_valid(), diag.summary())
		var rule := binding.resource_rule()
		assert_eq(rule.regen_x100, expected)
		assert_eq(rule.gain_kill_x100, 1000)
		var action := binding.class_actions[0]
		var state := ClassActionState.create(&"rank_1", [action.action_id], rule.resource_id, rule.capacity_x100,
			rule.initial_x100, rule.regen_x100, rule.regen_interval_ticks, rule)
		assert_eq(state.try_debit(action), &"")
		for tick in 30:
			state.advance_tick(tick)
		assert_eq(state.amount(), 6500)
		state.advance_tick(30)
		assert_eq(state.amount(), 6500 + expected)
		for tick in range(31, 301):
			state.advance_tick(tick)
		assert_eq(state.amount(), 10000)
