extends Control
## W3-13: Rank I skill build overlay. It shows the projection of the last `skill_build` read
## model and emits `skill_command`; it applies nothing itself, so a refused command changes
## nothing until the owner calls `show_build` with the next model; the owner reports a refusal
## with `show_notice`. Keyboard and gamepad: arrows move between cards and buttons, accept on a
## card jumps to its actions, cancel steps back and then closes. Focus taken by the screen
## behind the overlay comes back to it.

signal skill_command(operation: StringName, skill_id: StringName, slot: int)
signal closed

const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const Transaction = preload("res://game/application/skills/skill_loadout_transaction.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Diagram = preload("res://game/presentation/screens/skill_tree/skill_diagram.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const Theme_ = preload("res://assets/ui/theme/void_theme.tres")

const LAYER_NAME: String = "SkillBuildLayer"
const DETAIL_WIDTH: float = 380.0
const CARD_HEIGHT: float = 100.0
const CARD_PAD: float = 10.0
const CARD_ICON_SIZE: float = 68.0
const DETAIL_ICON_SIZE: float = 42.0
const SLOT_ICON_SIZE: float = 34.0
## The detail text takes what the fixed blocks leave, never less than this, and scrolls beyond.
const TEXT_MIN_HEIGHT: float = 56.0
const SCROLL_STEP: int = 48
const ACTION_HEIGHT: float = 44.0
const CLEAR_HEIGHT: float = 36.0
## Refund and Cancel share this width at the row's end, so a second click lands on Cancel.
const RESPEC_WIDTH: float = 260.0
## Learn turns into Rank up in place, so a double press must not buy two ranks. The same wait
## keeps a double press from confirming a refund.
const UPGRADE_WAIT_MSEC: int = 400

## Real time in milliseconds; a test drives its own.
var clock_msec: Callable = Time.get_ticks_msec

var _widgets: Widgets
var _opener: Control
var _build_model: Dictionary = {}
var _projection: Dictionary = {}
var _skills: Dictionary = {} # skill id -> projected skill
var _selected: StringName = &""

var _title: Label
var _points: Label
var _notice: Label
var _core: Label
var _core_row: HBoxContainer
var _core_icon: TextureRect
var _columns: HBoxContainer
var _cards: Dictionary = {} # skill id -> Button
var _grid: Array = [] # branch columns of card buttons
var _branch_heads: Dictionary = {}
var _detail_name: Label
var _detail_icon: TextureRect
var _detail_scroll: ScrollContainer
var _detail_kind: Label
var _detail_effect: Label
var _comparison: Label
var _diagram: Diagram
var _upgrade: Button
var _upgrade_reason: Label
var _slot_buttons: Array[Button] = []
var _slot_reason: Label
var _slot_names: Array[Label] = []
var _slot_icons: Array[TextureRect] = []
var _clear_buttons: Array[Button] = []
var _close: Button
var _command_notice: Label
var _notice_text: String = ""
var _notice_revision: int = 0
var _last_focus: Control
var _upgrade_wait_until: int = 0
var _respec_note: Label
var _respec: Button
var _respec_confirm: Button
var _respec_cancel: Button
var _confirming: bool = false
var _confirm_wait_until: int = 0
var _tree_key: StringName = &"?"


## Opens the overlay in the opener's viewport and returns its layer; a second call returns the
## open one. Connect `skill_command` on `screen_of(layer)`.
static func open(opener: Control, skill_build: Dictionary, widgets: Widgets) -> CanvasLayer:
	var viewport: Viewport = opener.get_viewport()
	var existing: Node = viewport.get_node_or_null(LAYER_NAME)
	if existing != null:
		return existing as CanvasLayer
	var layer := CanvasLayer.new()
	layer.name = LAYER_NAME
	layer.layer = 40
	var screen: Control = load("res://game/presentation/screens/skill_build/skill_build_screen.gd").new()
	screen.name = "SkillBuildScreen"
	screen._opener = opener
	screen._widgets = widgets
	screen._build_model = skill_build.duplicate(true)
	layer.add_child(screen)
	viewport.add_child(layer)
	return layer


static func screen_of(layer: CanvasLayer) -> Control:
	return layer.get_node("SkillBuildScreen") as Control


func _ready() -> void:
	theme = Theme_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_frame()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	show_build(_build_model)
	_focus_default.call_deferred()


## Replaces what is shown with the next read model. Focus and selection are kept.
func show_build(skill_build: Dictionary) -> void:
	if int(skill_build.get("revision", 0)) != int(_build_model.get("revision", 0)):
		_confirming = false # What was asked about has changed.
	_build_model = skill_build.duplicate(true)
	if int(_build_model.get("revision", 0)) != _notice_revision:
		_notice_text = ""
	if not is_node_ready():
		return
	_command_notice.text = _notice_text
	var focused: Control = get_viewport().gui_get_focus_owner()
	var held := focused != null and is_ancestor_of(focused)
	_projection = Model.project(_build_model)
	var upgraded: Array[StringName] = []
	var before: Dictionary = _skills.duplicate()
	_skills.clear()
	for branch: Dictionary in _projection["branches"]:
		for skill: Dictionary in branch["skills"]:
			_skills[skill["id"]] = skill
			# A higher rank is an accepted upgrade; a refused command shows the same ranks.
			if before.has(skill["id"]) and int(skill["rank"]) > int(before[skill["id"]]["rank"]):
				upgraded.append(skill["id"])
				_upgrade_wait_until = int(clock_msec.call()) + UPGRADE_WAIT_MSEC
	if _tree_key != _projection["profession"]:
		_tree_key = _projection["profession"]
		_build_columns()
		_selected = &"" if _skills.is_empty() else _skills.keys()[0]
		held = false
		_focus_default.call_deferred()
	_refresh()
	for id in upgraded:
		if not _widgets.reduced_skill_effects:
			var icon: TextureRect = _cards[id].get_node("SkillIcon")
			icon.self_modulate = Color(1.85, 1.64, 1.2)
			icon.create_tween().tween_property(icon, "self_modulate", Color.WHITE, 0.38)
	# A button that just became disabled has lost focus: give it back to the selected card.
	if held and (get_viewport().gui_get_focus_owner() == null or focused.focus_mode == Control.FOCUS_NONE):
		_focus_default()


## A line for the owner to say why a command was refused. It stays until `show_build` carries
## another revision, or until an empty text. Nothing else changes and focus does not move.
func show_notice(text: String) -> void:
	_notice_text = text
	_notice_revision = int(_build_model.get("revision", 0))
	if is_node_ready():
		_command_notice.text = text


func projection() -> Dictionary:
	return _projection


func selected_skill() -> StringName:
	return _selected


func select(skill_id: StringName) -> void:
	if _skills.has(skill_id) and skill_id != _selected:
		_selected = skill_id
		_detail_scroll.scroll_vertical = 0
		_refresh()


## Removes the overlay at once, then emits `closed`. The opener takes focus back only when it
## still exists and nothing else (for example the `closed` handler) holds it.
func close() -> void:
	if not is_inside_tree():
		return
	var viewport := get_viewport()
	if viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.disconnect(_on_focus_changed)
	var layer := get_parent()
	layer.get_parent().remove_child(layer)
	layer.queue_free()
	closed.emit()
	if viewport.gui_get_focus_owner() == null and is_instance_valid(_opener) \
			and not _opener.is_queued_for_deletion() and _opener.is_inside_tree() \
			and _opener.focus_mode != Control.FOCUS_NONE:
		_opener.grab_focus()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _confirming:
		_cancel_respec()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and (focused == _detail_scroll or focused == _upgrade or focused == _respec or _slot_buttons.has(focused) or _clear_buttons.has(focused)) \
			and _cards.has(_selected):
		(_cards[_selected] as Button).grab_focus()
	else:
		close()


func _focus_default() -> void:
	var target: Button = _cards.get(_selected, _close)
	if target != null and target.is_inside_tree():
		target.grab_focus()


func _on_focus_changed(control: Control) -> void:
	if control == null:
		return
	if is_ancestor_of(control):
		_last_focus = control
	elif not _is_above(control):
		_reclaim_focus.call_deferred()


## A control of another overlay at this layer or higher keeps the focus: two overlays that
## both reclaimed it would never stop.
func _is_above(control: Control) -> bool:
	var node: Node = control
	while node != null:
		if node is CanvasLayer:
			return (node as CanvasLayer).layer >= (get_parent() as CanvasLayer).layer
		node = node.get_parent()
	return false


func _reclaim_focus() -> void:
	if not is_inside_tree():
		return
	var holder := get_viewport().gui_get_focus_owner()
	if holder != null and (is_ancestor_of(holder) or _is_above(holder)):
		return
	if is_instance_valid(_last_focus) and _last_focus.focus_mode != Control.FOCUS_NONE:
		_last_focus.grab_focus()
	else:
		_focus_default()


# --- construction --------------------------------------------------------------------------------
func _build_frame() -> void:
	var dim := ColorRect.new()
	dim.color = VoidTokens.STONE_DEEP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	root.add_child(header)
	header.add_child(_widgets.icon_rect("skill_tree", 36.0))
	header.add_child(_widgets.styled_label("SKILL BUILD", &"HeadingLabel"))
	_title = _label(header, "Subject", &"BodyLabel")
	# Sits in the header's free width and within its height, so a refusal moves nothing.
	_command_notice = _wrapped(header, "CommandNotice", &"BodyLabel", 16)
	_command_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_command_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_command_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_command_notice.max_lines_visible = 2
	_command_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_command_notice.add_theme_color_override("font_color", VoidTokens.DANGER)
	var chip := _widgets.chip("", &"ChipGold")
	chip.name = "PointsChip"
	_points = chip.get_child(0)
	_points.add_theme_font_size_override("font_size", 20)
	header.add_child(chip)
	_close = _widgets._button("CLOSE  Esc", close)
	_close.name = "CloseSkillBuild"
	header.add_child(_close)
	root.add_child(_build_notes())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	_columns = HBoxContainer.new()
	_columns.name = "Branches"
	_columns.add_theme_constant_override("separation", 12)
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_columns)
	body.add_child(_build_detail())


