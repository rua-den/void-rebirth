extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

## Area controls, using only supplied selection flags and command port.
static func add_choices(panel: VBoxContainer, model: Dictionary, profile_ready: bool, widgets: Widgets, select_area: Callable) -> void:
	panel.add_child(widgets._label("AREA", 13, Widgets._ACCENT))
	for area: Dictionary in model.get("areas", []):
		var id: String = String(area.get("area_id", "area_01"))
		var available: bool = bool(area.get("selectable", false))
		var selected: bool = String(model.get("area_id", "area_01")) == id
		var area_title: String = String(area.get("display_name", id)).to_upper()
		if not available:
			var unlock_state: String = "UNLOCKED" if bool(area.get("unlocked", false)) else "LOCKED"
			area_title = "NEXT AREA  ·  " + unlock_state + "  ·  COMING SOON"
		var area_caption: String = area_title + ("  ✓" if selected else "")
		if available: area_caption += "  ·  PLAYABLE"
		var area_button := widgets._button(area_caption, func():
			if available: select_area.call(StringName(id))
		)
		area_button.name = "Area_%s" % id
		area_button.set_meta("area_id", StringName(id))
		area_button.disabled = not available or not profile_ready
		if selected and available:
			widgets.mark_selected(area_button)
		panel.add_child(area_button)
