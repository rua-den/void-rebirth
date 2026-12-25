extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## W3-11: the class pool, the slotted actives and War Cry in a real run.


func test_a_warrior_without_a_slotted_skill_still_has_the_pool() -> void:
	if not _guard():
		return
	var game := _promote()
	var model := game.get_read_model()
	assert_eq([model["class_resource"], model["class_slots"]], [{}, []], "no pool in the menu")
	if not _start(game):
		return
	model = game.get_read_model()
	assert_eq(model["class_resource"], {"id": "rage", "amount_x100": 0, "capacity_x100": 10000})
	assert_eq(model["class_slots"], [])
	assert_eq(model["skill_build"], {}, "the build is menu data")
	assert_true(_step_until(game, func(_r: StepResult) -> bool: return _rage(game) >= 700))
	assert_eq(game.get_read_model()["class_resource"]["amount_x100"], _rage(game))
	assert_true(game.return_to_menu().accepted, game.last_message)
	assert_eq(game.get_read_model()["class_resource"], {})


func test_a_base_character_and_another_profession() -> void:
	if not _guard():
		return
	var game := _open()
	assert_true(game.equip(_weapon(game, &"sword"), game._v101.revision()).accepted)
	assert_eq(game.get_read_model()["skill_build"], {})
	if not _start(game):
		return
	var model := game.get_read_model()
	assert_eq([model["class_resource"], model["class_slots"]], [{}, []])
	assert_eq(_rage(game), -1)
	_close()
	_wipe()
	game = _promote(&"archer")
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq(build["profession"], "archer")
	assert_true("archer_volley" in build["available"])
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_resource"],
		{"id": "focus", "amount_x100": 10000, "capacity_x100": 10000})
	assert_eq(game.get_read_model()["class_slots"], [])


## War Cry: paid with Rage earned in the run, then Haste with the Sword synergy. Rank 1 makes
## the Sword's 12/30 an 11/27, rank 5 a 10/25.
func test_war_cry_casts_by_itself_and_speeds_up_the_sword() -> void:
	if not _guard():
		return
	for expected: Array in [[1, 11380, 11, 27], [5, 12300, 10, 25]]:
		var game := _build(60, {"warrior_war_cry": expected[0]}, ["warrior_war_cry"])
		if not _start(game):
			return
		assert_eq(_rage(game), 0)
		var slots: Array = game.get_read_model()["class_slots"]
		assert_eq(slots, [{"skill_id": &"warrior_war_cry", "cost_x100": 3000, "cooldown_remaining": 0,
			"cooldown_total": 900, "ready": false}])
		var before: Array = [0]
		var cast := func(result: StepResult) -> bool:
			var event := _hero_started(game, result, ActionDef.CLASS_ACTIVE)
			if event != null:
				assert_eq([event.action_def_id, event.release_tick - event.start_tick,
					event.end_tick - event.start_tick], [&"warrior_war_cry", 4, 16])
				return true
			before[0] = _rage(game)
			return false
		assert_true(_step_until(game, cast), "War Cry never cast")
		assert_gte(before[0], 3000)
		assert_lt(_rage(game), before[0] - 2000, "3000 paid once; the same tick may earn some back")
		assert_gt(int(game.get_read_model()["class_slots"][0]["cooldown_remaining"]), 800)
		var sword := func(result: StepResult) -> bool:
			var event := _hero_started(game, result, ActionDef.NORMAL)
			if event == null or not game.session.host().actor_statuses(game.director.player).has(StatusDef.HASTE):
				return false
			assert_eq(_live(game).combat_stats().attack_speed, expected[1])
			assert_eq([event.release_tick - event.start_tick, event.end_tick - event.start_tick],
				[expected[2], expected[3]])
			return true
		assert_true(_step_until(game, sword), "no hasted sword swing")
		assert_eq(_live(game).final_stats().attack_speed, 10000, "the status is not in the paired stats")
		# Rewards paid while the Haste is up still match the live actor.
		var exp := int(game._v101.selected_row()["exp"])
		assert_true(_step_until(game, func(_r: StepResult) -> bool:
			return (int(game._v101.selected_row()["exp"]) > exp
				and game.session.host().actor_statuses(game.director.player).has(StatusDef.HASTE))))
		assert_false(game.last_message.begins_with("Reward rejected"), game.last_message)
		_close()
		_wipe()


