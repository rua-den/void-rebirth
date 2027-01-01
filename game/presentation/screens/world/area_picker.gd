extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const AreaArt = preload("res://game/presentation/screens/world/area_art.gd")
const AreaTheme = preload("res://game/presentation/environment/area_theme.gd")

const SIGN_BEFORE := "Bootprints turn back at the Warden’s arch."
const SIGN_AFTER := "One trail crosses the old prints and keeps going."
const FACTS_HEIGHT: float = 22.0
## Room under the caption for the facts line.
const FACTS_RESERVE: float = 34.0
const TIER_THREE_REQUIREMENT := "Rank I Lv.%d" % V101TierTwoEquipmentContent.LEVEL_THREE

const CARD_HEIGHT: float = 196.0
const ART_TOP: float = 10.0
const ART_BOTTOM: float = 122.0
## The selected area gets a larger art band; locked areas stay compact and quiet.
const FEATURE_CARD_HEIGHT: float = 270.0
const FEATURE_ART_BOTTOM: float = 190.0
const QUIET_CARD_HEIGHT: float = 148.0
const QUIET_ART_BOTTOM: float = 70.0
## With more cards than this, only the selected one is tall, so the column stays on screen.
const ROOMY_CARDS: int = 2

## World cards from the read model. Every flag (unlocked / selectable / playable) is read, never
## derived here; the card is a Button so mouse and keyboard share one path to `select_area`.
## Locked or coming-soon cards are disabled and never call the command.
static func add_choices(panel: VBoxContainer, model: Dictionary, profile_ready: bool, widgets: Widgets,
		select_area: Callable, challenge_boss: Callable = Callable()) -> void:
	widgets.section_header(panel, "WORLD")
	for area: Dictionary in model.get("areas", []):
		panel.add_child(build_card(area, model, profile_ready, widgets, select_area))
		# A single contextual action directly under the selected, cleared card.
		# This is a sibling (not a nested button) so it follows normal scroll/focus navigation.
		if (profile_ready and challenge_boss.is_valid() and model.has("loop")
				and card_state(area, model) == &"selected" and area.get("playable", false)
				and area.get("cleared", false)):
			var id := StringName(area["area_id"])
			var challenge := widgets._button("CHALLENGE BOSS", challenge_boss.bind(id))
			challenge.name = "ChallengeBoss"
			challenge.set_meta("area_id", id)
			challenge.tooltip_text = "Replay the final boss of %s. Normal boss loot; no repeat first-clear bonus." % area["display_name"]
			challenge.custom_minimum_size.y = 52.0
			Widgets.set_disabled(challenge, not bool(model.get("can_start", true)))
			panel.add_child(challenge)


static func card_state(area: Dictionary, model: Dictionary) -> StringName:
	var id: String = String(area.get("area_id", "area_01"))
	if not bool(area.get("selectable", false)):
		if not String(area.get("lock_reason", "")).is_empty():
			return &"locked"
		return &"unlocked_coming_soon" if bool(area.get("unlocked", false)) else &"locked_coming_soon"
	return &"selected" if String(model.get("area_id", "area_01")) == id else &"playable"


static func card_caption(state: StringName) -> String:
	match state:
		&"locked_coming_soon": return "LOCKED  ·  COMING SOON"
		&"unlocked_coming_soon": return "UNLOCKED  ·  COMING SOON"
		&"locked": return "LOCKED"
		&"selected": return "PLAYABLE  ·  SELECTED"
	return "PLAYABLE"


