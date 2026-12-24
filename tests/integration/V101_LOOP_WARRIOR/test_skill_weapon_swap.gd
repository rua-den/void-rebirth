extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## V101-D64: class actives stay bound through an in-run weapon swap, and are compiled for the
## equipped family.


## A second Sword in the Pack, through the same salvage-free item owner the rewards use.
func _with_two_swords(game: MvpGame) -> StringName:
	var data := game._v101.snapshot()
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(data, game._v101._catalog, diag)
	var first := owner.item(StringName(owner.equipment(HERO)[&"weapon"]))
	var staged := owner.stage_admit(HERO, first.template_id(), first.quality_id(), first.main_stats(),
		first.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	data.merge(V101ItemWireCodec.encode_item_fields(staged, diag), true)
	data["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(staged, HERO), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return staged.inventory(HERO)[-1]


func test_a_swap_in_a_run_keeps_the_slots_their_cooldowns_and_the_pool() -> void:
	if not _guard():
		return
	var game := _build(60, {"warrior_war_cry": 1, "warrior_rending_slash": 1},
		["warrior_war_cry", "warrior_rending_slash"])
	var spare := _with_two_swords(game)
	game = _reopen()
	if not _start(game):
		return
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		var event := _hero_started(game, result, ActionDef.CLASS_ACTIVE)
		return event != null and event.action_def_id == &"warrior_war_cry"))
	var view := game.live_weapon_swap_view(spare)
	assert_false(view.is_empty())
	var request := game.request_live_weapon_swap(view)
	assert_true(request.accepted, str(request))
	var done: Array = []
	game.action_completed.connect(func(id: int, _command: StringName, accepted: bool, reason: StringName) -> void:
		if id == request.action_id:
			done.append([accepted, reason]))
	var cooldown: Array = [0]
	assert_true(_step_until(game, func(_r: StepResult) -> bool:
		if done.is_empty():
			cooldown[0] = game.get_read_model()["class_slots"][0]["cooldown_remaining"]
		return not done.is_empty()))
	assert_eq(done, [[true, &"ok"]])
	assert_eq(game._v101.equipped_items()[&"weapon"], spare)
	var slots: Array = game.get_read_model()["class_slots"]
	assert_eq(slots.map(func(row: Dictionary) -> StringName: return row["skill_id"]),
		[&"warrior_war_cry", &"warrior_rending_slash"])
	assert_between(int(slots[0]["cooldown_remaining"]), 1, int(cooldown[0]))
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		return _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null), "no cast after the swap")


## No second Warrior family is playable yet, so the recompile is proven on the binding itself.
func test_the_binding_follows_the_equipped_family() -> void:
	var tree := V101SkillCatalog.for_class(&"warrior")
	var learned := {"warrior_war_cry": 1, "warrior_whirl": 1, "warrior_rending_slash": 1}
	var loadout: Array = ["warrior_whirl", "warrior_war_cry"]
	for expected: Array in [[&"sword", 8050, 1380], [&"saber", 7000, 1200]]:
		var diag := ValidationResult.new()
		var actions := SkillLoadoutTransaction.class_actions(tree, learned, loadout, expected[0], diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq(actions.map(func(def: ActionDef) -> StringName: return def.action_id),
			[&"warrior_whirl", &"warrior_war_cry"])
		assert_eq([actions[0].origin_family_id, actions[1].origin_family_id], [expected[0], expected[0]])
		assert_eq([actions[0].coefficient_bps, actions[1].statuses[0].magnitude_bps],
			[expected[1], expected[2]])