func test_both_slots_bind_in_order_and_a_retry_starts_with_an_empty_pool() -> void:
	if not _guard():
		return
	var game := _build(60, {"warrior_rending_slash": 1, "warrior_war_cry": 1},
		["warrior_rending_slash", "warrior_war_cry"])
	if not _start(game):
		return
	var ids := func() -> Array:
		return game.get_read_model()["class_slots"].map(func(row: Dictionary) -> StringName: return row["skill_id"])
	assert_eq(ids.call(), [&"warrior_rending_slash", &"warrior_war_cry"])
	var seen: Dictionary = {}
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		var event := _hero_started(game, result, ActionDef.CLASS_ACTIVE)
		if event != null:
			seen[event.action_def_id] = true
		return seen.size() == 2), str(seen))
	var ready := func() -> bool:
		return game.get_read_model()["class_slots"].any(func(row: Dictionary) -> bool: return row["ready"])
	assert_true(_step_until(game, func(_r: StepResult) -> bool: return ready.call()), "no slot became ready")
	assert_true(game.set_paused(true).accepted)
	assert_false(ready.call(), "nothing is ready while paused")
	assert_true(game.set_paused(false).accepted)
	assert_true(ready.call())
	var foe: ActorRef
	assert_true(_step_until(game, func(_r: StepResult) -> bool:
		return game.session.host().actor_count(Combatant.Team.ENEMY) > 0))
	for body: CombatantSnapshot in game.session.snapshot().actors:
		if body.team == Combatant.Team.ENEMY:
			foe = body.actor.actor
	assert_true(_live(game).apply_damage(DamageRequest.create_v101(foe, game.director.player,
		StatBlock.create(1, 100000, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)).killed)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq([game.get_read_model()["class_resource"], game.get_read_model()["class_slots"]], [{}, []])
	assert_true(game.retry().accepted, game.last_message)
	game.clock().set_process(false)
	assert_eq(_rage(game), 0)
	assert_eq(ids.call(), [&"warrior_rending_slash", &"warrior_war_cry"])


func test_learn_slot_save_reopen_then_cast() -> void:
	if not _guard():
		return
	var game := _build(31, {}, [])
	_ok(game, &"learn", &"warrior_rending_slash")
	_ok(game, &"set_slot", &"warrior_rending_slash", 0)
	var accepted := game._v101.snapshot()
	game = _reopen()
	assert_eq(game._v101.snapshot(), accepted)
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["learned"], build["loadout"], build["points"]],
		[{"warrior_rending_slash": 1}, ["warrior_rending_slash"], 0])
	if not _start(game):
		return
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		return _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null))


## Rage starts at 0 and, up to the first cast, is exactly 600 per damaging Sword impact,
## 400 per impact taken and 100 per 30 ticks: nothing else feeds it (V101-D46, D47).
func test_rage_before_the_first_cast_is_hits_dealt_taken_and_regen() -> void:
	if not _guard():
		return
	var game := _build(60, {"warrior_war_cry": 1}, ["warrior_war_cry"])
	if not _start(game):
		return
	var steps: Array = [0]
	var dealt: Dictionary = {}
	var taken: Dictionary = {}
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		steps[0] += 1
		if _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null:
			return true
		for event: SimEvent in result.events:
			if event.type != SimEvent.ATTACK_HIT or event.applied_damage <= 0:
				continue
			var key := [event.actor.actor_id, event.action_sequence, event.impact_index, event.tick]
			if event.actor.equals(game.director.player):
				dealt[key] = true
			elif event.other_actor.equals(game.director.player):
				taken[key] = true
		@warning_ignore("integer_division")
		var regen: int = 100 * ((steps[0] - 1) / 30)
		assert_eq(_rage(game), 600 * dealt.size() + 400 * taken.size() + regen, "step %d" % steps[0])
		return false))
	assert_between(dealt.size(), 1, 5, "3000 needs at most five Sword hits")