## Core passive, the unavailable-profession notice and the refund controls share one line.
func _build_notes() -> Control:
	var row := HBoxContainer.new()
	row.name = "Notes"
	row.custom_minimum_size.y = CLEAR_HEIGHT
	row.add_theme_constant_override("separation", 16)
	_core_row = HBoxContainer.new()
	_core_row.add_theme_constant_override("separation", 8)
	row.add_child(_core_row)
	_core_icon = _skill_icon("CoreIcon", SLOT_ICON_SIZE)
	_core_row.add_child(_core_icon)
	_core = _label(_core_row, "CorePassive", &"MutedLabel")
	_core.add_theme_font_size_override("font_size", 18)
	_notice = _label(row, "Notice", &"BodyLabel")
	_respec_note = _wrapped(row, "RefundNote", &"BodyLabel", 17)
	_respec_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_respec_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_respec_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_respec_note.add_theme_color_override("font_color", VoidTokens.HP_LOW)
	_respec = _respec_button(row, "Respec", "", _press_respec)
	_respec_confirm = _respec_button(row, "ConfirmRespec", "", _press_confirm_respec)
	_respec_cancel = _respec_button(row, "CancelRespec", "Cancel", _cancel_respec)
	_respec.custom_minimum_size.x = RESPEC_WIDTH
	_respec_cancel.custom_minimum_size.x = RESPEC_WIDTH
	return row


