extends "res://tests/integration/V101_W1_ACTIONS/v101_entry_case.gd"
## Sword and Wand at all four play speeds; alone because it is the longest case.


func test_real_seeded_sword_and_wand_keep_same_actions_rewards_and_hp_at_all_four_speeds() -> void:
	for family: StringName in [&"sword", &"wand"]:
		var baseline: Dictionary = await _seeded_scene_matrix_trial(family, 60, 1, false)
		for fps: int in [30, 60, 120]:
			for scale: int in [1, 2, 3, 4]:
				var with_view: Dictionary = await _seeded_scene_matrix_trial(family, fps, scale, true)
				assert_eq(with_view, baseline, "%s / %d simulated render fps / %dx scale" % [family, fps, scale])
