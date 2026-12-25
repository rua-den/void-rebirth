extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"


func test_level_31_cast() -> void:
	_check_wave5_cast(&"wizard", 31, &"wizard_fireball")


func test_level_50_cast() -> void:
	_check_wave5_cast(&"wizard", 50, &"wizard_tome_storm", &"wizard_glyph_of_binding")