func _respec_button(row: Control, button_name: String, text: String, pressed: Callable) -> Button:
	var button := _widgets._button(text, pressed)
	button.name = button_name
	button.custom_minimum_size.y = CLEAR_HEIGHT
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	return button


func _build_detail() -> Control:
	var frame := PanelContainer.new()
	frame.name = "DetailPane"
	frame.custom_minimum_size.x = DETAIL_WIDTH
	var surface := StyleBoxFlat.new()
	surface.bg_color = VoidTokens.PANEL
	surface.border_color = VoidTokens.PANEL_EDGE
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(VoidTokens.RADIUS_PANEL)
	surface.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", surface)
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", 4)
	frame.add_child(pane)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	pane.add_child(heading)
	_detail_icon = _skill_icon("DetailIcon", DETAIL_ICON_SIZE)
	heading.add_child(_detail_icon)
	_detail_name = _label(heading, "SkillName", &"HeadingLabel")
	pane.add_child(_build_detail_text())
	_upgrade = _widgets._button("", _press_upgrade, true)
	_upgrade.name = "Upgrade"
	_upgrade.add_theme_font_size_override("font_size", 20)
	_upgrade.custom_minimum_size.y = ACTION_HEIGHT
	pane.add_child(_upgrade)
	_upgrade_reason = _wrapped(pane, "UpgradeReason", &"BodyLabel", 17)
	_upgrade_reason.add_theme_color_override("font_color", VoidTokens.DANGER)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pane.add_child(row)
	for index: int in SkillLoadoutRules.RANK_1_SLOTS:
		var button := _widgets._button("Slot %d" % (index + 1), _press_slot.bind(index))
		button.name = "SetSlot%d" % (index + 1)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = ACTION_HEIGHT
		row.add_child(button)
		_slot_buttons.append(button)
	_slot_reason = _wrapped(pane, "SlotReason", &"MutedLabel", 17)
	_label(pane, "SlotsHeading", &"EyebrowLabel").text = "AUTO-CAST  ·  SLOT 1 FIRST"
	for index: int in SkillLoadoutRules.RANK_1_SLOTS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		pane.add_child(line)
		var icon := _skill_icon("LoadoutIcon%d" % (index + 1), SLOT_ICON_SIZE)
		line.add_child(icon)
		_slot_icons.append(icon)
		var slot_name := _label(line, "Loadout%d" % (index + 1), &"BodyLabel")
		slot_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slot_names.append(slot_name)
		var clear := _widgets._button("Clear", _press_clear.bind(index))
		clear.name = "ClearSlot%d" % (index + 1)
		clear.tooltip_text = "Clear Slot 1. If Slot 2 is filled, it moves up to Slot 1." if index == 0 else "Clear Slot 2."
		clear.custom_minimum_size.y = CLEAR_HEIGHT
		line.add_child(clear)
		_clear_buttons.append(clear)
	return frame