static func build_card(area: Dictionary, model: Dictionary, profile_ready: bool, widgets: Widgets, select_area: Callable) -> Button:
	var id: String = String(area.get("area_id", "area_01"))
	var state: StringName = card_state(area, model)
	var available: bool = state == &"selected" or state == &"playable"
	var caption: String = card_caption(state)
	if state == &"locked":
		caption = "%s  ·  %s" % [caption, String(area["lock_reason"]).to_upper()]
	var card := widgets._button(caption, func():
		if available: select_area.call(StringName(id))
	)
	card.name = "Area_%s" % id
	card.set_meta("area_id", StringName(id))
	card.set_meta("card_state", state)
	card.theme_type_variation = &"CardButton"
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var art_bottom: float = ART_BOTTOM
	var card_height: float = CARD_HEIGHT
	if state == &"selected":
		art_bottom = FEATURE_ART_BOTTOM
		card_height = FEATURE_CARD_HEIGHT
	elif not available or model.get("areas", []).size() > ROOMY_CARDS:
		art_bottom = QUIET_ART_BOTTOM
		card_height = QUIET_CARD_HEIGHT
	card.custom_minimum_size = Vector2(0.0, card_height)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Widgets.set_disabled(card, not available or not profile_ready)
	if state == &"selected":
		widgets.mark_selected(card)
	var frontier := id in ["area_07", "area_08"]
	# Area 08 follows the rank (V101-D100); the Tier III requirement no longer applies above III.
	var frontier_tier := V101W2EquipmentRewards.drop_tier(StringName(id), 3, StringName(model.get("rank_id", "")))
	var show_tier_requirement := (id == "area_06" or frontier) and state == &"selected" and frontier_tier == 3
	var facts_height := FACTS_HEIGHT * (2.0 if show_tier_requirement else 1.0)
	Widgets.card_margins(card, -1.0, art_bottom + 12.0, FACTS_RESERVE + facts_height - FACTS_HEIGHT)
	# State at a glance without reading: check (selected), play (playable), lock badge (closed).
	if available:
		card.icon = Widgets.icon("equip" if state == &"selected" else "play")
		card.add_theme_constant_override("icon_max_width", 18)
	if not available:
		if frontier:
			# These gates carry progression instructions the player needs to read.
			card.add_theme_color_override("font_disabled_color", Color("d9d0df"))
		else:
			card.modulate = Color(1.0, 1.0, 1.0, 0.72)

	var art := AreaArt.new()
	art.locked = not available
	art.area_id = StringName(id)
	art.use_hollow_reach = available and bool(area.get("playable", false)) and id == "area_01"
	var show_sign := profile_ready and model.has("loop") and area.has("cleared") and state == &"selected" and art.use_hollow_reach
	if show_sign:
		art.field_sign_phase = 2 if bool(area.get("cleared", false)) else 1
	art.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	art.offset_left = 10.0
	art.offset_right = -10.0
	art.offset_top = ART_TOP
	art.offset_bottom = art_bottom
	card.add_child(art)

	var title_text: String = String(area.get("display_name", id)).to_upper() if available or state == &"locked" else "NEXT AREA"
	# Areas with their own dressing are named even before they open.
	if AreaTheme.has_theme(StringName(id)):
		title_text = AreaTheme.display_name(StringName(id)).to_upper()
	var title := widgets.styled_label(title_text, &"HeadingLabel")
	title.name = "AreaTitle"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_left = 24.0
	title.offset_top = art_bottom - 40.0
	title.offset_bottom = art_bottom - 6.0
	card.add_child(title)
	if show_sign:
		var story := SIGN_AFTER if art.field_sign_phase == 2 else SIGN_BEFORE
		var sign := widgets.styled_label(story, &"MutedLabel")
		sign.name = "AreaFieldSign"
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
		sign.add_theme_color_override("font_color", Color("e7d6c3"))
		sign.add_theme_color_override("font_outline_color", Color("161719"))
		sign.add_theme_constant_override("outline_size", 4)
		sign.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		sign.offset_left = 24.0
		sign.offset_right = -24.0
		sign.offset_top = art_bottom - 76.0
		sign.offset_bottom = art_bottom - 46.0
		sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(sign)
		card.accessibility_description = (card.accessibility_description + " " + story).strip_edges()
		card.tooltip_text = (card.tooltip_text + " " + story).strip_edges()

	if available:
		# Each card states its own run length; a cleared area starts in Farm.
		var total: int = int(area.get("final_wave", model.get("wave_total", 0)))
		var mode: String = String(model.get("run_mode", "NONE"))
		var chip_text: String = "FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else ("CONQUEST  ·  %d WAVES" % total if total > 0 else "CONQUEST")
		if String(model.get("app_state", "")) == "MENU" and bool(area.get("cleared", false)):
			chip_text = "CLEARED  ·  FARM"
		var chip := widgets.chip(chip_text, &"ChipGold")
		if chip_text.begins_with("CLEARED"):
			(chip.get_child(0) as Label).add_theme_color_override("font_color", VoidTokens.HP_GOOD)
		# Grows leftwards from a fixed right edge, so long captions stay inside the card.
		chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		chip.offset_left = -18.0
		chip.offset_right = -18.0
		chip.offset_top = ART_TOP + 10.0
		card.add_child(chip)
	else:
		var lock := widgets.icon_rect("lock", 34.0, VoidTokens.INK_MUTED)
		lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		lock.offset_top = ART_TOP + 10.0
		lock.offset_right = -22.0
		lock.offset_left = lock.offset_right - 34.0
		lock.offset_bottom = lock.offset_top + 34.0
		card.add_child(lock)
	var family := StringName(model.get("weapon_family", &"sword"))
	var targets := favored_drop_names(StringName(id), family)
	if not targets.is_empty():
		var tier: String = "Tier %s" % ["III", "IV", "V"][frontier_tier - 3] if frontier else "Tier 2"
		card.tooltip_text = "%s · %s favored" % [tier, targets.replace(" / ", " and ")]
		if id == "area_06":
			card.tooltip_text = "Waves 1–9: %s. Wave 10 onward (including Farm): %s. Equip Tier III at %s." % [
				targets, favored_drop_names(StringName(id), family, 3), TIER_THREE_REQUIREMENT]
		if state == &"locked":
			card.tooltip_text = String(area["lock_reason"]) + "\n" + card.tooltip_text
		if state == &"selected":
			var tier_label := "T%d" % frontier_tier if frontier else "T2"
			var target := widgets.styled_label(tier_label + "  ·  " + targets, &"MutedLabel")
			if id == "area_06":
				target.text = "T2  ·  " + targets + "\nT3  ·  " + favored_drop_names(StringName(id),family,3) + "  (W10+)"
				target.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
			target.name = "TargetDrop"
			target.add_theme_color_override("font_color", Color("ffe8c6"))
			target.add_theme_color_override("font_outline_color", Color("201821"))
			target.add_theme_constant_override("outline_size", 3)
			target.mouse_filter = Control.MOUSE_FILTER_IGNORE
			target.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			target.offset_left = 24.0
			target.offset_top = art_bottom - (98 if id == "area_06" else 74)
			target.offset_bottom = art_bottom - 46
			target.clip_text = true
			card.add_child(target)
			if id == "area_06":
				# The bright machinery must not show through the two-line drop caption.
				# Child anchors follow the selected-card art expansion; no extra layout height.
				target.offset_right = -24.0
				var ink := ColorRect.new()
				ink.name = "TargetDropInk"
				ink.color = Color("13121aee")
				ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ink.show_behind_parent = true
				target.add_child(ink)
				ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				ink.offset_left = -6.0
				ink.offset_right = 6.0
				ink.offset_top = -2.0
				ink.offset_bottom = 2.0
	var facts := facts_text(area)
	if not facts.is_empty():
		if show_tier_requirement:
			facts += "\nEQUIP TIER III AT " + TIER_THREE_REQUIREMENT.to_upper()
		var line := widgets.styled_label(facts, &"MutedLabel")
		line.name = "AreaFacts"
		line.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.clip_text = true
		line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		line.offset_left = 24.0
		line.offset_right = -16.0
		line.offset_top = -facts_height - 8.0
		line.offset_bottom = -8.0
		card.add_child(line)
	return card


