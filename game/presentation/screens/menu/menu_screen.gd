extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")

## Builds the original menu controls; the composition root owns navigation and inventory state.
static func build(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool, widgets: Widgets, actions: Dictionary) -> Button:
	var menu_panel := widgets._panel()
	menu_panel.custom_minimum_size.x = 360
	menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(menu_panel)
	menu_panel.add_child(widgets._label("CHOOSE YOUR VANGUARD", 16, Widgets._ACCENT))
	menu_panel.add_child(widgets._label("Select a class to continue your chronicle.", 13, Widgets._MUTED))
	Classes.add_choices(menu_panel, model, profile_ready, widgets, actions["select_character"])
	Areas.add_choices(menu_panel, model, profile_ready, widgets, actions["select_area"])
	var level_line := widgets._label("LEVEL %02d     EXP  %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 13, Widgets._INK)
	menu_panel.add_child(level_line)
	var start_button := widgets._button("CONTINUE  /  START", actions["start"])
	start_button.name = "StartRun"
	start_button.disabled = not profile_ready
	menu_panel.add_child(start_button)
	var menu_inventory_button := widgets._button("%s PACK  ·  %d / 24" % ["CLOSE" if inventory_open else "OPEN", model.get("inventory", []).size()], actions["toggle_menu_inventory"])
	menu_inventory_button.name = "MenuInventory"
	menu_inventory_button.disabled = not profile_ready
	menu_panel.add_child(menu_inventory_button)
	var help := widgets._panel()
	help.custom_minimum_size.x = 450
	content.add_child(help)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help.add_child(widgets._label("THE HOLLOW REACH", 18, Widgets._INK))
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 14)
	help.add_child(preview_row)
	var selected_class: String = String(model.get("class_id", "warrior"))
	var portrait := Classes.make_portrait(selected_class, 160.0)
	preview_row.add_child(portrait)
	var profile := VBoxContainer.new()
	profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.add_child(profile)
	profile.add_child(widgets._label("WARRIOR" if selected_class == "warrior" else "MAGE", 18, Widgets._ACCENT))
	profile.add_child(widgets._label("Close-range pursuit,\nstrong defense." if selected_class == "warrior" else "Long-range casting,\nsteadfast at center.", 14, Widgets._INK))
	help.add_child(widgets._label("Each run keeps earned levels, equipment and discoveries.", 13, Widgets._MUTED))
	return menu_inventory_button