## Kind and effect of the selected skill in a bounded area, so no text can grow the screen.
func _build_detail_text() -> ScrollContainer:
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "DetailText"
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.custom_minimum_size.y = TEXT_MIN_HEIGHT
	_detail_scroll.focus_mode = Control.FOCUS_NONE
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = VoidTokens.GOLD_BRIGHT
	ring.set_border_width_all(2)
	_detail_scroll.add_theme_stylebox_override("focus", ring)
	_detail_scroll.draw_focus_border = true
	_detail_scroll.gui_input.connect(_on_detail_input)
	_detail_scroll.get_v_scroll_bar().changed.connect(_sync_detail_focus)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 4)
	_detail_scroll.add_child(text)
	_detail_kind = _wrapped(text, "SkillKind", &"MutedLabel", 17)
	_detail_effect = _wrapped(text, "SkillEffect", &"BodyLabel", 17)
	_comparison = _wrapped(text, "NextRank", &"BodyLabel", 17)
	_comparison.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	_diagram = Diagram.new(_widgets)
	text.add_child(_diagram)
	return _detail_scroll


## The text takes the keyboard only while there is something to scroll.
func _sync_detail_focus() -> void:
	if not is_inside_tree():
		return
	var bar := _detail_scroll.get_v_scroll_bar()
	var mode := Control.FOCUS_ALL if bar.max_value > bar.page + 0.5 else Control.FOCUS_NONE
	if mode == _detail_scroll.focus_mode:
		return
	var held := _detail_scroll.has_focus()
	_detail_scroll.focus_mode = mode
	_wire_focus()
	if held and mode == Control.FOCUS_NONE:
		_focus_default()


