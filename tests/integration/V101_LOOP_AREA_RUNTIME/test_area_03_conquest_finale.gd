extends "res://tests/integration/V101_LOOP_AREA_RUNTIME/area_conquest_case.gd"
## Area 03, waves 14-20 and the boss, at level 29.


func test_area_03_finale() -> void:
	_conquer(&"area_03", 29, RESUME_WAVE, [
		"ms.first_kill.brute", "ms.first_kill.grunt", "ms.first_kill.quarry_colossus",
		"ms.first_kill.shieldbearer", "ms.first_kill.spitter", "ms.first_kill.swarmer",
		"ms.first_silver", "ms.mastery.sword.8"])
