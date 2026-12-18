extends GutTest
## Entry binding only: use the configured real scene and original binder without
## mounting or initializing it. This never creates, reads, or removes a save.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const FIXTURE := preload("res://tests/support/v101_mvp_scene_fixture.gd")
const REWARD_DIR := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const ALIAS := V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG


class ArgsMain extends "res://game/presentation/mvp/mvp_main.gd":
	var arguments := PackedStringArray()
	var engine_arguments := PackedStringArray()

	func _launch_user_args() -> PackedStringArray:
		return arguments

	func _launch_engine_args() -> PackedStringArray:
		return engine_arguments


func _entry(args: PackedStringArray, engine_args: PackedStringArray = PackedStringArray()) -> Control:
	var scene := MAIN.instantiate() as Control
	scene.set_script(ArgsMain)
	scene.set("arguments", args)
	scene.set("engine_arguments", engine_args)
	return scene


func _assert_product(args: PackedStringArray, engine_args: PackedStringArray = PackedStringArray()) -> void:
	var scene := _entry(args, engine_args)
	var diag := ValidationResult.new()
	scene.call("_bind_entry_profile", diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_null(scene.get("profile_store"), str(args))
	assert_null(scene.get("_game"), "Binder must not initialize gameplay or a save.")
	var runtime := scene.get("v101_profile_runtime") as V101ProfileRuntime
	assert_not_null(runtime, str(args))
	if runtime != null:
		assert_true(runtime.uses_w2_reward_playtest(), str(args))
		assert_true(runtime.uses_reward_playtest_rank1(), str(args))
		assert_true(bool(runtime.get("_w2_mastery_binding_enabled")), str(args))
		assert_eq(runtime.bound_store().save_directory, REWARD_DIR)
		assert_false(runtime.is_ready(), "No profile is initialized during routing.")
	scene.free()


func test_ordinary_render_options_and_f5_alias_bind_the_same_reward_entry() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var editor := String(ProjectSettings.get_setting("editor/run/main_run_args", "")).split(" ", false)
	var separator := editor.find("--")
	assert_gt(separator, 0)
	if separator <= 0:
		return
	var f5 := editor.slice(separator + 1)
	assert_eq(f5, PackedStringArray([ALIAS]))
	_assert_product(PackedStringArray())
	_assert_product(PackedStringArray(["--warrior-body-atlas", "--no-static-cache"]))
	_assert_product(f5)
	_assert_product(PackedStringArray(["--grunt-part-atlas", ALIAS, "--no-static-cache"]))
	_assert_product(PackedStringArray(), PackedStringArray(["--rendering-method", "gl_compatibility"]))


func test_retired_malformed_and_conflicting_w2_options_never_bind_a_store() -> void:
	var cases := [
		PackedStringArray(["--w2-playtest"]),
		PackedStringArray(["--w2-playtest", ALIAS]),
		PackedStringArray([ALIAS, "--w2-playtest"]),
		PackedStringArray([ALIAS, ALIAS]),
		PackedStringArray(["--w2-reward-playtest=true"]),
		PackedStringArray(["--W2-REWARD-PLAYTEST"]),
		PackedStringArray([" --w2-reward-playtest "]),
		PackedStringArray(["--w2_reward_playtest"]),
		PackedStringArray(["--w2-reward"]),
		PackedStringArray(["--w2"]),
		PackedStringArray(["--no-static-cache", "--w2-unknown", ALIAS]),
	]
	for args: PackedStringArray in cases:
		var scene := _entry(args)
		var diag := ValidationResult.new()
		scene.call("_bind_entry_profile", diag)
		assert_false(diag.is_valid(), str(args))
		assert_null(scene.get("profile_store"), str(args))
		assert_null(scene.get("v101_profile_runtime"), str(args))
		assert_null(scene.get("_game"), str(args))
		scene.free()


func test_misplaced_w2_flags_are_not_silently_treated_as_no_arguments() -> void:
	var cases := [
		[PackedStringArray(), PackedStringArray([V101W2PlaytestPolicy.LAUNCH_FLAG])],
		[PackedStringArray(), PackedStringArray([ALIAS])],
		[PackedStringArray([ALIAS]), PackedStringArray([ALIAS])],
		[PackedStringArray([ALIAS]), PackedStringArray(["--W2-unknown"])],
	]
	for entry: Array in cases:
		var scene := _entry(entry[0], entry[1])
		var diag := ValidationResult.new()
		scene.call("_bind_entry_profile", diag)
		assert_false(diag.is_valid(), str(entry))
		assert_null(scene.get("profile_store"))
		assert_null(scene.get("v101_profile_runtime"))
		assert_null(scene.get("_game"))
		scene.free()


func test_product_binder_rejects_explicit_stock_and_typed_injection() -> void:
	var stock_scene := _entry(PackedStringArray())
	stock_scene.set("profile_store", ProfileSaveStore.create())
	var diag := ValidationResult.new()
	stock_scene.call("_bind_entry_profile", diag)
	assert_false(diag.is_valid())
	assert_null(stock_scene.get("profile_store"))
	assert_null(stock_scene.get("v101_profile_runtime"))
	stock_scene.free()

	var typed_scene := _entry(PackedStringArray([ALIAS]))
	var typed := V101W2RewardComposer.create_rank1_candidate(ValidationResult.new())
	assert_not_null(typed)
	if typed != null:
		typed_scene.set("v101_profile_runtime", typed)
		diag = ValidationResult.new()
		typed_scene.call("_bind_entry_profile", diag)
		assert_false(diag.is_valid())
		assert_null(typed_scene.get("profile_store"))
		assert_null(typed_scene.get("v101_profile_runtime"))
		assert_false(typed.is_ready())
	typed_scene.free()


func test_separate_adapter_requires_one_explicit_inert_fixture() -> void:
	var scene := MAIN.instantiate() as Control
	scene.set_script(FIXTURE)
	var stock := ProfileSaveStore.create()
	var diag := ValidationResult.new()
	var w1 := FIXTURE.make_w1(diag)
	assert_not_null(w1, diag.summary())
	if w1 == null:
		scene.free()
		return
	assert_false(bool(scene.call("inject_fixture", null, null)))
	assert_false(bool(scene.call("inject_fixture", stock, w1)))
	assert_true(bool(scene.call("inject_fixture", null, w1)))
	assert_false(bool(scene.call("inject_fixture", stock, null)))
	scene.call("_bind_entry_profile", diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_null(scene.get("profile_store"))
	assert_eq(scene.get("v101_profile_runtime"), w1)
	assert_false(w1.uses_w2_playtest())
	assert_false(w1.is_ready(), "Historical W1 composition also remains inert.")
	scene.free()