## Up and down scroll the text; at either end they move the focus on. Both are consumed here, or
## the container's own key scrolling would keep the focus at the end.
func _on_detail_input(event: InputEvent) -> void:
	var down := event.is_action_pressed("ui_down", true)
	if not down and not event.is_action_pressed("ui_up", true):
		return
	_detail_scroll.accept_event()
	var bar := _detail_scroll.get_v_scroll_bar()
	if (down and bar.value + bar.page < bar.max_value - 0.5) or (not down and bar.value > 0.5):
		_detail_scroll.scroll_vertical += SCROLL_STEP if down else -SCROLL_STEP
		return
	var next := _detail_scroll.find_valid_focus_neighbor(SIDE_BOTTOM if down else SIDE_TOP)
	if next != null:
		next.grab_focus()


func _build_columns() -> void:
	for child: Node in _columns.get_children():
		child.free()
	_cards.clear()
	_grid.clear()
	_branch_heads.clear()
	var tree := V101SkillCatalog.for_class(_projection["profession"])
	_core_icon.texture = null if tree.is_empty() else Glyphs.texture(tree[0].skill_id)
	_core_icon.visible = _core_icon.texture != null
	for branch: Dictionary in _projection["branches"]:
		var column := VBoxContainer.new()
		column.name = "Branch_%s" % branch["id"]
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 8)
		_columns.add_child(column)
		_widgets.section_header(column, "%s  ·  %s" % [String(branch["name"]).to_upper(), branch["family_name"]])
		_branch_heads[branch["id"]] = _label(column, "BranchSpent", &"MutedLabel")
		var cards: Array[Button] = []
		for skill: Dictionary in branch["skills"]:
			var card := _card(skill["id"])
			card.draw.connect(_draw_progress.bind(card, skill["id"], not cards.is_empty()))
			card.resized.connect(_fit_card.bind(card))
			column.add_child(card)
			cards.append(card)
		_grid.append(cards)


func _card(skill_id: StringName) -> Button:
	var card := _widgets._button("", _press_card.bind(skill_id))
	card.name = "Card_%s" % skill_id
	card.theme_type_variation = &"Button"
	card.custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.focus_entered.connect(select.bind(skill_id))
	var icon := _skill_icon("SkillIcon", CARD_ICON_SIZE)
	icon.texture = Glyphs.texture(skill_id)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	icon.position.x = CARD_PAD
	card.add_child(icon)
	icon.visible = icon.texture != null
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(CARD_PAD))
	if icon.visible:
		lines.offset_left += CARD_ICON_SIZE + CARD_PAD
	card.add_child(lines)
	var title := _label(lines, "Name", &"BodyLabel")
	title.add_theme_font_size_override("font_size", 18)
	_label(lines, "Rank", &"MutedLabel").add_theme_font_size_override("font_size", 17)
	_wrapped(lines, "Status", &"BodyLabel", 17)
	for line: Label in lines.get_children():
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cards[skill_id] = card
	return card


## Leave the text column wide enough for the longest gates at 720p.
func _fit_card(card: Button) -> void:
	var icon := card.get_node("SkillIcon") as TextureRect
	var extent := clampf(minf(card.size.x * 0.24, card.size.y - 42.0), CARD_ICON_SIZE, 110.0)
	icon.size = Vector2.ONE * extent
	icon.position = Vector2(CARD_PAD + 4, (card.size.y - extent) * 0.5 - 5)
	(card.get_node("Lines") as Control).offset_left = icon.position.x + extent + CARD_PAD + 4


