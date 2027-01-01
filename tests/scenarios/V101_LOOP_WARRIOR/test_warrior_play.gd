extends "res://tests/scenarios/V101_LOOP_WARRIOR/play_case.gd"
## W3-14: the player-visible result of wave 3, through the real main scene.

const RENDING: StringName = &"warrior_rending_slash"


func test_a_promoted_warrior_learns_slots_casts_and_keeps_the_build() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _promote_in_menu(&"warrior")
	assert_eq([_hero_row()["level"], _hero_row()["skill_points"]], [30, 0])
	await _unmount()
	# Setup only: a few kills short of Lv.31. The level itself comes from the run's rewards.
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), AttributeAllocation.RANK_1)
	_edit(func(row: Dictionary) -> void: row["exp"] = table.exp_to_next(30) - 300)
	if not await _mount():
		return
	await _click("StartRun")
	assert_eq(_game.get_read_model()["app_state"], "RUNNING", _game.last_message)
	assert_true(_step_until(func(_r: StepResult) -> bool: return int(_hero_row()["level"]) == 31),
		"no Lv.31: " + _game.last_message)
	await _click("ReturnToMenu")
	assert_eq([_hero_row()["level"], _hero_row()["skill_points"]], [31, 1])

	await _click("OpenSkillTree")
	assert_not_null(_screen(), "Rank I opens the skill build")
	assert_null(_view.get_node_or_null("SkillTreeLayer"), "not the preview")
	if _screen() == null:
		return
	await _click("Card_%s" % RENDING)
	await _click("Upgrade")
	assert_eq([_hero_row()["learned_skills"], _hero_row()["skill_points"]], [{String(RENDING): 1}, 0])
	assert_eq(_screen().projection()["points"], 0)
	await _click("EditLoadout")
	await _click("Card_%s" % RENDING)
	await _click("SetSlot1")
	assert_eq(_hero_row()["skill_loadout"], [], "the slot is a draft until Apply")
	await _click("ApplyLoadout")
	assert_eq(_hero_row()["skill_loadout"], [String(RENDING)])
	assert_eq(_text("Loadout1"), "1: Rending Slash", "the screen got the new model")
	await _click("CloseSkillBuild")
	assert_null(_screen())
	assert_eq(_focused(), "OpenSkillTree", "the rebuilt menu button")

	await _click("StartRun")
	var strip: Control = _control("ClassSkillStrip")
	assert_not_null(strip)
	if strip == null:
		return
	assert_eq([_text("ResourceName"), _text("ResourceAmount")], ["RAGE  ·  AUTO", "0 / 100"])
	assert_true(_step_until(func(_r: StepResult) -> bool: return _rage() >= 2000), "no Rage earned")
	# Earning is proven. Stop it, so the next change of the pool is the cost and nothing else.
	var pool: ClassActionState = _game.session.host()._scheduler._class_actions[_game.director.player.actor_id]
	pool._rule = null
	pool._regen_amount = 0
	pool._amount = 5000
	var cast: Array = []
	assert_true(_step_until(func(result: StepResult) -> bool:
		cast.append_array(_class_starts(result))
		return not cast.is_empty()), "Rending Slash never cast")
	if cast.is_empty():
		return
	assert_eq([cast.size(), cast[0].action_def_id], [1, RENDING])
	assert_eq(_rage(), 2000, "3000 debited")
	var struck: Array = [0]
	assert_true(_step_until(func(result: StepResult) -> bool:
		for event: SimEvent in result.events:
			if (event.type == SimEvent.ATTACK_HIT and event.action_def_id == RENDING
					and event.actor.equals(_game.director.player)):
				struck[0] += event.applied_damage
		return struck[0] > 0, 60), "the cast damaged nobody")
	assert_eq(_rage(), 2000, "3000 once")
	await _refresh_hud()
	var view: Dictionary = (strip.get("tiles") as Array)[0].view
	assert_eq([view["name"], view["state"]], ["Rending Slash", &"cooldown"])
	assert_eq(_text("ResourceAmount"), "%d / 100" % (_rage() / 100))
	await _click("ReturnToMenu")
	assert_null(_control("ClassSkillStrip"), "the strip belongs to the run")

	var kept := func() -> Array:
		return [_hero_row()["class_id"], _hero_row()["rank_id"], _hero_row()["level"],
			_hero_row()["skill_points"], _hero_row()["learned_skills"], _hero_row()["skill_loadout"]]
	var saved: Array = kept.call()
	assert_eq(saved, ["warrior", "rank_1", 31, 0, {String(RENDING): 1}, [String(RENDING)]])
	await _unmount()
	if not await _mount():
		return
	assert_eq(kept.call(), saved, "after reopening the save")


