extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"


func test_level_31_cast() -> void:
	_check_wave5_cast(&"assassin", 31, &"assassin_crescent_flurry")


func test_level_50_cast() -> void:
	_check_wave5_cast(&"assassin", 50, &"assassin_death_lotus", &"assassin_fan_of_knives")
