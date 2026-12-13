extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")

## Class controls with portraits rendered from the live rig's geometry.
static func add_choices(panel: VBoxContainer, model: Dictionary, profile_ready: bool, widgets: Widgets, select_character: Callable) -> void:
	for class_id: String in ["warrior", "mage"]:
		var row: HBoxContainer = HBoxContainer.new()
		panel.add_child(row)
		var item: Dictionary = _character_entry(model, class_id)
		var name := "WARRIOR" if class_id == "warrior" else "MAGE"
		var level: int = int(item.get("level", 1))
		row.add_theme_constant_override("separation", 12)
		row.add_child(make_portrait(class_id, 84.0))
		var chosen: bool = String(model.get("class_id", "")) == class_id
		var pick := widgets._button("%s   ·   LV %d%s" % [name, level, "  ✓" if chosen else ""], func(): select_character.call(StringName(class_id)))
		pick.name = "Select_%s" % class_id
		pick.disabled = not profile_ready
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if chosen:
			widgets.mark_selected(pick)
		row.add_child(pick)


static func _character_entry(model: Dictionary, class_id: String) -> Dictionary:
	for entry: Dictionary in model.get("available_characters", []):
		if String(entry.get("class_id", "")) == class_id: return entry
	return {}

static func make_portrait(class_id: String, extent: float = 68.0) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(extent, extent)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var character: String = "warrior" if class_id == "warrior" else "mage"
	var art_path := "res://assets/characters/rig/%s.png" % character
	portrait.texture = load(art_path) as Texture2D if ResourceLoader.exists(art_path) else null
	return portrait
