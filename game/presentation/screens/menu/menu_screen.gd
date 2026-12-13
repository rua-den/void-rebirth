extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")

const _CHOICE_WIDTH: float = 500.0
const _PREVIEW_WIDTH: float = 520.0

## Builds the original menu controls; the composition root owns navigation and inventory state.
static func build(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool, widgets: Widgets, actions: Dictionary) -> Button:
	var menu_panel := widgets._panel()
	menu_panel.custom_minimum_size.x = _CHOICE_WIDTH
	menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(menu_panel)
	menu_panel.add_child(widgets._label("CHOOSE YOUR VANGUARD", 17, Widgets._ACCENT))
	menu_panel.add_child(widgets._label("Select a class to continue your chronicle.", 13, Widgets._MUTED))
	Classes.add_choices(menu_panel, model, profile_ready, widgets, actions["select_character"])
	menu_panel.add_child(widgets._divider())
	Areas.add_choices(menu_panel, model, profile_ready, widgets, actions["select_area"])
	menu_panel.add_child(widgets._divider())
	menu_panel.add_child(widgets._label("LEVEL %02d     EXP  %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 14, Widgets._INK))
	menu_panel.add_child(widgets._bar(float(int(model.get("exp", 0))) / maxf(1.0, float(int(model.get("exp_to_next", 24)))), Color("6a9ad8"), 10.0))
	var start_button := widgets._button("CONTINUE  /  START", actions["start"], true)
	start_button.name = "StartRun"
	start_button.disabled = not profile_ready
	menu_panel.add_child(start_button)
	var menu_inventory_button := widgets._button("%s PACK  ·  %d / 24" % ["CLOSE" if inventory_open else "OPEN", model.get("inventory", []).size()], actions["toggle_menu_inventory"])
	menu_inventory_button.name = "MenuInventory"
	menu_inventory_button.disabled = not profile_ready
	menu_panel.add_child(menu_inventory_button)

	var help := widgets._panel()
	help.custom_minimum_size.x = _PREVIEW_WIDTH
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(help)
	help.add_child(widgets._label(String(model.get("area_name", "THE HOLLOW REACH")).to_upper(), 17, Widgets._INK))
	var selected_class: String = String(model.get("class_id", "warrior"))
	var portrait := Classes.make_portrait(selected_class, 260.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	help.add_child(portrait)
	var identity := widgets._label("WARRIOR" if selected_class == "warrior" else "MAGE", 22, Widgets._ACCENT)
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_child(identity)
	var role := widgets._wrapped_label("Close-range pursuit, strong defense." if selected_class == "warrior" else "Long-range casting, steadfast at center.", 15, Widgets._INK, _PREVIEW_WIDTH)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_child(role)
	help.add_child(widgets._divider())
	var promise := widgets._wrapped_label("Each run keeps earned levels, equipment and discoveries.", 13, Widgets._MUTED, _PREVIEW_WIDTH)
	promise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_child(promise)
	return menu_inventory_button
