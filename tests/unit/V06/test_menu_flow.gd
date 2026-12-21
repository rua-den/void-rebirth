extends GutTest
## V06 through the real composition root with an ISOLATED profile store (never the default user profile).

const StockFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")

var _dirs: Array[String] = []


func after_each() -> void:
	for dir: String in _dirs:
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + file)
		DirAccess.remove_absolute(dir)
	_dirs.clear()
	get_tree().auto_accept_quit = true


func _launch(corrupt: bool) -> Control:
	var dir := "user://v06_test_%d" % Time.get_ticks_usec()
	var store := ProfileSaveStore.create(dir)
	var safe := StockFixture._isolated_store(store) and not DirAccess.dir_exists_absolute(dir)
	assert_true(safe, "Refuse writes outside a fresh disposable bootstrap fixture.")
	if not safe:
		return null
	var created := DirAccess.make_dir_recursive_absolute(dir)
	assert_eq(created, OK)
	if created != OK:
		return null
	_dirs.append(dir)
	if corrupt:
		var bad := FileAccess.open(dir + "/profile.json", FileAccess.WRITE)
		assert_not_null(bad, "Only corrupt the disposable fixture file.")
		if bad == null:
			return null
		bad.store_string("{ not a profile")
		bad.close()
	var main := StockFixture.new()
	var injected := main.inject_fixture(store, null)
	assert_true(injected, "Bind the same stock scene and store through the test-only adapter.")
	if not injected:
		main.free()
		return null
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child_autofree(main)
	await wait_process_frames(4)
	return main


func _escape() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


func test_ready_menu_lands_focus_on_start_and_escape_closes_the_pack() -> void:
	var main: Control = await _launch(false)
	if main == null:
		return
	var start := main.find_child("StartRun", true, false) as Button
	assert_not_null(start)
	assert_false(start.disabled)
	assert_eq(main.get_viewport().gui_get_focus_owner(), start, "keyboard lands on the primary action")
	main.call("_toggle_menu_inventory")
	await wait_process_frames(2)
	assert_true(bool(main.get("_menu_inventory_open")))
	assert_not_null(main.find_child("PackAndEquipment", true, false))
	main.call("_unhandled_key_input", _escape())
	await wait_process_frames(2)
	assert_false(bool(main.get("_menu_inventory_open")), "Escape is back navigation from the pack")
	assert_null(main.find_child("PackAndEquipment", true, false), "no orphan panel remains")
	assert_not_null(main.find_child("Area_area_01", true, false))
	assert_eq(String((main.get("_last_model") as Dictionary).get("app_state", "")), "MENU", "browsing never starts a run")


func test_escape_in_menu_without_pack_does_nothing() -> void:
	var main: Control = await _launch(false)
	if main == null:
		return
	main.call("_unhandled_key_input", _escape())
	assert_false(bool(main.get("_menu_inventory_open")))
	assert_eq(String((main.get("_last_model") as Dictionary).get("app_state", "")), "MENU")


func test_startup_load_failure_keeps_every_command_disabled() -> void:
	var main: Control = await _launch(true)
	if main == null:
		return
	assert_push_warning("Profile load failed")
	assert_false(bool(main.get("_profile_ready")))
	assert_true(bool(main.get("_startup_load_failed")))
	for button_name: String in ["StartRun", "MenuInventory", "Select_warrior", "Select_mage", "Area_area_01"]:
		assert_true((main.find_child(button_name, true, false) as Button).disabled, button_name)
	assert_not_null(main.find_child("ProfileBanner", true, false))
	assert_true(String(main.get("_feedback")).contains("PROFILE LOAD FAILED"))
	var quit_button := main.find_child("QuitButton", true, false) as Button
	assert_eq(quit_button.text, "QUIT WITHOUT SAVING")
	assert_eq(main.get_viewport().gui_get_focus_owner(), quit_button, "the only usable control takes focus")
	var source := Object.new()
	main.call("_dispatch", func() -> Dictionary: return {"accepted": true}, "Run started")
	assert_true(String(main.get("_feedback")).contains("PROFILE LOAD FAILED") or String(main.get("_feedback")).contains("PROFILE UNAVAILABLE"))
	assert_true((main.get("_pending_actions") as Dictionary).is_empty(), "no command was sent")
	source.free()
	_release_unattached_clock(main)


func test_failed_load_never_overwrites_or_creates_a_profile() -> void:
	var main: Control = await _launch(true)
	if main == null:
		return
	assert_push_warning("Profile load failed")
	var dir: String = _dirs[0]
	assert_false(FileAccess.file_exists(dir + "/profile.json"), "startup failure must not write a replacement save")
	main.call("_exit_tree")
	assert_false(FileAccess.file_exists(dir + "/profile.json"), "leaving without a profile cannot write either")
	_release_unattached_clock(main)


func test_retry_save_and_quit_text_is_preserved_after_rebuild() -> void:
	var main: Control = await _launch(false)
	if main == null:
		return
	main.set("_quit_retry_required", true)
	main.call("_refresh", main.call("_current_read_model"), true)
	await wait_process_frames(2)
	assert_eq((main.find_child("QuitButton", true, false) as Button).text, "RETRY SAVE & QUIT")
	main.set("_quit_retry_required", false)
	main.set("_quit_checkpointed", true)


## A failed startup never attaches the simulation clock to the tree; free it so the test leaks nothing.
func _release_unattached_clock(main: Control) -> void:
	var clock: Node = (main.get("_game") as MvpGame).clock()
	if clock.get_parent() == null:
		clock.free()
