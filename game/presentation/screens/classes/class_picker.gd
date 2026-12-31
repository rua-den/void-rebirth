extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Preview = preload("res://game/presentation/screens/preview/class_preview.gd")

const _ROLE_TEXT: Dictionary = {
	"base": "Your equipped weapon defines your combat style.",
	"warrior": "Close-range pursuit, strong defense.",
	"mage": "Long-range casting, steadfast at center.",
}

## Class controls with portraits rendered from the live rig's geometry. Each class is one card
## button (`Select_<class>`); portrait and level chip are decorative children of that button.
## A roster model also offers each unused slot (`CreateSlot_<n>`); only a press creates.
static func add_choices(panel: VBoxContainer, model: Dictionary, profile_ready: bool, widgets: Widgets,
		select_character: Callable, create_character: Callable = Callable()) -> void:
	var typed: bool = bool(model.get("v101", false))
	var entries: Array = model.get("available_characters", []) if typed else [
		_character_entry(model, "warrior").merged({"class_id": "warrior"}),
		_character_entry(model, "mage").merged({"class_id": "mage"})]
	# Only the earned Rank I trial can show unavailable specialized rows
	# alongside Base. Don't advertise one as a playable class button.
	if typed and model.get("w2_reward_mode") == "approved_trial" and model.has("w2_rank1_read_only"):
		entries = ready_base_entries(model)
	var empty_from := int(model.get("roster_used", 0)) + 1
	var empty_to := int(model.get("roster_slot_limit", 0)) if typed and create_character.is_valid() else 0
	# Two or more characters, or a row of empty slots, use compact cards so the roster plus
	# loadout and attributes fit.
	var compact := entries.size() > 1 or empty_from <= empty_to
	var card_height := 78.0 if compact else 140.0
	var portrait_size := 64.0 if compact else 124.0
	for item: Dictionary in entries:
		var class_id := String(item.get("class_id", "base"))
		var choice := StringName(item.get("character_id", "")) if typed else StringName(class_id)
		var level: int = int(item.get("level", 1))
		var chosen: bool = bool(item.get("selected", false)) if typed else String(model.get("class_id", "")) == class_id
		var rank_id := String(item.get("rank_id", ""))
		var caption := label_of(class_id, rank_id, String(item.get("profession", "")))
		if typed and entries.size() > 1:
			# A Rank I label takes its own line: both parts do not fit beside the level chip.
			caption += ("\n" if RankRules.order(StringName(rank_id)) >= 1 else "  ") \
					+ "Character %s" % String(choice).trim_prefix("char_")
		var pick := widgets._button(caption, func(): select_character.call(choice))
		pick.name = "Select_%s" % choice
		pick.theme_type_variation = &"ClassCardButton"
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.add_theme_font_size_override("font_size", VoidTokens.FONT_HEADING)
		pick.custom_minimum_size = Vector2(0.0, card_height)
		Widgets.set_disabled(pick, not profile_ready)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if chosen:
			widgets.mark_selected(pick)
			# A drawn check, not a text glyph: the Web font has no check mark.
			pick.icon = Widgets.icon("equip")
			pick.add_theme_constant_override("icon_max_width", 24)
		var portrait: Control = make_preview(class_id, model, portrait_size, chosen)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		portrait.offset_left = 14.0
		portrait.offset_right = 14.0 + portrait_size
		portrait.offset_top = 6.0
		portrait.offset_bottom = -6.0
		pick.add_child(portrait)
		Widgets.card_margins(pick, 28.0 + portrait_size)
		if portrait is ClassPreview:
			var live_preview := portrait as ClassPreview
			pick.mouse_entered.connect(live_preview.play_action)
			pick.focus_entered.connect(live_preview.play_action)
		var chip := widgets.chip("LV %02d" % level, &"ChipGold" if chosen else &"Chip")
		chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
		chip.offset_right = -16.0
		chip.offset_left = chip.offset_right - 64.0
		pick.add_child(chip)
		panel.add_child(pick)
	if empty_from <= empty_to:
		var row := HBoxContainer.new()
		for slot: int in range(empty_from, empty_to + 1):
			var empty := widgets._button("+ Slot %d" % slot, create_character)
			empty.name = "CreateSlot_%d" % slot
			empty.tooltip_text = "Create a new Base character in this empty slot."
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			Widgets.set_disabled(empty, not profile_ready)
			row.add_child(empty)
		panel.add_child(row)


