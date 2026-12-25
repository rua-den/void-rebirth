extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"


func test_level_31_cast() -> void:
	_check_wave5_cast(&"archer", 31, &"archer_volley")


func test_level_50_cast() -> void:
	_check_wave5_cast(&"archer", 50, &"archer_trap", &"archer_volley")


func test_heavy_bolt_does_not_commit_to_a_target_already_falling_to_a_shot() -> void:
	if not _guard():
		return
	var game := _build(31, {"archer_heavy_bolt": 1}, ["archer_heavy_bolt"], &"archer")
	game = _edit(game, func(row: Dictionary) -> void: row["run_seed"] = 23)
	assert_true(game.select_area(&"area_03").accepted)
	if not _start(game):
		return
	var first := [-1]
	var landed := _step_until(game, func(result: StepResult) -> bool:
		for event: SimEvent in result.events:
			if event.action_def_id != &"archer_heavy_bolt":
				continue
			if event.type == SimEvent.ACTION_STARTED and first[0] < 0:
				first[0] = event.action_sequence
			if event.type == SimEvent.ATTACK_HIT and event.action_sequence == first[0]:
				return true
		return false, 1200)
	assert_true(landed, "The first charged cast hits before the attempt ends.")