## Branch rails denote shared SP, not an invented prerequisite between sibling cards.
func _draw_progress(card: Button, id: StringName, connected: bool) -> void:
	if not _skills.has(id):
		return
	var skill: Dictionary = _skills[id]
	var icon := card.get_node("SkillIcon") as TextureRect
	var center := icon.position + icon.size * 0.5
	var learned: bool = skill.rank > 0
	var color := VoidTokens.GOLD_BRIGHT if skill.can_upgrade else (
		VoidTokens.HP_GOOD if learned else VoidTokens.INK_DISABLED)
	var left := icon.position.x
	var top := icon.position.y + icon.size.y + 6.0
	if connected:
		card.draw_line(Vector2(center.x, -8), Vector2(center.x, 0), color, 2)
		var jewel := Vector2(center.x, -4)
		card.draw_colored_polygon(PackedVector2Array([jewel + Vector2.UP * 4, jewel + Vector2.RIGHT * 4,
			jewel + Vector2.DOWN * 4, jewel + Vector2.LEFT * 4]), color)
	var pitch: float = icon.size.x / float(skill.max_rank)
	for i: int in skill.max_rank:
		var rect := Rect2(left + i * pitch + 1, top, pitch - 2, 4)
		card.draw_rect(rect, VoidTokens.HP_GOOD if i < skill.rank else VoidTokens.PANEL_EDGE)
		if skill.can_upgrade and i == skill.rank:
			card.draw_rect(rect, VoidTokens.GOLD_BRIGHT, false, 1.5)
	if _selected == id:
		card.draw_rect(Rect2(0, 8, 4, card.size.y - 16), VoidTokens.GOLD_BRIGHT)


