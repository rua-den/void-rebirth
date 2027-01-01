extends SceneTree
## Offline tool for the design board (docs/board): runs the real W2 reward-playtest launch and
## saves one WebP per screen, plus a list of the visible buttons per shot for navigation.
## Run with APPDATA/LOCALAPPDATA pointed at a throwaway copy of a save: the game writes there.
## Usage: godot --path . --rendering-driver opengl3 --resolution 1920x1080
##   -s res://tools/board/capture_screens.gd -- <out-dir>

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")

var _out: String = ""
var _main: Control
var _missing: Array[String] = []
var _index: Dictionary = {}


class FlagMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray(["--w2-reward-playtest"])


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("capture_screens: needs <out-dir> and a native window")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_main = MAIN.instantiate() as Control
	_main.set_script(FlagMain)
	root.add_child(_main)
	await _frames(40)
	if _visible("CloseAway"):
		await _shot("away-summary", "Away summary")
		await _press("CloseAway")
	await _shot("menu", "Main menu")
	if await _press("MoreActions"):
		await _shot("menu-more", "Main menu, more actions")
		await _press("MoreActions")
	if await _press("MenuInventory"):
		await _shot("pack", "Bag and equipment")
		if await _press_first("Item_*"):
			await _shot("pack-compare", "Bag, item comparison")
		await _press("PackClose")
	if await _press("PackSkills") or await _open_pack_skills():
		await _shot("pack-skills", "Bag, skills tab")
		await _escape()
		await _escape()
	if await _press("OpenSkillTree"):
		await _shot("skill-build", "Skill build")
		if await _click("Card_warrior_rampage"):
			await _shot("skill-build-card", "Skill build, another skill selected")
		if await _click("EditLoadout"):
			await _shot("skill-loadout-edit", "Skill build, editing the loadout")
		await _escape()
		await _escape()
	if await _press("OpenTactics"):
		await _shot("tactics", "Tactics")
		await _escape()
	if await _press("OpenCodex"):
		await _shot("codex", "Codex")
		await _escape()
	if await _press("OpenBounties"):
		await _shot("bounties", "Bounties")
		await _press("CloseBounties")
		await _escape()
	if await _press("OpenRankUp"):
		await _shot("rank-up", "Rank up requirements")
		await _press("CancelRankUp")
		await _escape()
	if await _press("OpenAudioSettings"):
		await _shot("settings", "Settings")
		await _press("AudioClose")
	if await _press("StartRun"):
		await _seconds(0.8)
		await _shot("battle-start", "Battle, first second")
		for step: int in 30:
			await _seconds(0.9)
			if step in [3, 8, 14, 22, 29]:
				await _shot("battle-%02d" % step, "Battle, frame %d" % step)
		if await _press("CombatInventory"):
			await _shot("battle-pack", "Bag opened during battle")
			await _press("PackClose")
		if await _press("EnterSimulation"):
			await _seconds(3.0)
			await _shot("simulation", "Simulation dashboard")
			await _press("SimulationReturnToMenu")
		await _press("ReturnToMenu")
		await _frames(30)
	# An unconquered area starts at its boss wave once its ordinary waves are done.
	await _press("Area_area_03")
	if await _press("StartRun"):
		await _seconds(0.8)
		await _shot("boss-start", "Boss fight, first second")
		for step: int in 16:
			await _seconds(0.8)
			if step in [3, 6, 9, 12, 15]:
				await _shot("boss-%02d" % step, "Boss fight, frame %d" % step)
	var file := FileAccess.open(_out.path_join("screens.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_index, " "))
	file.close()
	print("BOARD_SCREENS saved=", _index.size(), " missing=", _missing)
	quit(0)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _seconds(duration: float) -> void:
	await create_timer(duration).timeout
	await _frames(1)


func _visible(node_name: String) -> bool:
	var button := _main.find_child(node_name, true, false) as BaseButton
	return button != null and button.is_visible_in_tree() and not button.disabled


func _press(node_name: String) -> bool:
	if not _visible(node_name):
		_missing.append(node_name)
		return false
	(_main.find_child(node_name, true, false) as BaseButton).pressed.emit()
	await _frames(20)
	return true


func _press_first(pattern: String) -> bool:
	for node: Node in _main.find_children(pattern, "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			await _frames(20)
			return true
	_missing.append(pattern)
	return false


func _escape() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(4)
	await _frames(16)


## Custom controls that are not buttons get a real pointer click at their centre.
func _click(node_name: String) -> bool:
	var control := _main.find_child(node_name, true, false) as Control
	if control == null or not control.is_visible_in_tree():
		_missing.append(node_name)
		return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await _frames(3)
	await _frames(16)
	return true


func _open_pack_skills() -> bool:
	return await _press("MenuInventory") and await _press("PackSkills")


func _shot(key: String, title: String) -> void:
	await _frames(3)
	var image := root.get_viewport().get_texture().get_image()
	image.save_webp(_out.path_join(key + ".webp"), true, 0.86)
	var buttons: Array[String] = []
	for node: Node in _main.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not String(button.name).begins_with("@"):
			buttons.append(String(button.name) + ("(off)" if button.disabled else ""))
	_index[key] = {"title": title, "size": [image.get_width(), image.get_height()]}
	print("SHOT ", key, " buttons=", ",".join(buttons))
