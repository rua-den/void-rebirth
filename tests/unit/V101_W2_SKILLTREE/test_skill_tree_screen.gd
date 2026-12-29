extends GutTest
## The preview overlay opens from the menu button, closes on Escape and issues no command.

const Menu = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Screen = preload("res://game/presentation/screens/skill_tree/skill_tree_screen.gd")
const GAME_THEME = preload("res://assets/ui/theme/void_theme.tres")

var _view: SubViewport
var _content: HBoxContainer


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null


func _mount(size: Vector2i) -> void:
	_view = SubViewport.new()
	_view.size = size
	_view.disable_3d = true
	add_child(_view)
	var root := Control.new()
	root.theme = GAME_THEME
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(root)
	_content = HBoxContainer.new()
	root.add_child(_content)


func _model() -> Dictionary:
	return {"v101": true, "class_id": "base", "level": 12, "exp": 3, "exp_to_next": 24, "weapon_family": "dagger",
		"inventory": [], "equipment": {}, "available_characters": [], "areas": [], "area_id": "area_01"}


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func test_menu_button_opens_and_escape_closes() -> void:
	_mount(Vector2i(1280, 720))
	var widgets := Widgets.new()
	var actions := {"select_character": func(_id): pass, "select_area": func(_id): pass,
		"start": func(): pass, "toggle_menu_inventory": func(): pass}
	var model := _model()
	var before := model.duplicate(true)
	Menu.build(_content, model, true, false, widgets, actions)
	var open_button := _content.find_child("OpenSkillTree", true, false) as Button
	assert_eq(open_button.text, "SKILL TREE PREVIEW")
	open_button.grab_focus()
	open_button.pressed.emit()
	await wait_frames(2)
	var layer := _view.get_node_or_null(Screen.LAYER_NAME)
	assert_not_null(layer, "overlay opened")
	var screen := layer.get_node("SkillTreeScreen")
	assert_eq(screen.selected_profession(), &"assassin", "equipped dagger family is highlighted")
	assert_not_null(layer.find_child("Node_active_0", true, false))
	open_button.pressed.emit()
	assert_eq(_view.get_children().filter(func(n): return n.name == Screen.LAYER_NAME).size(), 1, "no duplicate overlay")
	_view.push_input(_key(KEY_ESCAPE))
	await wait_frames(3)
	assert_null(_view.get_node_or_null(Screen.LAYER_NAME), "Escape closed the overlay")
	assert_eq(model, before, "opening is read-only")


func test_tabs_switch_profession_and_nodes_stay_inside_canvas_at_both_sizes() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_mount(size)
		var button := Button.new()
		_content.add_child(button)
		var layer := Screen.open(button, _model(), Widgets.new())
		await wait_frames(3)
		var screen := layer.get_node("SkillTreeScreen")
		var tab := layer.find_child("Tab_wizard", true, false) as Button
		tab.pressed.emit()
		assert_eq(screen.selected_profession(), &"wizard")
		await wait_frames(2)
		var canvas := layer.find_child("TreeCanvas", true, false) as Control
		var bounds := Rect2(Vector2.ZERO, canvas.size)
		for node_name: String in ["Node_root", "Node_active_1", "Node_passive_1", "Node_mastery_splash"]:
			var node := layer.find_child(node_name, true, false) as Control
			assert_not_null(node, node_name)
			assert_true(bounds.encloses(Rect2(node.position, node.size)), "%s inside canvas at %s" % [node_name, size])
		_view.free()
		_view = null


func _gate_texts(extra: Dictionary) -> Array[String]:
	_mount(Vector2i(1280, 720))
	var button := Button.new()
	_content.add_child(button)
	var model := _model()
	model["level"] = 30
	model.merge(extra, true)
	var layer := Screen.open(button, model, Widgets.new())
	await wait_frames(3)
	var chip := layer.find_child("GateChip", true, false)
	var caption := ""
	for label: Node in chip.find_children("*", "Label", true, false):
		caption += (label as Label).text
	var text := (layer.find_child("GateText", true, false) as Label).text
	return [caption, text]


func test_gate_chip_and_text_for_not_cleared_pending_and_unknown() -> void:
	var states := {"not_cleared": "Boss not cleared", "pending_save": "Boss cleared · saving"}
	for state: String in states:
		var texts := await _gate_texts({"foundation_state": state, "rank1_gate_met": false})
		assert_true(texts[0].contains(states[state]), "%s chip: %s" % [state, texts[0]])
		assert_true(texts[1].contains("Level 30 + Foundation Boss clear"))
		_view.free()
		_view = null
	var unknown := await _gate_texts({})
	assert_eq(unknown[0], "Lv 30 / 30", "unknown state claims no boss status")
	assert_true(unknown[1].contains("Foundation Boss clear"))


func test_preview_path_and_illustration_follow_selection_without_touching_hero() -> void:
	_mount(Vector2i(1280, 720))
	var button := Button.new()
	_content.add_child(button)
	var model := _model()
	var before := model.duplicate(true)
	var layer := Screen.open(button, model, Widgets.new())
	await wait_process_frames(3)
	var canvas := layer.find_child("TreeCanvas", true, false) as Screen.TreeCanvas
	var node := layer.find_child("Node_active_1", true, false) as Button
	node.grab_focus()
	await wait_process_frames(3)
	assert_eq(canvas.selected, &"active_1")
	var diagram := layer.find_child("SkillDiagram", true, false) as Screen.Diagram
	assert_same(diagram._icon, node.icon)
	diagram.replay()
	assert_eq(model, before)
	assert_false(canvas.lit[&"active_1"])
