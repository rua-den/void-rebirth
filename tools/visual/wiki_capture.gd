extends SceneTree
## Offline tool: runs the real W2 reward-playtest launch in a native window and saves viewport PNGs.
## It writes only to --out and must run with APPDATA/LOCALAPPDATA pointed at a throwaway folder,
## because the game keeps its profile in the user directory.
## Usage: godot --path . --rendering-driver opengl3 --resolution 1600x900 -s res://tools/visual/wiki_capture.gd -- <out-dir>

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")

var _out: String = ""
var _failures: Array[String] = []
var _saved: Array[String] = []


class FlagMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray(["--w2-reward-playtest"])


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("wiki_capture: needs <out-dir> and a native window")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var main := MAIN.instantiate() as Control
	main.set_script(FlagMain)
	root.add_child(main)
	await _frames(20)
	await _shot("01-base-menu")
	await _press(main, "MenuInventory")
	await _shot("02-pack-popup-6x5")
	await _press_first(main, "Item_*")
	await _shot("03-pack-item-compare")
	await _press(main, "OpenPackSalvage")
	await _shot("04-pack-salvage-confirm")
	await _press(main, "CancelPackSalvage")
	await _press_first(main, "Deposit_*")
	await _shot("05-pack-stash-store")
	await _press_first(main, "Item_*")
	await _press_first(main, "Equip_*")
	await _shot("06-pack-after-equip")
	await _press(main, "PackClose")
	await _shot("07-base-menu-equipped")
	await _press(main, "StartRun")
	await _frames(10)
	for step in 3:
		await _press(main, "CycleSpeed")
	await _seconds(4.0)
	await _shot("08-battle-early")
	await _press_when_ready(main, "W2WeaponActive", 6.0)
	await _seconds(0.4)
	await _shot("09-battle-skill-cooldown")
	await _seconds(25.0)
	await _shot("10-battle-wave-progress")
	await _press(main, "CombatInventory")
	await _press_first(main, "Item_*")
	await _shot("11-battle-pack-weapon-swap")
	await _press(main, "PackClose")
	await _seconds(1.0)
	await _press(main, "ReturnToMenu")
	await _frames(20)
	await _shot("12-return-to-menu")
	await _press_first(main, "Allocate_*")
	await _shot("13-attribute-allocation")
	print("WIKI_CAPTURE saved=", _saved.size(), " failures=", _failures.size())
	for line: String in _failures:
		print("WIKI_CAPTURE_FAIL ", line)
	quit(1 if not _failures.is_empty() else 0)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _seconds(duration: float) -> void:
	await create_timer(duration).timeout
	await _frames(2)


func _press(main: Node, node_name: String) -> void:
	var button := main.find_child(node_name, true, false) as BaseButton
	if button == null or button.disabled or not button.is_visible_in_tree():
		_failures.append("button unavailable: " + node_name)
		return
	button.pressed.emit()
	await _frames(6)


func _press_when_ready(main: Node, node_name: String, timeout: float) -> void:
	var waited := 0.0
	while waited < timeout:
		var button := main.find_child(node_name, true, false) as BaseButton
		if button != null and not button.disabled and button.is_visible_in_tree():
			button.pressed.emit()
			await _frames(6)
			return
		await _seconds(0.1)
		waited += 0.1
	_failures.append("never ready: " + node_name)


func _press_first(main: Node, pattern: String) -> void:
	for node: Node in main.find_children(pattern, "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			await _frames(6)
			return
	_failures.append("no button matches " + pattern)


func _press_text(main: Node, prefix: String) -> void:
	for node: Node in main.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.text.begins_with(prefix) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			await _frames(6)
			return
	_failures.append("no button with text " + prefix)


func _open_first_item(main: Node) -> void:
	for node: Node in main.find_children("Inspect_item_*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			await _frames(6)
			return
	_failures.append("no inspectable Pack item")


func _shot(shot_name: String) -> void:
	await _frames(4)
	var image := root.get_viewport().get_texture().get_image()
	var path := _out.path_join(shot_name + ".png")
	var error := image.save_png(path)
	if error != OK:
		_failures.append("save failed: " + shot_name)
		return
	_saved.append(shot_name)
