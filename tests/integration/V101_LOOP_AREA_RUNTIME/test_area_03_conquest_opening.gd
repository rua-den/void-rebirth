extends "res://tests/integration/V101_LOOP_AREA_RUNTIME/area_conquest_case.gd"
## Area 03, waves 1-13, at level 29.


func test_area_03_opening() -> void:
	_conquer(&"area_03", 29, 1)
