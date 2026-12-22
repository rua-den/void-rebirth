extends "res://tests/integration/V101_LOOP_AREA_RUNTIME/area_conquest_case.gd"
## Area 02, waves 14-20 and the boss, at level 18.


func test_area_02_finale() -> void:
	_conquer(&"area_02", 18, RESUME_WAVE)
