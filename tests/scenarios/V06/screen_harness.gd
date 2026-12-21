extends Control
## Visual-evidence harness. Builds the real MvpMain with an ISOLATED profile store, then applies a
## fixture read model for states that are hard to reach by playing. Never touches the default profile.
## Use a disposable project with the bootstrap-style void-rebirth-test-<12 hex> user dir
## and matching absolute VOID_BOOTSTRAP_ISOLATED_USER. Launch from that isolated project:
## godot --path . res://tests/scenarios/V06/screen_harness.tscn -- mode=<name>
## Modes: menu, menu_failed, menu_pack, world, hud_conquest, hud_intermission, hud_boss,
## hud_enraged, hud_farm, hud_paused, hud_failed, hud_mage, menu_mage, world_unlocked
## world_unlocked is a labelled FIXTURE (area_02 unlocked but still coming soon); it is not a saved unlock.

const StockFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")

var _main: Control
var _mode: String = "menu"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("mode="):
			_mode = arg.substr(5)
	var dir := "user://v06_%d" % Time.get_ticks_usec()
	var store := ProfileSaveStore.create(dir)
	# Check the exact adapter scope before the intentional corrupt-file write.
	if not StockFixture._isolated_store(store) or DirAccess.dir_exists_absolute(dir):
		_refuse("Use a fresh bootstrap-style disposable project and user root.")
		return
	if _mode == "menu_failed":
		if DirAccess.make_dir_recursive_absolute(dir) != OK:
			_refuse("Could not stage the disposable corrupt-file fixture.")
			return
		var bad := FileAccess.open(dir + "/profile.json", FileAccess.WRITE)
		if bad == null:
			_refuse("Could not write the disposable corrupt-file fixture.")
			return
		bad.store_string("{ not a profile")
		bad.close()
	var main := StockFixture.new()
	if not main.inject_fixture(store, null):
		main.free()
		_refuse("Could not bind the explicit stock fixture.")
		return
	_main = main
	_main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main)
	await get_tree().process_frame
	if bool(_main.get("_profile_ready")) == (_mode == "menu_failed"):
		_refuse("The disposable stock profile did not reach the requested startup state.")
		return
	if _mode.begins_with("hud_"):
		_apply_hud_fixture()
	elif _mode == "menu_pack":
		_main.call("_toggle_menu_inventory")
	elif _mode == "menu_mage":
		(_main.get("_game") as MvpGame).select_character(&"mage")
	elif _mode == "world_unlocked":
		var model: Dictionary = (_main.get("_game") as MvpGame).get_read_model()
		model["areas"][1]["unlocked"] = true
		_main.set_process(false)
		_main.call("_refresh", model, true)


func _refuse(detail: String) -> void:
	push_error("V06 screen harness: " + detail)
	get_tree().quit(2)


func _apply_hud_fixture() -> void:
	var game: MvpGame = _main.get("_game")
	if _mode == "hud_mage":
		game.select_character(&"mage")
	game.start_run()
	for i: int in range(40):
		game.step()
	var model: Dictionary = game.get_read_model()
	model["wave"] = 17
	model["exp"] = 9
	model["player"]["hp"] = int(float(model["player"]["max_hp"]) * 0.62)
	match _mode:
		"hud_intermission":
			model["run_phase"] = "INTERMISSION"
		"hud_boss", "hud_enraged":
			model["wave"] = 30
			model["boss"] = {"present": true, "hp": 420, "max_hp": 600, "enraged": _mode == "hud_enraged", "position": Vector2.ZERO}
		"hud_farm":
			model["run_mode"] = "FARM"
			model["farm_cycle"] = 3
		"hud_paused":
			model["app_state"] = "PAUSED"
		"hud_failed":
			model["app_state"] = "FAILED"
			model["player"] = {}
	_main.set_process(false)
	_main.call("_refresh", model, true)
