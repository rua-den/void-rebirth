extends RefCounted
const AwaySummary = preload("res://game/presentation/screens/menu/away_summary.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Glow = preload("res://game/presentation/ui/shared/ui_glow.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")
const SkillTile = preload("res://game/presentation/hud/skill_tile.gd")
const SkillTreeScreen = preload("res://game/presentation/screens/skill_tree/skill_tree_screen.gd")
const SkillTreeModel = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const AreaArt = preload("res://game/presentation/screens/world/area_art.gd")
const RiftPanel = preload("res://game/presentation/screens/world/rift_panel.gd")
const BountyScreen = preload("res://game/presentation/screens/bounty/bounty_screen.gd")
const TacticsScreen = preload("res://game/presentation/screens/tactics/tactics_screen.gd")

const SKILL_BUILD_LABEL := "SKILL BUILD"
const COLUMN_GAP: int = 64
const CLASS_WIDTH: float = 500.0
const WORLD_WIDTH: float = 500.0
const HERO_WIDTH: float = 560.0
## The selected area card grows downward into the free height of the world column.
const AREA_FEATURE_HEIGHT: float = 540.0
## The selected card when more area cards share the column than it has room to feature.
const COMPACT_AREA_FEATURE_HEIGHT: float = 380.0
## Region of the same Hollow Reach master with the taller card's proportions; the picker's wide
## strip would otherwise be cover-cropped down to the dim archway, losing the lantern and crystals.
const AREA_ART_REGION := Rect2(560, 180, 960, 900)
const GEAR_ICON_EXTENT: float = 68.0
const GEAR_TILE_HEIGHT: float = 96.0
const HERO_STAGE_MIN_HEIGHT: float = 150.0
const HERO_PREVIEW_EXTENT: float = 320.0
## Puts the preview's feet on the stage's floor disc (disc centre / ClassPreview.FEET_LINE).
const HERO_PREVIEW_BOTTOM: float = 0.86 / ClassPreview.FEET_LINE
const TITLE_SIZE: int = 84
const ATTRIBUTE_NAMES: Dictionary = {&"str": "Strength", &"agi": "Agility", &"vit": "Vitality", &"int": "Intellect"}


class Ornament extends Control:
	## Gold rule with a centre diamond under the title.
	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 22.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var middle: Vector2 = Vector2(size.x * 0.5, size.y * 0.5)
		# Soft lantern light behind the wordmark; the texture is cached and shared.
		draw_texture_rect(Glow.radial(UiStyle.TITLE_GLOW, 256, 0.0), Rect2(middle + Vector2(-420.0, -190.0), Vector2(840.0, 240.0)), false)
		var half: float = minf(size.x * 0.5, 300.0)
		var gap: float = 20.0
		var line: Color = VoidTokens.GOLD_DEEP
		draw_line(middle - Vector2(half, 0.0), middle - Vector2(gap, 0.0), line, 2.0)
		draw_line(middle + Vector2(gap, 0.0), middle + Vector2(half, 0.0), line, 2.0)
		draw_colored_polygon(PackedVector2Array([middle + Vector2(0.0, -8.0), middle + Vector2(8.0, 0.0), middle + Vector2(0.0, 8.0), middle + Vector2(-8.0, 0.0)]), VoidTokens.GOLD)


class HeroStage extends Control:
	## Class portrait on a lit floor disc. Decorative; the live rig preview (V07) stands on it.
	var accent: Color = VoidTokens.WARRIOR_ACCENT
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var base: Vector2 = Vector2(size.x * 0.5, size.y * 0.86)
		var glow_radius: float = minf(size.x, size.y) * 0.62
		draw_texture_rect(Glow.radial(Color(accent.r, accent.g, accent.b, 0.30), 256, 0.0), Rect2(base - Vector2(glow_radius, glow_radius * 1.25), Vector2(glow_radius, glow_radius) * 2.0), false)
		var points := PackedVector2Array()
		for step: int in range(49):
			var angle: float = TAU * float(step) / 48.0
			points.append(base + Vector2(cos(angle) * size.x * 0.34, sin(angle) * size.y * 0.075))
		draw_colored_polygon(points, Color(0.0, 0.0, 0.0, 0.35))
		draw_polyline(points, Color(accent.r, accent.g, accent.b, 0.55), 2.0, true)


## Builds the title composition into `content` (an HBoxContainer the shell keeps centred). The
## composition owns no navigation state: every command arrives through `actions`.
static func build(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool,
		widgets: Widgets, actions: Dictionary, pack_panel: Control = null,
		rank_panel: V101RankProgressionMenu = null) -> Button:
	var rank_read_only: bool = rank_panel != null and rank_panel.is_read_only()
	var show_picker: bool = rank_panel != null and not inventory_open and pack_panel == null
	var scroll_pack: bool = not rank_read_only and pack_panel != null and model.get("w2_reward_mode") == "approved_trial"
	var composition := VBoxContainer.new()
	composition.name = "MenuComposition"
	composition.size_flags_vertical = Control.SIZE_EXPAND_FILL
	composition.add_theme_constant_override("separation", 30)
	content.add_child(composition)
	composition.add_child(_title_block(widgets))

	var columns := HBoxContainer.new()
	columns.name = "MenuColumns"
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	# The columns take exactly the height the shell leaves for the menu. Only the character column
	# scrolls (below), so the footer and the hero action column are never pushed off screen.
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	composition.add_child(columns)
	if rank_read_only:
		_build_read_only_rank(columns, widgets, rank_panel, model,
			actions.get("select_ready_base_from_rank", Callable()) if profile_ready else Callable())
		# No combat or Pack commands while the Rank character is selected.
		return null

	var selected_class: String = String(model.get("class_id", "warrior"))
	# Tree order is the keyboard order: class, world, then the launch controls.
	var class_panel := _column(widgets, CLASS_WIDTH)
	columns.add_child(class_panel)
	widgets.section_header(class_panel, "CHOOSE PROFESSION" if show_picker else "CHARACTER")
	var char_body := _scrolling_body(class_panel)
	var has_tactics := actions.has("open_tactics") and model.has("tactics")
	if profile_ready and not inventory_open and (has_tactics or actions.has("open_codex")):
		var tools := HBoxContainer.new()
		char_body.add_child(tools)
		if has_tactics:
			var tactics := widgets._button("TACTICS", actions.open_tactics)
			tactics.name = "OpenTactics"
			tactics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tools.add_child(tactics)
		if actions.has("open_codex"):
			var codex := widgets._button("CODEX", actions.open_codex)
			codex.name = "OpenCodex"
			codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tools.add_child(codex)
	if show_picker:
		char_body.add_child(rank_panel)
	else:
		Classes.add_choices(char_body, model, profile_ready, widgets, actions["select_character"],
			actions.get("create_character", Callable()))
		if bool(model.get("v101", false)):
			_add_loadout(char_body, model, widgets)
		else:
			# Without a loadout nothing else can take the free height.
			char_body.add_child(_spacer())
		var progress_row := HBoxContainer.new()
		progress_row.add_theme_constant_override("separation", 8)
		char_body.add_child(progress_row)
		var level_label := widgets.styled_label("LV %02d" % int(model.get("level", 1)), &"HeadingLabel")
		level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress_row.add_child(level_label)
		progress_row.add_child(widgets.icon_rect("exp", 20.0))
		var exp_value := widgets.styled_label(Widgets.progression_fraction_text(model), &"MutedLabel")
		exp_value.tooltip_text = "Experience"
		progress_row.add_child(exp_value)
		var exp_bar := widgets._bar(float(int(model.get("exp", 0))) / maxf(1.0, float(int(model.get("exp_to_next", 24)))), VoidTokens.EXP_BLUE, 12.0)
		exp_bar.name = "MenuExpBar"
		char_body.add_child(exp_bar)
		_add_mastery(char_body, model, widgets)
		if not inventory_open and actions.has("allocate_attribute"):
			_add_base_attributes(char_body, model, widgets, actions)
		if bool(model.get("v101", false)):
			# Shares any spare height with the gear tiles, so they never turn into tall slabs.
			char_body.add_child(_spacer())

	if pack_panel != null:
		# Escape or the Pack button closes the middle column. In the W2 reward trial,
		# Compare and the full notices can make this content taller than the menu.
		# Bound the whole column by the shell instead of growing the menu
		# until the Stash actions leave the canvas.
		pack_panel.custom_minimum_size.x = WORLD_WIDTH
		pack_panel.size_flags_vertical = Control.SIZE_FILL
		if scroll_pack:
			columns.add_child(_scroll_pack_column(pack_panel))
		else:
			columns.add_child(pack_panel)
	else:
		var world_panel := _column(widgets, WORLD_WIDTH)
		columns.add_child(world_panel)
		if model.has("farm_progress"):
			var progress := widgets.styled_label(AwaySummary.progress(model.farm_progress), &"MutedLabel")
			progress.name = "FarmSampleProgress"
			world_panel.add_child(progress)
		var choices := world_panel
		if model.get("areas", []).size() >= 4:
			choices = _scrolling_body(world_panel, "WorldScroll")
		var challenge: Callable = actions.get("challenge_boss", Callable()) if not show_picker and not inventory_open else Callable()
		if profile_ready and challenge.is_valid() and actions.has("start_rift") and model.get("rift", {}).get("unlocked", false):
			var rift := RiftPanel.new()
			choices.add_child(rift)
			rift.setup(model, widgets, actions)
		Areas.add_choices(choices, model, profile_ready, widgets, actions["select_area"], challenge)
		_feature_selected_area(choices)
		choices.add_child(_spacer())

	var hero_panel := _column(widgets, HERO_WIDTH)
	columns.add_child(hero_panel)
	hero_panel.add_child(_slot("NextGoalSlot"))
	var stage := HeroStage.new()
	stage.name = "HeroStage"
	stage.accent = Classes.accent(selected_class)
	# The stage takes whatever height the identity and command rows leave.
	stage.custom_minimum_size = Vector2(0.0, HERO_STAGE_MIN_HEIGHT)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_panel.add_child(stage)
	var portrait: Control = Classes.make_preview(selected_class, model, HERO_PREVIEW_EXTENT, true, true)
	portrait.name = "HeroPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.anchor_bottom = HERO_PREVIEW_BOTTOM
	stage.add_child(portrait)
	var identity := widgets.styled_label(Classes.player_display_name(model), &"HeadingLabel")
	identity.name = "HeroName"
	identity.add_theme_font_size_override("font_size", VoidTokens.FONT_HEADING + 4)
	identity.add_theme_color_override("font_color", Classes.accent(selected_class))
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_panel.add_child(identity)
	var class_text := Classes.label_of(selected_class, String(model.get("rank_id", "")),
		String(model.get("profession", "")))
	var subline := widgets.styled_label("%s  ·  LV %02d" % [class_text, int(model.get("level", 1))], &"MutedLabel")
	subline.name = "HeroSubline"
	subline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_panel.add_child(subline)
	hero_panel.add_child(_equipped_weapon_row(widgets, model))
	_add_rank_gate_note(hero_panel, widgets, model)
	if not profile_ready:
		var banner := widgets.chip("PROFILE UNAVAILABLE", &"ChipDanger")
		banner.name = "ProfileBanner"
		hero_panel.add_child(banner)
	_add_unspent_warning(hero_panel, widgets, model)
	var start_button := widgets._button("START", actions["start"], true)
	start_button.name = "StartRun"
	start_button.icon = Widgets.icon("play")
	start_button.add_theme_constant_override("icon_max_width", 30)
	start_button.tooltip_text = "Start or continue the run"
	start_button.custom_minimum_size.y = 64.0
	start_button.add_theme_font_size_override("font_size", VoidTokens.FONT_HEADING + 4)
	Widgets.set_disabled(start_button, not profile_ready)
	hero_panel.add_child(start_button)
	var reason := _start_reason(model, profile_ready)
	if not reason.is_empty():
		var reason_label := widgets.styled_label(reason, &"MutedLabel")
		reason_label.name = "StartReason"
		reason_label.add_theme_color_override("font_color", VoidTokens.HP_LOW)
		reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason_label.custom_minimum_size.x = 10.0
		hero_panel.add_child(reason_label)
	var caption := "%d / %d" % [model.get("inventory", []).size(), Widgets.pack_capacity(model)]
	var menu_inventory_button := widgets._button(caption, actions["toggle_menu_inventory"])
	menu_inventory_button.icon = Widgets.icon("chest")
	menu_inventory_button.add_theme_constant_override("icon_max_width", 26)
	Widgets.apply_pack_icon(menu_inventory_button, model)
	menu_inventory_button.tooltip_text = "Close Pack" if inventory_open else "Open Pack"
	menu_inventory_button.name = "MenuInventory"
	# The shell rewrites this caption to the bare count each update, so the word lives in a child.
	var pack_word := widgets.styled_label("PACK", &"EyebrowLabel")
	pack_word.name = "PackWord"
	pack_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pack_word.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	pack_word.offset_left = 58.0
	pack_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	menu_inventory_button.add_child(pack_word)
	Widgets.set_disabled(menu_inventory_button, not profile_ready)
	hero_panel.add_child(menu_inventory_button)
	hero_panel.add_child(_skill_tree_button(widgets, model, profile_ready, actions))
	var bounties_slot := _slot("BountiesSlot")
	hero_panel.add_child(bounties_slot)
	BountyScreen.add_entry(bounties_slot, widgets, model, profile_ready, actions)
	return menu_inventory_button


## Reserved place for a later control. It takes room only while it holds a visible one.
static func _slot(slot_name: String) -> VBoxContainer:
	var slot := VBoxContainer.new()
	slot.name = slot_name
	slot.visible = false
	slot.child_entered_tree.connect(func(child: Node) -> void:
		if child is Control:
			(child as Control).visibility_changed.connect(_follow_slot.bind(slot))
		_follow_slot(slot))
	slot.child_exiting_tree.connect(func(child: Node) -> void:
		if child is Control:
			(child as Control).visibility_changed.disconnect(_follow_slot.bind(slot))
		_follow_slot(slot, child))
	return slot


static func _follow_slot(slot: Control, leaving: Node = null) -> void:
	slot.visible = slot.get_children().any(func(child: Node) -> bool:
		return child != leaving and child is Control and (child as Control).visible)


## A locked Rank I stays reachable (the picker explains the requirement) but reads as secondary.
static func style_rank_button(button: Button, widgets: Widgets, model: Dictionary) -> void:
	var gate: Dictionary = SkillTreeModel.project(model)["gate"]
	if bool(gate["met"]):
		return
	button.tooltip_text = "Locked. Needs %s." % SkillTreeModel.gate_need(gate, "the Foundation Boss in Area 03")
	_style_locked(button, widgets, SkillTreeModel.gate_need(gate, "Boss"))


## The Rank II or III entry (V101-D95) shares the skill button's row: the column has no height to
## spare. A promotion that still misses something reads as locked and says how much.
static func add_rank_up(column: Node, widgets: Widgets, status: Dictionary, open: Callable) -> Button:
	var rank := V101RankProgressionMenu.rank_label(StringName(status.get("target_rank", "")))
	var missing: int = status.get("requirements", []).filter(
		func(entry: Dictionary) -> bool: return not entry["met"]).size()
	var button := widgets._button("PROMOTE TO %s" % rank.to_upper() if missing == 0
		else "%s  ·  %d missing" % [rank.to_upper(), missing], open, missing == 0)
	button.name = "OpenRankUp"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if missing > 0:
		button.icon = Widgets.icon("lock")
		button.add_theme_constant_override("icon_max_width", 18)
		button.add_theme_color_override("font_color", VoidTokens.INK_MUTED)
	var row := HBoxContainer.new()
	row.name = "RankUpRow"
	row.add_theme_constant_override("separation", 8)
	var skills := column.get_node_or_null("OpenSkillTree") as Button
	column.add_child(row)
	if skills != null:
		column.move_child(row, skills.get_index())
		skills.reparent(row)
		skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	return button


static func _style_locked(button: Button, widgets: Widgets, need: String) -> void:
	button.icon = Widgets.icon("lock")
	button.add_theme_constant_override("icon_max_width", 18)
	button.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	button.add_theme_color_override("font_color", VoidTokens.INK_MUTED)
	button.custom_minimum_size.y = 32.0
	var requirement := widgets.styled_label(need, &"MutedLabel")
	requirement.name = "RankRequirement"
	requirement.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	requirement.mouse_filter = Control.MOUSE_FILTER_IGNORE
	requirement.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	requirement.offset_right = -12.0
	requirement.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	requirement.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(requirement)


## A Rank I character (the model carries its `skill_build`) opens the skill build through the
## shell. Anyone else gets the read-only preview (owner decision 2026-12-19), which issues no
## command. Like every menu command it is disabled while the profile is unavailable.
static func _skill_tree_button(widgets: Widgets, model: Dictionary, profile_ready: bool,
		actions: Dictionary) -> Button:
	var button := widgets._button("SKILL TREE PREVIEW", func() -> void: pass)
	button.name = "OpenSkillTree"
	button.icon = Widgets.icon("skill_tree")
	button.add_theme_constant_override("icon_max_width", 26)
	var build: Dictionary = model.get("skill_build", {})
	if actions.has("open_skill_build") and not build.is_empty():
		button.text = "%s  ·  %d SP" % [SKILL_BUILD_LABEL, int(build["points"])]
		button.tooltip_text = "Learn and slot class skills" \
			if SkillTreeModel.has_live_skills(StringName(String(build.get("profession", "")))) \
			else "View class skills. None can be learned yet; your points are banked."
		var open_build: Callable = actions["open_skill_build"]
		button.pressed.connect(func() -> void: open_build.call(button))
	else:
		button.tooltip_text = "Preview the Rank I skill tree"
		button.pressed.connect(func() -> void: SkillTreeScreen.open(button, model, widgets))
	Widgets.set_disabled(button, not profile_ready)
	return button


## Why START is unavailable, shown under the button. Empty when it can start.
static func _start_reason(model: Dictionary, profile_ready: bool) -> String:
	if not profile_ready:
		return "Profile unavailable. See the status message below."
	if model.has("can_start") and not bool(model["can_start"]):
		if StringName(model.get("weapon_family", "")) == &"":
			return "Equip a weapon in the Pack to start."
		return "Cannot start yet. See the status message below."
	return ""


## V101-D104: promotion refunds every attribute point, so a ranked character with unplaced points
## is warned next to START. It never blocks the run and never places points by itself.
static func unspent_warning(model: Dictionary) -> String:
	var points := int(model.get("unspent_attribute_points", 0))
	if points <= 0 or RankRules.order(StringName(String(model.get("rank_id", "")))) < 2:
		return ""
	if points == 1:
		return "%d unspent attribute point. Place it before you start." % points
	return "%d unspent attribute points. Place them before you start." % points


static func _add_unspent_warning(panel: VBoxContainer, widgets: Widgets, model: Dictionary) -> void:
	var text := unspent_warning(model)
	if text.is_empty():
		return
	var label := widgets.styled_label(text, &"MutedLabel")
	label.name = "RankUnspentWarning"
	label.add_theme_color_override("font_color", VoidTokens.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 10.0
	panel.add_child(label)


## One line replacing the old lone lock icon: what the Rank I gate still needs.
static func _add_rank_gate_note(panel: VBoxContainer, widgets: Widgets, model: Dictionary) -> void:
	if (not bool(model.get("v101", false)) or not model.has("mastery_by_family")
			or RankRules.order(StringName(String(model.get("rank_id", "")))) >= 1):
		return
	var gate: Dictionary = SkillTreeModel.project(model)["gate"]
	if bool(gate["met"]):
		return
	var row := HBoxContainer.new()
	row.name = "RankGateNote"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(widgets.icon_rect("lock", 18.0, VoidTokens.INK_MUTED))
	row.add_child(widgets.styled_label("Rank I locked  ·  " + SkillTreeModel.gate_need(gate, "Area 03 boss"), &"MutedLabel"))
	panel.add_child(row)


static func _add_base_attributes(panel: VBoxContainer, model: Dictionary, widgets: Widgets,
		actions: Dictionary) -> void:
	var allocate: Callable = actions["allocate_attribute"]
	var step := int(actions.get("attribute_step", 1))
	var remaining := int(model["unspent_attribute_points"])
	var allocations: Dictionary = model["attribute_allocations"]
	var head := HBoxContainer.new()
	head.name = "AttributeHeader"
	panel.add_child(head)
	var title := widgets.styled_label("ATTRIBUTES", &"EyebrowLabel")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if actions.has("select_attribute_step"):
		_add_step_selector(head, widgets, step, remaining, actions["select_attribute_step"])
	var points_chip := widgets.icon_chip("points", str(remaining), &"ChipGold" if remaining > 0 else &"Chip",
		"Unspent attribute points")
	var summary: Label = points_chip.get_meta("label")
	summary.name = "UnspentAttributePoints"
	head.add_child(points_chip)
	var stats: Variant = model.get("stats")
	if stats is Dictionary and not (stats as Dictionary).is_empty():
		var stat_row := HBoxContainer.new()
		stat_row.name = "StatSummary"
		panel.add_child(stat_row)
		widgets.build_stat_chips(stat_row, stats, true, true)
	var grid := GridContainer.new()
	grid.name = "AttributeGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	for attribute: StringName in AttributeAllocation.IDS:
		var label := String(attribute).to_upper()
		var full := String(ATTRIBUTE_NAMES.get(attribute, label))
		var button := widgets._button("%s   %d   +" % [full.to_upper(), int(allocations[attribute])], allocate.bind(attribute))
		button.name = "Allocate_%s" % attribute
		button.icon = Widgets.icon("attr_" + String(attribute))
		button.add_theme_constant_override("icon_max_width", 22)
		button.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL + 1)
		button.tooltip_text = "Spend one point on %s" % full if step == 1 \
			else "Spend up to %d points on %s" % [step, full]
		button.custom_minimum_size.y = 34.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Widgets.set_disabled(button, remaining == 0)
		grid.add_child(button)


## V101-D105: how many points the next press places. It shares the header row, which keeps the
## second attribute row above the column's scroll edge at 1280x720.
## With nothing to place it is disabled, so it adds no keyboard stop on the way to START.
static func _add_step_selector(head: HBoxContainer, widgets: Widgets, current: int, remaining: int,
		select: Callable) -> void:
	for step: int in AttributeAllocation.STEPS:
		var button := widgets._button("x%d" % step, select.bind(step))
		button.name = "AttributeStep_%d" % step
		button.tooltip_text = "Points per press"
		button.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
		button.custom_minimum_size = Vector2(54.0, 30.0)
		if step == current:
			widgets.mark_selected(button)
		Widgets.set_disabled(button, remaining == 0)
		head.add_child(button)


## Eight equipment slots as icon tiles, read from the menu projection (display only).
static func _add_loadout(panel: VBoxContainer, model: Dictionary, widgets: Widgets) -> void:
	var gear: Dictionary = model.get("equipment", {})
	var grid := GridContainer.new()
	grid.name = "LoadoutGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	# The tiles share the column's free height instead of leaving a gap above the level block.
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(grid)
	for slot: Variant in model.get("equipment_slots", V101ItemTemplate.SLOT_ORDER):
		grid.add_child(_gear_tile(widgets, String(slot), gear.get(String(slot), {})))


static func _gear_tile(widgets: Widgets, slot: String, row: Dictionary) -> PanelContainer:
	var filled := not row.is_empty()
	var tile := PanelContainer.new()
	tile.name = "LoadoutSlot_%s" % slot
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.custom_minimum_size.y = GEAR_TILE_HEIGHT
	var box := StyleBoxFlat.new()
	box.bg_color = VoidTokens.PANEL_RAISED if filled else VoidTokens.PANEL_DISABLED
	box.border_color = VoidTokens.GOLD_DEEP if filled else VoidTokens.PANEL_EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	box.content_margin_left = 4
	box.content_margin_right = 4
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	tile.add_theme_stylebox_override("panel", box)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(stack)
	var glyph_box := CenterContainer.new()
	glyph_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(glyph_box)
	var shown := Widgets.humanize(slot)
	if filled:
		var id := StringName(row.get("template_id", ""))
		var look := GearDisplay.describe(id, StringName(slot))
		look.tier = int(row.get("tier", 0))
		look.known = true
		look.display_name = ItemNames.of(String(id))
		look.quality = StringName(str(row.get("quality_id", "")))
		glyph_box.add_child(GearIcon.create(look, GEAR_ICON_EXTENT))
		tile.tooltip_text = "%s: %s (%s)" % [shown, look.display_name, String(row.get("quality_id", "")).capitalize()]
	else:
		# The same dim slot glyph the Pack shows in an empty equipment row.
		var empty := widgets.icon_rect("slot_" + slot, GEAR_ICON_EXTENT, Color(1.0, 1.0, 1.0, 0.28))
		empty.name = "EmptySlotGlyph"
		glyph_box.add_child(empty)
		tile.tooltip_text = "%s: empty" % shown
	var caption := widgets.styled_label(shown.to_upper(), &"MutedLabel")
	caption.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not filled:
		caption.add_theme_color_override("font_color", VoidTokens.INK_DISABLED)
	stack.add_child(caption)
	return tile


## Mastery of the equipped weapon family; skipped when the read model carries no mastery bank.
static func _add_mastery(panel: VBoxContainer, model: Dictionary, widgets: Widgets) -> void:
	if not model.has("mastery_by_family") or StringName(model.get("weapon_family", "")) == &"":
		return
	for row: Dictionary in SkillTreeModel.project(model)["professions"]:
		if not bool(row["equipped"]):
			continue
		var mastery: Dictionary = row["mastery"]
		if not bool(mastery["known"]):
			return
		var line := HBoxContainer.new()
		line.name = "MasteryRow"
		line.add_theme_constant_override("separation", 8)
		panel.add_child(line)
		line.add_child(widgets.icon_rect("weapon_%s" % row["family"], 22.0))
		var name_label := widgets.styled_label("%s MASTERY" % String(row["family_name"]).to_upper(), &"EyebrowLabel")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var detail := "Lv %d" % int(mastery["level"])
		if int(mastery["next_level"]) > 0:
			detail += "  ·  %d%%" % int(mastery["progress_pct"])
		line.add_child(widgets.styled_label(detail, &"MutedLabel"))
		if int(mastery["next_level"]) > 0:
			var bar := widgets._bar(float(int(mastery["progress_pct"])) / 100.0, VoidTokens.GOLD, 8.0)
			bar.name = "MasteryBar"
			panel.add_child(bar)
		return


static func _build_read_only_rank(columns: HBoxContainer, widgets: Widgets,
		rank_panel: V101RankProgressionMenu, model: Dictionary, select_base: Callable) -> void:
	var progress := _column(widgets, CLASS_WIDTH)
	columns.add_child(progress)
	widgets.section_header(progress, "PROGRESS · VIEW ONLY")
	progress.add_child(rank_panel)
	var world := _column(widgets, WORLD_WIDTH)
	columns.add_child(world)
	widgets.section_header(world, "WORLD · VIEW ONLY")
	var notice := widgets._wrapped_label("This view only shows progress and cannot start a run.",
		14, VoidTokens.INK, WORLD_WIDTH - 20.0)
	notice.name = "RankIWorldStatus"
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(notice)
	var hero := _column(widgets, HERO_WIDTH)
	columns.add_child(hero)
	widgets.section_header(hero, "RANK I CHARACTER")
	var identity := widgets.styled_label(rank_panel.read_only_profession(), &"HeadingLabel")
	identity.name = "RankIProfession"
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(identity)
	if select_base.is_valid():
		_add_rank_base_roster(hero, widgets, Classes.ready_base_entries(model, true), select_base)


static func _add_rank_base_roster(panel: VBoxContainer, widgets: Widgets,
		entries: Array[Dictionary], select_base: Callable) -> void:
	if entries.is_empty():
		return
	widgets.section_header(panel, "BASE CHARACTERS")
	var scroll := ScrollContainer.new()
	scroll.name = "RankBaseRoster"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = minf(160.0, 45.0 * entries.size() + 5.0 * (entries.size() - 1))
	panel.add_child(scroll)
	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 5)
	scroll.add_child(choices)
	for entry: Dictionary in entries:
		var id := StringName(entry["character_id"])
		# "char_2" is an internal id; the player sees only its number.
		var button := widgets._button("Character %s · LV %02d" % [String(id).trim_prefix("char_"), int(entry["level"])],
			select_base.bind(id))
		button.name = "Select_%s" % id
		button.add_theme_font_size_override("font_size", 17)
		button.custom_minimum_size.y = 45.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(button)


