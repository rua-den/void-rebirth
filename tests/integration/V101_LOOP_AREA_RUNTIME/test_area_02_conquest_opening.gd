extends "res://tests/integration/V101_LOOP_AREA_RUNTIME/area_conquest_case.gd"
## Area 02, waves 1-13, at level 18.


func test_area_02_opening() -> void:
	_conquer(&"area_02", 18, 1, [
		"ms.first_kill.brute", "ms.first_kill.grunt", "ms.first_kill.spitter", "ms.first_kill.swarmer",
		"ms.first_silver"])
