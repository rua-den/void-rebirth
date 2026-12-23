extends "res://tests/integration/V101_LOOP_AREA_RUNTIME/area_conquest_case.gd"
## Area 03, waves 1-13, at level 29.


func test_area_03_opening() -> void:
	_conquer(&"area_03", 29, 1, [
		"ms.first_kill.brute", "ms.first_kill.grunt", "ms.first_kill.shieldbearer",
		"ms.first_kill.spitter", "ms.first_kill.swarmer", "ms.first_silver"])