func test_archer_runs_without_a_class_action_if_both_slots_are_empty() -> void:
	if not _guard():
		return
	_seed_base(&"archer")
	if not await _mount():
		return
	await _promote_in_menu(&"archer")
	await _unmount()
	_edit(func(row: Dictionary) -> void:
		row["level"] = 40
		row["skill_points"] = 10
		row["earned_attribute_points"] = AttributeAllocation.earned_for(40, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"])
	if not await _mount():
		return
	await _click("OpenSkillTree")
	assert_not_null(_screen())
	if _screen() == null:
		return
	assert_eq(_text("Notice"), "")
	await _escape()
	assert_null(_screen())
	await _click("StartRun")
	assert_eq(_text("ResourceName"), "FOCUS  ·  AUTO")
	var casts: Array = []
	var hits: Array = [0]
	_step_until(func(result: StepResult) -> bool:
		casts.append_array(_class_starts(result))
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(_game.director.player):
				hits[0] += 1
		return hits[0] >= 40)
	assert_gte(hits[0], 40, "the run was fought")
	assert_eq(casts, [], "no class action")
	var tiles: Array = _control("ClassSkillStrip").get("tiles")
	assert_eq([tiles[0].view["state"], tiles[1].view["state"]], [&"empty", &"empty"])


## The run footer (V101-D119): the skill bar with the class strip in it and the utility row with
## settings in it, both on the canvas and apart. The design canvas is the same 1920x1080 at every
## window size of this stretch mode.
func test_the_run_footer_holds_the_strip_on_the_canvas() -> void:
	if not _guard():
		return
	_seed_base(&"assassin")
	if not await _mount():
		return
	await _promote_in_menu(&"assassin")
	await _click("StartRun")
	await _settle()
	var canvas := Rect2(Vector2.ZERO, Vector2(DESIGN))
	var parts: Array = []
	for node_name: String in ["RunControls", "SkillCluster"]:
		var part := _control(node_name)
		assert_not_null(part, node_name)
		if part == null:
			return
		var area := part.get_global_rect()
		assert_true(canvas.encloses(area), "%s %s" % [node_name, area])
		for other: Array in parts:
			assert_false(area.intersects(other[1]), "%s over %s" % [node_name, other[0]])
		parts.append([node_name, area])
	var toast: Control = _main.get("_status_toast")
	for other: Array in parts:
		assert_false(toast.get_global_rect().intersects(other[1]), "toast under " + other[0])
	for row: Array in [["SkillCluster", "ClassSkillStrip"], ["RunControls", "OpenLoopSettings"]]:
		var inner := _control(row[1])
		assert_not_null(inner, row[1])
		if inner != null:
			assert_true(_control(row[0]).get_global_rect().grow(0.5).encloses(inner.get_global_rect()), row[1] + " in " + row[0])
	assert_gte(_control("SkillCluster").get_global_rect().position.y, 940.0, "top of the bar")
	assert_almost_eq(_control("SkillCluster").get_global_rect().get_center().x, canvas.get_center().x, 2.0, "centred")


func test_base_keeps_the_preview_and_has_no_strip() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _click("OpenSkillTree")
	assert_not_null(_view.get_node_or_null("SkillTreeLayer"), "the old preview")
	assert_null(_screen())
	await _escape()
	await _click("StartRun")
	assert_eq(_game.get_read_model()["app_state"], "RUNNING", _game.last_message)
	assert_null(_control("ClassSkillStrip"), "hidden without a resource pool")


## The arena's place in the window, after the camera has settled.
func _arena_frame() -> Array:
	await _settle(40)
	var arena: Node2D = _main.get("_arena_view")
	return [arena.position, arena.scale]


func _fall() -> void:
	var player: ActorRef = _game.director.player
	assert_true(_game.session.host().actor_state(player).apply_damage(DamageRequest.create_v101(player, player,
		StatBlock.create(1, 100000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)).killed)
	_game.step()
	assert_eq(_game.app_state, MvpGame.AppState.FAILED, _game.last_message)
	await _refresh_hud()


## The class strip makes the Rank I footer taller and a defeat drops it; the arena stays put.
func test_the_arena_stays_put_when_a_rank_one_run_fails() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _promote_in_menu(&"warrior")
	await _click("StartRun")
	_game.loop = null # No automatic command may leave the death screen, however slow the frames.
	var running: Array = await _arena_frame()
	await _fall()
	assert_null(_control("ClassSkillStrip"))
	assert_eq(await _arena_frame(), running, "FAILED")
	assert_eq(_game.app_state, MvpGame.AppState.FAILED, "still the death screen")
	_main.call("_refresh", _game.get_read_model(), true)
	assert_eq(await _arena_frame(), running, "rebuilt while FAILED")
	await _click("RetryWave")
	assert_eq(await _arena_frame(), running, "retried")
	var footer: Control = _main.get("_footer")
	await _fall()
	await _click("ReturnToMenu")
	assert_eq(footer.custom_minimum_size.y, 0.0, "the menu footer is its own height")


## Base also loses controls on defeat; preserve the published running frame
## even without a class strip, including a forced rebuild and retry.
func test_a_base_defeat_retains_running_footer_and_arena() -> void:
	if not _guard():
		return
	_seed_base(&"warrior")
	if not await _mount():
		return
	await _click("StartRun")
	_game.loop = null # No automatic command may leave the death screen, however slow the frames.
	assert_null(_control("ClassSkillStrip"), "Base has no class strip")
	var running: Array = await _arena_frame()
	var footer: Control = _main.get("_footer")
	var running_height := footer.size.y
	assert_gt(running_height, 0.0, "published running footer")
	await _fall()
	assert_null(_control("ClassSkillStrip"))
	assert_eq(await _arena_frame(), running, "Base FAILED")
	assert_eq(footer.size.y, running_height, "Base footer keeps running height")
	assert_eq(footer.custom_minimum_size.y, running_height, "the reserve survives defeat")
	assert_eq(_game.app_state, MvpGame.AppState.FAILED)
	_main.call("_refresh", _game.get_read_model(), true)
	assert_eq(await _arena_frame(), running, "Base rebuilt while FAILED")
	assert_eq(footer.size.y, running_height)
	await _click("RetryWave")
	assert_eq(await _arena_frame(), running, "Base retried")
	assert_eq(footer.size.y, running_height)
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	await _fall()
	await _click("ReturnToMenu")
	assert_eq(_game.app_state, MvpGame.AppState.MENU)
	assert_eq(footer.custom_minimum_size.y, 0.0, "the menu footer resets its reserve")
