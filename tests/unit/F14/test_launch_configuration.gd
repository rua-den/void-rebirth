extends GutTest
## F14 normal-launch composition is explicit and target viewport remains 1080p.
## Input matrix: mouse click and keyboard focus/Enter/Space/Esc; no controller support.


func test_project_launches_mvp_and_keeps_bootstrap_fixture_available() -> void:
	assert_eq(
		str(ProjectSettings.get_setting("application/run/main_scene", "")),
		"res://game/presentation/mvp/mvp_main.tscn"
	)
	assert_true(ResourceLoader.exists("res://tests/scenarios/F00/bootstrap_smoke.tscn"))
	assert_true(ResourceLoader.exists("res://tests/scenarios/F14/mvp_launch_smoke.tscn"))
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)), 1920)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)), 1080)
	var scene := load("res://game/presentation/mvp/mvp_main.tscn") as PackedScene
	assert_not_null(scene)
	if scene != null:
		var instance: Node = scene.instantiate()
		assert_true(instance is Control)
		instance.free()
