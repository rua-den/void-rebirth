extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## W4-03: a promoted Brawler learns, slots, keeps and auto-casts an area skill in a real run.
## Mockup profile data only.


func test_learn_slot_save_reopen_then_one_auto_cast() -> void:
	if not _guard():
		return
	var game := _build(31, {}, [], &"brawler")
	_ok(game, &"learn", &"brawler_rising_dragon")
	_ok(game, &"set_slot", &"brawler_rising_dragon", 0)
	var accepted := game._v101.snapshot()
	game = _reopen()
	assert_eq(game._v101.snapshot(), accepted)
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["learned"], build["loadout"], build["points"]],
		[{"brawler_rising_dragon": 1}, ["brawler_rising_dragon"], 0])
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_resource"],
		{"id": "chi", "amount_x100": 0, "capacity_x100": 10000})
	var before: Array = [0]
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		if _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null:
			return true
		before[0] = _rage(game)
		return false), "Rising Dragon never cast")
	assert_gte(before[0], 3000)
	# 3000 paid once; the same tick may add one regeneration and one combo gain.
	assert_between(_rage(game), before[0] - 3000, before[0] - 2100)
	var slot: Dictionary = game.get_read_model()["class_slots"][0]
	assert_eq([slot["skill_id"], slot["cost_x100"], slot["cooldown_total"]],
		[&"brawler_rising_dragon", 3000, 480])
	assert_between(int(slot["cooldown_remaining"]), 479, 480)
	var damage: Array = []
	var starts: Array = [0]
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		if _hero_started(game, result, ActionDef.CLASS_ACTIVE) != null:
			starts[0] += 1
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.action_def_id == &"brawler_rising_dragon":
				damage.append(event.applied_damage)
		return not damage.is_empty(), 60), "no damage")
	assert_gt(int(damage[0]), 0)
	assert_eq(starts[0], 0, "one cast only while the cooldown runs")


## Lv.50 opens Hundred Fists through 6 SP in the branch; rank and slot order survive a reopen.
func test_hundred_fists_and_rend_learn_and_bind_at_level_50() -> void:
	if not _guard():
		return
	var game := _build(50, {}, [], &"brawler")
	_ok(game, &"learn", &"brawler_rising_dragon")
	for ignored: int in 3:
		_ok(game, &"rank_up", &"brawler_rising_dragon")
	_ok(game, &"learn", &"brawler_hundred_fists")
	_ok(game, &"learn", &"brawler_rend")
	_ok(game, &"set_slot", &"brawler_hundred_fists", 0)
	_ok(game, &"set_slot", &"brawler_rend", 1)
	game = _reopen()
	var build: Dictionary = game.get_read_model()["skill_build"]
	assert_eq([build["learned"], build["loadout"], build["points"]],
		[{"brawler_rising_dragon": 4, "brawler_hundred_fists": 1, "brawler_rend": 1},
		["brawler_hundred_fists", "brawler_rend"], 12])
	if not _start(game):
		return
	assert_eq(game.get_read_model()["class_slots"].map(func(row: Dictionary) -> StringName:
		return row["skill_id"]), [&"brawler_hundred_fists", &"brawler_rend"])
	var seen: Dictionary = {}
	assert_true(_step_until(game, func(result: StepResult) -> bool:
		var event := _hero_started(game, result, ActionDef.CLASS_ACTIVE)
		if event != null:
			seen[event.action_def_id] = true
		return seen.size() == 2), str(seen))