## A detached display filter for the existing roster; selection and save
## authority stay in the usual facade command.
static func ready_base_entries(model: Dictionary, exclude_selected: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var selected := String(model.get("selected_character_id", ""))
	for entry: Dictionary in model.get("available_characters", []):
		var id := String(entry.get("character_id", ""))
		if (entry.get("class_id") == "base" and entry.get("ready") == true
				and V101ItemTemplate.valid_id(StringName(id)) and (not exclude_selected or id != selected)):
			out.append(entry)
	return out


static func class_name_of(class_id: String) -> String:
	if class_id == "base":
		return "BASE"
	return "WARRIOR" if class_id == "warrior" else "MAGE"


## Shown class name (V101-D57). A ranked character keeps class_id "base" for body and motion, so
## its label comes from the profession.
static func label_of(class_id: String, rank_id: String, profession: String) -> String:
	if RankRules.order(StringName(rank_id)) < 1:
		return class_name_of(class_id)
	return "%s · %s" % [V101RankProgressionMenu.profession_label(StringName(profession)).to_upper(),
		V101RankProgressionMenu.rank_label(StringName(rank_id)).to_upper()]


## Player heading only; class cards, actor identity and save ownership are unchanged.
static func player_display_name(model: Dictionary) -> String:
	var class_id := String(model.get("class_id", "warrior"))
	var fallback := label_of(class_id, String(model.get("rank_id", "")), String(model.get("profession", "")))
	if not bool(model.get("v101", false)) or class_id != "base":
		return fallback
	# The facade's class_id can still say Base when an incompatible Rank I is
	# selected. The ready, selected roster row proves it is an actual Base.
	var selected := String(model.get("selected_character_id", ""))
	for entry: Dictionary in model.get("available_characters", []):
		if (String(entry.get("character_id", "")) == selected
				and String(entry.get("class_id", "")) == "base"
				and bool(entry.get("selected", false)) and bool(entry.get("ready", false))):
			var supplied: Variant = model.get("player_display_name")
			if supplied is String and not supplied.strip_edges().is_empty():
				return supplied
			return "Kane" if selected == "char_1" else fallback
	return fallback


static func role_text(class_id: String) -> String:
	return String(_ROLE_TEXT.get(class_id, _ROLE_TEXT["warrior"]))


static func accent(class_id: String) -> Color:
	return VoidTokens.MAGE_ACCENT if class_id == "mage" else VoidTokens.WARRIOR_ACCENT


static func _character_entry(model: Dictionary, class_id: String) -> Dictionary:
	for entry: Dictionary in model.get("available_characters", []):
		if String(entry.get("class_id", "")) == class_id: return entry
	return {}

## Live rig preview (static portrait where nothing can render). Gear only applies to the chosen
## class: the read model carries the equipment of the selected profile alone.
static func make_preview(class_id: String, model: Dictionary, extent: float, chosen: bool, loop_actions: bool = false, still: bool = false) -> Control:
	var equipment: Dictionary = model.get("equipment", {}) if chosen else {}
	var art_class := StringName(class_id)
	if class_id == "base":
		var family := StringName(model.get("weapon_family", ""))
		art_class = &"mage" if chosen and family == &"wand" else &"warrior"
		if chosen and (family in [&"dagger", &"crossbow", &"bow"] or family in V101W2WeaponVisuals.PAIRED_FAMILIES):
			var equipped: GearDisplay.Entry = GearDisplay.from_equipment(equipment)[GearDisplay.SLOT_WEAPON]
			var look := V101W2WeaponVisuals.find_trial_look(equipped.template_id, equipped.weapon_family, equipped.slot)
			if (equipped.weapon_family == family and (not V101W2WeaponVisuals.registered_dagger(look).is_empty()
					or not V101W2WeaponVisuals.registered_trial(look).is_empty())):
				art_class = &"base"
	var preview := Preview.create(art_class, equipment, extent, loop_actions, still)
	if class_id == "base" and chosen and String(model.get("weapon_family", "")).is_empty() and not equipment.has("weapon"):
		_show_empty_hands(preview)
	return preview


## The shared rig draws a plain default blade when the weapon slot is empty. An unarmed Base must not
## look armed, so this preview alone makes its held prop transparent and plays no attack loop.
static func _show_empty_hands(preview: ClassPreview) -> void:
	preview.loop_actions = false
	if preview.live:
		# The rig builds its body on tree entry; children are ready before the preview is.
		preview.ready.connect(func() -> void:
			(preview.rig as Preview.LiveRig).body_renderer().weapon_node().modulate = Color.TRANSPARENT,
			CONNECT_ONE_SHOT)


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
