extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const AreaArt = preload("res://game/presentation/screens/world/area_art.gd")

const CARD_HEIGHT: float = 196.0
const ART_TOP: float = 10.0
const ART_BOTTOM: float = 122.0

## World cards from the read model. Every flag (unlocked / selectable / playable) is read, never
## derived here; the card is a Button so mouse and keyboard share one path to `select_area`.
## Locked or coming-soon cards are disabled and never call the command.
static func add_choices(panel: VBoxContainer, model: Dictionary, profile_ready: bool, widgets: Widgets, select_area: Callable) -> void:
	panel.add_child(widgets.styled_label("WORLD", &"EyebrowLabel"))
	for area: Dictionary in model.get("areas", []):
		panel.add_child(build_card(area, model, profile_ready, widgets, select_area))


static func card_state(area: Dictionary, model: Dictionary) -> StringName:
	var id: String = String(area.get("area_id", "area_01"))
	if not bool(area.get("selectable", false)):
		return &"unlocked_coming_soon" if bool(area.get("unlocked", false)) else &"locked_coming_soon"
	return &"selected" if String(model.get("area_id", "area_01")) == id else &"playable"


static func card_caption(state: StringName) -> String:
	match state:
		&"locked_coming_soon": return "LOCKED  ·  COMING SOON"
		&"unlocked_coming_soon": return "UNLOCKED  ·  COMING SOON"
		&"selected": return "PLAYABLE  ·  SELECTED  ✓"
	return "PLAYABLE"


static func build_card(area: Dictionary, model: Dictionary, profile_ready: bool, widgets: Widgets, select_area: Callable) -> Button:
	var id: String = String(area.get("area_id", "area_01"))
	var state: StringName = card_state(area, model)
	var available: bool = state == &"selected" or state == &"playable"
	var card := widgets._button(card_caption(state), func():
		if available: select_area.call(StringName(id))
	)
	card.name = "Area_%s" % id
	card.set_meta("area_id", StringName(id))
	card.set_meta("card_state", state)
	card.theme_type_variation = &"CardButton"
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Widgets.set_disabled(card, not available or not profile_ready)
	if state == &"selected":
		widgets.mark_selected(card)

	var art := AreaArt.new()
	art.locked = not available
	art.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	art.offset_left = 10.0
	art.offset_right = -10.0
	art.offset_top = ART_TOP
	art.offset_bottom = ART_BOTTOM
	card.add_child(art)

	var title_text: String = String(area.get("display_name", id)).to_upper() if available else "NEXT AREA"
	var title := widgets.styled_label(title_text, &"HeadingLabel")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_left = 24.0
	title.offset_top = ART_BOTTOM - 40.0
	title.offset_bottom = ART_BOTTOM - 6.0
	card.add_child(title)

	if available:
		var total: int = int(model.get("wave_total", 0))
		var mode: String = String(model.get("run_mode", "NONE"))
		var chip_text: String = "FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else ("CONQUEST  ·  %d WAVES" % total if total > 0 else "CONQUEST")
		var chip := widgets.chip(chip_text, &"ChipGold")
		chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		chip.offset_top = ART_TOP + 10.0
		chip.offset_right = -30.0
		card.add_child(chip)
	else:
		var lock := widgets.icon_rect("lock", 34.0, VoidTokens.INK_MUTED)
		lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		lock.offset_top = ART_TOP + 10.0
		lock.offset_right = -22.0
		lock.offset_left = lock.offset_right - 34.0
		lock.offset_bottom = lock.offset_top + 34.0
		card.add_child(lock)
	return card
