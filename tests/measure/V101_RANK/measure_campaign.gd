extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"
## Diagnostic. Real rewarded route in a fresh isolated profile for every run.
## No points allocated, trial weapon, no purchased skills, no mid-run intervention.

func test_opening() -> void:
	if not _guard():
		return
	var area := OS.get_environment("CAMPAIGN_AREA").to_int()
	var job := OS.get_environment("CAMPAIGN_JOB")
	var level := OS.get_environment("CAMPAIGN_LEVEL").to_int()
	var run_seed := OS.get_environment("CAMPAIGN_SEED").to_int()
	var target := StringName("area_%02d" % area)
	var game := _edit(_promote(job), func(row: Dictionary) -> void:
		row["run_seed"] = run_seed
		row["level"] = level
		row["exp"] = 0
		row["earned_attribute_points"] = AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
		row["unspent_attribute_points"] = row["earned_attribute_points"]
		var cleared: Array = []
		var world: Dictionary = row["world_progress"]
		for i: int in range(4, area):
			var id := "area_%02d" % i
			cleared.append(id)
			world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
			if not world["area_unlocks"].has(id):
				world["area_unlocks"].append(id)
		row["skill_points"] = SkillPointLedger.earned_for(level, AttributeAllocation.RANK_1, cleared))
	game.async_boundary_checkpoint = false
	assert_true(game.select_area(target).accepted, game.last_message)
	if not _start(game):
		return
	assert_eq(game.director.run.area_id, target)
	var ticks := 0
	var damage := 0
	var kills := 0
	for n in 2400:
		var result := game.step()
		if result == null:
			break
		ticks += 1
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(game.director.player):
				damage += event.applied_damage
				if event.killed:
					kills += 1
	print("RANK,%d,%s,%d,%d,%d,%d,%d" % [area, job, level, run_seed, ticks, damage, kills])
	assert_gt(ticks, 0)
