extends SceneTree
## Run GUT through its programmatic options so it doesn't consume the real game
## input from OS.get_cmdline_user_args(). The project under test stays on the
## literal --w2-playtest launch argument, without a policy injection.

const GutConfig = preload("res://addons/gut/gut_config.gd")
const RUNNER = preload("res://addons/gut/gui/GutRunner.tscn")
const SUITE: String = "res://tests/integration/V101_W2_BASE/test_w2_playtest_composition.gd"
const CASE: String = "test_real_entry_fixture_uses_all_five_normals_and_active_buttons_and_recovers_failed_atomic_swaps_and_return"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var user_args := OS.get_cmdline_user_args()
	var report := OS.get_environment("VOID_W2_OWNER_JUNIT")
	if user_args != PackedStringArray(["--w2-playtest"]) or not report.is_absolute_path():
		push_error("Use a disposable test project and user root, with exactly -- --w2-playtest and an absolute VOID_W2_OWNER_JUNIT.")
		quit(2)
		return
	var config := GutConfig.new()
	config.options.tests = [SUITE]
	config.options.unit_test_name = CASE
	config.options.junit_xml_file = report
	config.options.should_exit = true
	var runner := RUNNER.instantiate()
	runner.set_gut_config(config)
	root.add_child(runner)
	runner.run_tests(false)
