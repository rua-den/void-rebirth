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


func test_editor_launch_log_is_repo_relative_without_overriding_release_log_path() -> void:
	assert_eq(String(ProjectSettings.get_setting("editor/run/main_run_args", "")), "--log-file docs/playtests/playtest-local.log -- --w2-reward-playtest")
	assert_eq(String(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log")), "user://logs/godot.log")