## The character column's own vertical scroll. Returns the body that receives its content; a thin
## margin keeps focus outlines from being clipped at the scroll edge.
static func _scrolling_body(panel: VBoxContainer, scroll_name: String = "CharacterScroll") -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = scroll_name
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 4)
	scroll.add_child(inset)
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	inset.add_child(body)
	return body


static func _scroll_pack_column(pack_panel: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "MenuPackScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.x = WORLD_WIDTH + 2.0 * Widgets.PANEL_BLEED.x + 18.0
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_left", int(Widgets.PANEL_BLEED.x))
	inset.add_theme_constant_override("margin_right", int(Widgets.PANEL_BLEED.x))
	inset.add_theme_constant_override("margin_top", int(Widgets.PANEL_BLEED.y))
	inset.add_theme_constant_override("margin_bottom", int(Widgets.PANEL_BLEED.y))
	scroll.add_child(inset)
	inset.add_child(pack_panel)
	return scroll


static func _title_block(widgets: Widgets) -> VBoxContainer:
	var block := VBoxContainer.new()
	block.name = "TitleBlock"
	block.add_theme_constant_override("separation", 6)
	var title := widgets.styled_label("VOID REBIRTH", &"TitleLabel")
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	var spaced := FontVariation.new()
	spaced.base_font = ThemeDB.fallback_font
	spaced.spacing_glyph = 12
	title.add_theme_font_override("font", spaced)
	block.add_child(title)
	block.add_child(Ornament.new())
	return block


static func _column(widgets: Widgets, width: float) -> VBoxContainer:
	var column := widgets._panel()
	column.custom_minimum_size.x = width
	column.size_flags_vertical = Control.SIZE_FILL
	return column


## Equipped weapon at a glance: its glyph and, for the Base weapons, the normal / active / passive
## skill tiles with one number each. No sentence; details are tooltips.
static func _equipped_weapon_row(widgets: Widgets, model: Dictionary) -> Control:
	var family := StringName(model.get("weapon_family", ""))
	var row := HBoxContainer.new()
	row.name = "EquippedWeapon"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	if family == &"":
		row.tooltip_text = "No weapon equipped"
		row.add_child(widgets.icon_rect("lock", 22.0, VoidTokens.INK_MUTED))
		row.add_child(widgets.styled_label("No weapon equipped", &"MutedLabel"))
		return row
	row.tooltip_text = "Equipped weapon: %s" % SkillFacts.family_name(family)
	var glyph := widgets.icon_rect("weapon_%s" % family, 40.0)
	glyph.name = "WeaponGlyph"
	row.add_child(glyph)
	var weapon_name := widgets.styled_label(SkillFacts.family_name(family), &"BodyLabel")
	weapon_name.name = "WeaponName"
	row.add_child(weapon_name)
	if V101ItemTemplate.supports_weapon_family(family):
		var facts := SkillFacts.for_family(family, SkillFacts.mastery_level(model, family))
		for role: StringName in [&"normal", &"active", &"passive"]:
			var entry: Dictionary = facts[String(role)]
			var tile: Control = SkillTile.new()
			tile.name = "Skill_%s" % role
			tile.call("show_skill", entry["icon_id"], role, entry["number"], entry["tip"])
			row.add_child(tile)
	return row


## Enlarges only the selected card built by the area picker: taller art, with the title and caption
## moved down by the same amount. Locked and unselected cards keep their quiet size.
static func _feature_selected_area(panel: VBoxContainer) -> void:
	var cards := panel.get_children().filter(func(node: Node) -> bool: return node.has_meta("card_state"))
	var height := AREA_FEATURE_HEIGHT if cards.size() <= Areas.ROOMY_CARDS else COMPACT_AREA_FEATURE_HEIGHT
	for node: Node in panel.get_children():
		var card := node as Button
		if card == null or card.get_meta("card_state", &"") != &"selected":
			continue
		var extra: float = height - Areas.FEATURE_CARD_HEIGHT
		card.custom_minimum_size.y = height
		for child: Node in card.get_children():
			if child is AreaArt:
				var art := child as AreaArt
				art.offset_bottom += extra
				if art.use_hollow_reach:
					if art.is_node_ready():
						_tall_crop(art)
					else:
						art.ready.connect(func() -> void: _tall_crop(art), CONNECT_ONE_SHOT)
			elif child is Label and child.name != "AreaFacts":
				(child as Control).offset_top += extra
				(child as Control).offset_bottom += extra
		var caption_top: float = Areas.FEATURE_ART_BOTTOM + extra + 12.0
		if card.is_inside_tree():
			Widgets.card_margins(card, -1.0, caption_top)
		else:
			# Connected after the picker's own margin pass, so this one wins.
			card.ready.connect(func() -> void: Widgets.card_margins(card, -1.0, caption_top), CONNECT_ONE_SHOT)


## The crop is private to this card's art node, so changing its region touches no shared resource.
static func _tall_crop(art: AreaArt) -> void:
	var crop := art.get("_crop") as AtlasTexture
	if crop != null:
		crop.region = AREA_ART_REGION


static func _spacer() -> Control:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer
