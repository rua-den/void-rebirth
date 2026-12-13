extends SceneTree
## Visual board: the real menu composition with live previews, saved as PNGs.
##   godot --path . --resolution 1920x1080 --script tests/scenarios/V07/preview_board.gd -- class=mage out=artifacts/V07/x.png [hover=1]

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const MenuBackdrop = preload("res://game/presentation/screens/menu/menu_backdrop.gd")


func _initialize() -> void:
	call_deferred("_run")


func _arg(key: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(key + "="):
			return arg.substr(key.length() + 1)
	return fallback


func _run() -> void:
	var class_id: String = _arg("class", "warrior")
	var model: Dictionary = Fx.menu_model({"class_id": class_id, "equipment": {"weapon": {"item_instance_id": "i_1", "template_id": "iron_falchion"}, "armor": {"item_instance_id": "i_2", "template_id": "ironbound_mail"}, "trinket": {"item_instance_id": "i_3", "template_id": "ember_sigil"}}})
	var root: Control = Fx.host(Vector2(1920, 1080))
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := MenuBackdrop.new()
	get_root().add_child(backdrop)
	get_root().add_child(root)
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.get_node("Margin/Column").add_child(content)
	MenuScreen.build(content, model, true, false, Widgets.new(), Fx.commands([]))
	await create_timer(0.3).timeout
	var seconds: float = float(_arg("wait", "1.2"))
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	var path: String = _arg("out", "artifacts/V07/board.png")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_root().get_texture().get_image().save_png(path)
	quit(0)
