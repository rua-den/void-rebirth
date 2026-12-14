extends RefCounted
## Test-only fixtures: mockup read models and a themed 1080p host. No real profile is touched.

const THEME_PATH := "res://assets/ui/theme/void_theme.tres"


static func menu_model(overrides: Dictionary = {}) -> Dictionary:
	var model: Dictionary = {
		"app_state": "MENU", "selected_character_id": "player_warrior", "class_id": "warrior",
		"available_characters": [{"class_id": "warrior", "level": 3}, {"class_id": "mage", "level": 2}],
		"level": 3, "exp": 7, "exp_to_next": 24, "area_id": "area_01", "area_name": "The Hollow Reach",
		"area_status": "playable",
		"areas": [
			{"area_id": "area_01", "display_name": "The Hollow Reach", "unlocked": true, "selectable": true, "playable": true},
			{"area_id": "area_02", "display_name": "Coming soon", "unlocked": false, "selectable": false, "playable": false},
		],
		"run_mode": "NONE", "wave": 1, "wave_total": 30, "farm_cycle": 0, "run_phase": "", "time_scale": 1,
		"player": {}, "enemies": [], "inventory": [], "equipment": {}, "stats": {},
		"boss": {"present": false}, "save_notice": "", "last_message": "",
	}
	model.merge(overrides, true)
	return model


static func combat_model(overrides: Dictionary = {}) -> Dictionary:
	var model: Dictionary = menu_model({
		"app_state": "RUNNING", "run_mode": "CONQUEST", "wave": 12, "wave_total": 30, "farm_cycle": 0,
		"run_phase": "WAVE", "player": {"hp": 150, "max_hp": 200}, "enemies": [{}, {}, {}],
		"inventory": [{"template_id": "bone_charm", "item_instance_id": "player_warrior#1"}],
		"boss": {"present": false, "hp": 0, "max_hp": 0, "enraged": false},
		"presentation_paused": false, "paused": false,
	})
	model.merge(overrides, true)
	return model


static func commands(log: Array[String]) -> Dictionary:
	return {
		"select_character": func(id: StringName): log.append("class:" + String(id)),
		"select_area": func(id: StringName): log.append("area:" + String(id)),
		"start": func(): log.append("start"),
		"toggle_menu_inventory": func(): log.append("pack"),
		"pause": func(paused: bool): log.append("pause:%s" % paused),
		"speed": func(scale: int): log.append("speed:%d" % scale),
		"retry": func(): log.append("retry"),
		"leave": func(): log.append("leave"),
		"stop": func(): log.append("stop"),
	}


## A themed host with the same margins as the shell, sized like the design viewport.
static func host(size: Vector2 = Vector2(1920, 1080)) -> Control:
	var root := Control.new()
	root.theme = load(THEME_PATH) as Theme
	root.size = size
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "Column"
	margin.add_child(column)
	return root


static func all_controls(node: Node, into: Array[Control] = []) -> Array[Control]:
	for child: Node in node.get_children():
		if child is Control:
			into.append(child)
		all_controls(child, into)
	return into