## Render the labels from the same favored slots that author the live loot weights.
static func favored_drop_names(id: StringName, family: StringName = &"sword", tier: int = 2) -> String:
	var labels := PackedStringArray()
	match id:
		&"area_07", &"area_08":
			var authored := AreaCatalog.shared().find(id)
			if authored != null and authored.populated:
				for slot in V101W2EquipmentRewards.frontier_favored_slots(id):
					var template := V101RustEquipmentContent.template_id(slot, true, 3)
					labels.append(V101RustEquipmentContent.display_name(template))
		&"area_04":
			for slot: StringName in V101CinderEquipmentContent.FAVORED_SLOTS:
				labels.append(V101CinderEquipmentContent.display_name(V101CinderEquipmentContent.template_id(slot, true)))
		&"area_05":
			for slot: StringName in V101AbbeyEquipmentContent.FAVORED_SLOTS:
				labels.append(V101AbbeyEquipmentContent.display_name(V101AbbeyEquipmentContent.template_id(slot, true)))
		&"area_06":
			if not V101ItemTemplate.supports_weapon_family(family):
				family = &"sword" # A unequipped/Base preview still shows one real example.
			labels.append(V101RustEquipmentContent.display_name(V101RustEquipmentContent.template_id(family,false,tier)))
			labels.append(V101RustEquipmentContent.display_name(V101RustEquipmentContent.template_id(&"ring",true,tier)))
	return " / ".join(labels)


## Level band and boss from the authored catalog, progress only from what the row carries.
static func facts_text(area: Dictionary) -> String:
	var authored: AreaDefinition = AreaCatalog.shared().find(StringName(area.get("area_id", "")))
	if authored == null or not authored.populated:
		return ""
	var parts: PackedStringArray = ["LV %d–%d" % [authored.level_min, authored.level_max],
		AreaCatalog.boss_display_name(authored.boss_id).to_upper()]
	if bool(area.get("cleared", false)):
		parts.append("BOSS CLEARS %d" % int(area["boss_clears"]) if area.has("boss_clears") else "CLEARED")
	elif bool(area.get("selectable", false)) and area.has("next_wave") and area.has("final_wave"):
		parts.append("NEXT WAVE %d / %d" % [int(area["next_wave"]), int(area["final_wave"])])
	return "  ·  ".join(parts)