func _skill_icon(node_name: String, extent: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.custom_minimum_size = Vector2(extent, extent)
	icon.size = icon.custom_minimum_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _label(parent: Node, label_name: String, variation: StringName) -> Label:
	var label := _widgets.styled_label("", variation)
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _wrapped(parent: Node, label_name: String, variation: StringName, font_size: int) -> Label:
	var label := _label(parent, label_name, variation)
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 10.0
	return label


# --- state ---------------------------------------------------------------------------------------
func _refresh() -> void:
	var valid: bool = _projection["valid"]
	_title.text = "%s · Rank I · Lv.%d" % [_projection["profession_label"], _projection["level"]] \
		if valid else String(_projection["profession_label"])
	_points.text = "Skill points: %d" % _projection["points"]
	_core.text = "" if String(_projection["core"]).is_empty() else "Core passive, always on: %s" % _projection["core"]
	_notice.text = _projection["notice"]
	for branch: Dictionary in _projection["branches"]:
		var spent: int = branch["spent"]
		(_branch_heads[branch["id"]] as Label).text = Model.INVALID_TEXT if spent < 0 else "%d SP spent" % spent
		for skill: Dictionary in branch["skills"]:
			_refresh_card(skill)
	_refresh_detail()
	_refresh_respec()
	_wire_focus()


func _refresh_card(skill: Dictionary) -> void:
	var card: Button = _cards[skill["id"]]
	var selected: bool = skill["id"] == _selected
	card.theme_type_variation = &"SelectedButton" if selected else &"Button"
	var locked: bool = not skill.can_upgrade and skill.rank == 0
	var icon := card.get_node("SkillIcon") as TextureRect
	icon.modulate = Color(0.62, 0.67, 0.75) if locked else Color.WHITE
	var title := card.get_node("Lines/Name") as Label
	title.text = skill["name"]
	title.add_theme_color_override("font_color", VoidTokens.INK_MUTED if locked else VoidTokens.INK)
	card.tooltip_text = "%s\n%s" % [skill.name, skill.effect if not skill.effect.is_empty() else skill.status]
	card.queue_redraw()
	var rank := "Rank %d/%d" % [skill["rank"], skill["max_rank"]]
	if skill["slot_index"] >= 0:
		rank += " · Slot %d" % (skill["slot_index"] + 1)
	elif skill["kind"] != SkillNodeDef.ACTIVE:
		rank += " · %s" % String(skill["kind"]).capitalize()
	(card.get_node("Lines/Rank") as Label).text = rank
	var status: Label = card.get_node("Lines/Status")
	status.text = skill["status"]
	status.add_theme_color_override("font_color",
		VoidTokens.GOLD_BRIGHT if skill["can_upgrade"] else (
			VoidTokens.HP_GOOD if skill.rank == skill.max_rank else VoidTokens.INK_MUTED))


func _refresh_detail() -> void:
	var skill: Dictionary = _skills.get(_selected, {})
	var empty := skill.is_empty()
	_detail_icon.texture = null if empty else Glyphs.texture(_selected)
	_detail_icon.visible = _detail_icon.texture != null
	_detail_name.text = "No skill selected" if empty else String(skill["name"])
	_detail_kind.text = "" if empty else "Rank %d of %d\n%s" % [skill["rank"], skill["max_rank"],
		skill["resource_line"]]
	if not empty and skill["resource_line"] == "Passive" and int(skill["rank"]) > 0:
		_detail_kind.text += " · Learned"
	var effect := "" if empty else String(skill["effect"])
	var lines := effect.split("\n")
	_comparison.text = ""
	for i in lines.size():
		if lines[i].begins_with("Next rank: "):
			_comparison.text = lines[i]
			lines.remove_at(i)
			break
	_comparison.visible = not _comparison.text.is_empty()
	_detail_effect.text = "\n".join(lines)
	_detail_effect.visible = not _detail_effect.text.is_empty()
	_diagram.preview(_selected if not effect.is_empty() else &"", _build_model.get("learned", {}))
	var can: bool = not empty and skill["can_upgrade"]
	var verb := "Learn" if empty or skill["rank"] == 0 else "Rank up"
	_upgrade.text = "%s (%d SP)" % [verb, skill["cost"]] if not empty and skill["cost"] > 0 else verb
	Widgets.set_disabled(_upgrade, not can)
	_upgrade_reason.text = "" if empty else String(skill["reason"])
	_upgrade_reason.visible = not _upgrade_reason.text.is_empty()
	# One line: why Slot 1 is closed, otherwise why Slot 2 is.
	var slot_reason := ""
	for index: int in _slot_buttons.size():
		var action: Dictionary = {"enabled": false, "reason": ""} if empty else skill["slots"][index]
		Widgets.set_disabled(_slot_buttons[index], not action["enabled"])
		if slot_reason.is_empty():
			slot_reason = action["reason"]
	_slot_reason.text = slot_reason
	_slot_reason.visible = not slot_reason.is_empty()
	for index: int in _slot_names.size():
		var row: Dictionary = {} if _projection["loadout"].is_empty() else _projection["loadout"][index]
		var filled: bool = not row.is_empty() and not String(row["name"]).is_empty()
		_slot_icons[index].texture = Glyphs.texture(row["skill_id"]) if filled else null
		_slot_names[index].text = "%d: %s" % [index + 1, row["name"] if filled else "Empty"]
		Widgets.set_disabled(_clear_buttons[index], row.is_empty() or not row["can_clear"])


func _refresh_respec() -> void:
	var respec: Dictionary = _projection["respec"]
	var reason := String(respec["reason"])
	# A profession with nothing live to learn has nothing to refund either.
	var shown: bool = _projection["valid"] and _notice.text.is_empty()
	_confirming = _confirming and shown and reason.is_empty()
	_core_row.visible = not _confirming and not _core.text.is_empty() # The question takes its room.
	_respec_note.visible = shown
	_respec_note.text = String(respec["ask"]) if _confirming else Model.REFUND_NOTE
	_respec.visible = shown and not _confirming
	# A disabled button says why on its face.
	_respec.text = "Refund all · %d gold" % respec["cost"] if reason.is_empty() else String(respec["short"])
	_respec.tooltip_text = reason if not reason.is_empty() else Model.REFUND_NOTE
	Widgets.set_disabled(_respec, not reason.is_empty())
	_respec_confirm.visible = _confirming
	_respec_confirm.text = "Refund for %d gold" % respec["cost"]
	_respec_cancel.visible = _confirming


## Explicit order for Tab and for the d-pad: cards by branch, the detail text when it scrolls,
## the enabled actions, the filled slots, Close.
func _wire_focus() -> void:
	var actions: Array[Control] = []
	if _detail_scroll.focus_mode != Control.FOCUS_NONE:
		actions.append(_detail_scroll)
	for button: Button in [_upgrade] + _slot_buttons + _clear_buttons:
		if not button.disabled:
			actions.append(button)
	for button: Button in [_respec, _respec_confirm, _respec_cancel]:
		if button.visible and not button.disabled:
			actions.append(button)
	var order: Array[Control] = []
	for cards: Array in _grid:
		order.append_array(cards)
	order.append_array(actions)
	order.append(_close)
	for index: int in order.size():
		var control := order[index]
		control.focus_next = control.get_path_to(order[(index + 1) % order.size()])
		control.focus_previous = control.get_path_to(order[(index - 1 + order.size()) % order.size()])
	var card: Control = _cards.get(_selected, _close)
	for column: int in _grid.size():
		for row: int in _grid[column].size():
			var here: Button = _grid[column][row]
			_neighbor(here, SIDE_TOP, _close if row == 0 else _grid[column][row - 1])
			_neighbor(here, SIDE_BOTTOM, here if row == _grid[column].size() - 1 else _grid[column][row + 1])
			_neighbor(here, SIDE_LEFT, here if column == 0 else _grid[column - 1][row])
			var right: Control = here
			if column < _grid.size() - 1:
				right = _grid[column + 1][row]
			elif not actions.is_empty():
				right = actions[0]
			_neighbor(here, SIDE_RIGHT, right)
	for index: int in actions.size():
		var here: Control = actions[index]
		_neighbor(here, SIDE_TOP, _close if index == 0 else actions[index - 1])
		_neighbor(here, SIDE_BOTTOM, here if index == actions.size() - 1 else actions[index + 1])
		_neighbor(here, SIDE_LEFT, card)
		_neighbor(here, SIDE_RIGHT, here)
	_neighbor(_close, SIDE_TOP, _close)
	_neighbor(_close, SIDE_BOTTOM, actions[0] if not actions.is_empty() else card)
	_neighbor(_close, SIDE_LEFT, card)
	_neighbor(_close, SIDE_RIGHT, _close)


func _neighbor(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


# --- commands ------------------------------------------------------------------------------------
func _press_card(skill_id: StringName) -> void:
	select(skill_id)
	for button: Button in [_upgrade] + _slot_buttons + _clear_buttons:
		if not button.disabled:
			button.grab_focus()
			return


## A press during the wait is dropped; the button stays enabled, so nothing flickers.
func _press_upgrade() -> void:
	if int(clock_msec.call()) < _upgrade_wait_until:
		return
	var skill: Dictionary = _skills.get(_selected, {})
	if not skill.is_empty() and skill["can_upgrade"]:
		skill_command.emit(skill["operation"], _selected, -1)


func _press_respec() -> void:
	if not String(_projection["respec"]["reason"]).is_empty():
		return
	_confirming = true
	_confirm_wait_until = int(clock_msec.call()) + UPGRADE_WAIT_MSEC
	_refresh()
	_respec_cancel.grab_focus() # The safe answer.


## V101-D74. A press during the wait is dropped, as for Learn.
func _press_confirm_respec() -> void:
	if not _confirming or int(clock_msec.call()) < _confirm_wait_until:
		return
	_confirming = false # Before the command: a second press finds nothing to confirm.
	skill_command.emit(Transaction.RESPEC, &"", -1)
	if is_inside_tree():
		_end_confirmation()


func _cancel_respec() -> void:
	_confirming = false
	_end_confirmation()


func _end_confirmation() -> void:
	_refresh()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and focused.is_visible_in_tree() and focused.focus_mode != Control.FOCUS_NONE:
		return
	if _respec.visible and not _respec.disabled:
		_respec.grab_focus()
	else:
		_focus_default()


func _press_slot(index: int) -> void:
	var skill: Dictionary = _skills.get(_selected, {})
	if not skill.is_empty() and skill["slots"][index]["enabled"]:
		skill_command.emit(Transaction.SET_SLOT, _selected, index)


func _press_clear(index: int) -> void:
	if not _projection["loadout"].is_empty() and _projection["loadout"][index]["can_clear"]:
		skill_command.emit(Transaction.CLEAR_SLOT, &"", index)
