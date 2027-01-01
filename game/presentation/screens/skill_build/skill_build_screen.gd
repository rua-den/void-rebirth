extends Control
## Rank I skill tree. Learn and respec use the projected build; the loadout draft stays
## here until Apply requests one ordered save. The owner synchronizes the stored build and
## reports the save result. Focus stays inside the overlay.

signal skill_command(operation: StringName, skill_id: StringName, slot: int)
signal loadout_apply(ordered_slots: Array, expected_revision: int)
signal navigation_requested(target: StringName)
signal closed

const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const Transaction = preload("res://game/application/skills/skill_loadout_transaction.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Diagram = preload("res://game/presentation/screens/skill_tree/skill_diagram.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const Theme_ = preload("res://assets/ui/theme/void_theme.tres")
const LOCK_ICON = preload("res://assets/ui/icons/icon_lock.svg")

const LAYER_NAME: String = "SkillBuildLayer"
const DETAIL_WIDTH: float = 400.0
const SLOT_ICON_SIZE: float = 34.0
## Screens this tall (the 1920x1080 design size) get the large tree; shorter ones the compact one.
const TALL_HEIGHT: float = 900.0
## Tree metrics as [compact, tall].
const CARD_HEIGHT: Array = [96.0, 150.0]
const CARD_ICON_SIZE: Array = [72.0, 96.0]
const DETAIL_ICON_SIZE: Array = [36.0, 56.0]
const NAME_FONT: Array = [16, 20]
const LINE_FONT: Array = [15, 17]
const GATE_WIDTH: Array = [76.0, 112.0]
## Space between the columns; the capstone connector runs through it.
const GUTTER: Array = [12, 20]
## A wider tree leaves the side pane at DETAIL_WIDTH on a short screen.
const TREE_STRETCH: Array = [3.0, 1.8]
const CARD_PAD: float = 12.0
const AUTO_ORDER_HINTS: Dictionary = {
	2: "Auto-cast order: slot 1, slot 2, weapon skill.",
	3: "Auto-cast order: slot 1, slot 2, slot 3, weapon skill.",
	4: "Auto-cast order: slot 1, slot 2, slot 3, slot 4, weapon skill.",
}
## The detail text takes what the fixed blocks leave, never less than this, and scrolls beyond.
const TEXT_MIN_HEIGHT: float = 56.0
const SCROLL_STEP: int = 48
const ACTION_HEIGHT: float = 44.0
const COMPACT_ACTION_HEIGHT: float = 38.0
const CLEAR_HEIGHT: float = 36.0
const COMPACT_SLOT_HEIGHT: float = 30.0
const COMPACT_TEXT_HEIGHT: float = 40.0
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
var _columns: VBoxContainer
var _cards: Dictionary = {} # skill id -> Button
var _grid: Array = [] # branch columns of card buttons
var _branch_heads: Dictionary = {}
var _gate_cells: Array[Dictionary] = [] # one per tier row
var _tier_rows: Array[HBoxContainer] = []
var _card_styles: Dictionary = {} # "<state>" and "<state>_selected" -> StyleBoxFlat
var _branch_panel: PanelContainer
var _equip_row: HBoxContainer
var _equip_buttons: Array[Button] = []
## An Apply that came from an Equip button, not from the loadout draft.
var _quick := false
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
var _slot_lines: Array[Control] = []
## Teasers for the slots the rank does not have yet, in the order of slots 3 and 4.
var _locked_slots: Array[Control] = []
## Class slots of the shown rank (V101-D97).
var _slot_count := 2
var _loadout_pane: VBoxContainer
var _loadout_hint: Label
var _edit_status: Label
var _weapon_caption: Label
var _weapon_name: Label
var _weapon_icon: TextureRect
var _edit_loadout: Button
var _apply_loadout: Button
var _cancel_loadout: Button
var _navigation: Array[Button] = []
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
var _editing: bool = false
var _applying: bool = false
var _edit_revision: int
var _draft_generation: int = 0
var _draft: Array = []
var _picked: StringName = &""
var _dragged: StringName = &""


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
	_build_card_styles()
	_build_frame()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	resized.connect(_size_tree)
	show_build(_build_model)
	_focus_default.call_deferred()


## Replaces what is shown with the next read model. Focus and selection are kept.
func show_build(skill_build: Dictionary) -> void:
	var revision := int(skill_build.get("revision", 0))
	var changed := revision != int(_build_model.get("revision", 0))
	var changed_character: bool = skill_build.get("character_id") != _build_model.get("character_id") \
		or skill_build.get("profession") != _build_model.get("profession")
	var stale := _editing and not _applying and changed and not changed_character
	if changed or changed_character:
		_confirming = false
		_reset_draft()
	_build_model = skill_build.duplicate(true)
	if revision != _notice_revision or changed_character:
		_notice_text = ""
	if stale:
		show_notice("The saved build changed. Edit again to update the loadout.")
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


## Call with the outcome of the Apply request. A refusal at the same revision leaves the
## draft available for retry or Cancel. A newer build has already invalidated the draft.
func finish_loadout_apply(accepted: bool) -> void:
	if not _applying:
		return
	_applying = false
	var quick := _quick
	_quick = false
	if accepted:
		_reset_draft()
	_refresh()
	if quick:
		_focus_default()
	else:
		_restore_action_focus()


## A line for the owner to say why a command was refused. It stays until `show_build` carries
## another revision, or until an empty text. Nothing else changes and focus does not move.
func show_notice(text: String) -> void:
	_notice_text = text
	_notice_revision = int(_build_model.get("revision", 0))
	if is_node_ready():
		_command_notice.text = text
		if not _projection.is_empty():
			_sync_notice()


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



func _request_close() -> void:
	if _editing:
		_cancel_edit()
	elif not _applying:
		close()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _editing:
		_cancel_edit()
		return
	if _confirming:
		_cancel_respec()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and (focused == _detail_scroll or focused == _upgrade or focused == _respec or focused == _edit_loadout
			or focused in _equip_row.get_children()) and _cards.has(_selected):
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


# Keep label, button and tooltip sources in English. Godot auto-translates them once,
# including when the locale changes. Translating a fragment first can corrupt Vietnamese
# (e.g. Chiến → Khíến when Chi is translated as the Monk resource).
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
	header.add_child(_widgets.styled_label("VOID REBIRTH", &"HeadingLabel"))
	for entry: Array in [["Bag", &"pack"], ["Shared Stash", &"stash"]]:
		var tab := _widgets._button(entry[0], _navigate.bind(entry[1]))
		tab.name = "SkillTab_%s" % entry[1]
		header.add_child(tab)
		_navigation.append(tab)
	var skill_tab := _widgets.chip("Skills", &"ChipGold")
	header.add_child(skill_tab)
	var header_space := Control.new()
	header_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_space)
	var chip := _widgets.chip("", &"ChipGold")
	chip.name = "PointsChip"
	_points = chip.get_child(0)
	_points.add_theme_font_size_override("font_size", 20)
	header.add_child(chip)
	_close = _widgets._button("CLOSE  Esc", _request_close)
	_close.name = "CloseSkillBuild"
	header.add_child(_close)
	root.add_child(HSeparator.new())
	root.add_child(_build_notes())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	_branch_panel = _panel("SkillTreePane")
	_branch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_branch_panel)
	var tree := VBoxContainer.new()
	tree.add_theme_constant_override("separation", 6)
	_branch_panel.add_child(tree)
	var tree_heading := HBoxContainer.new()
	tree_heading.add_theme_constant_override("separation", 12)
	tree.add_child(tree_heading)
	tree_heading.add_child(_build_legend())
	_title = _label(tree_heading, "Subject", &"BodyLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_columns = VBoxContainer.new()
	_columns.name = "Branches"
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.draw.connect(_draw_tree)
	tree.add_child(_columns)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = DETAIL_WIDTH
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)
	side.add_child(_build_loadout())
	var detail := _build_detail()
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(detail)


## Core passive, the unavailable-profession notice and the refund controls share one line.
func _build_notes() -> Control:
	var row := HBoxContainer.new()
	row.name = "Notes"
	row.custom_minimum_size.y = 48.0
	row.add_theme_constant_override("separation", 16)
	_core_row = HBoxContainer.new()
	_core_row.add_theme_constant_override("separation", 8)
	row.add_child(_core_row)
	_core_icon = _skill_icon("CoreIcon", SLOT_ICON_SIZE)
	_core_row.add_child(_core_icon)
	_core = _label(_core_row, "CorePassive", &"MutedLabel")
	_core.add_theme_font_size_override("font_size", 18)
	_notice = _label(row, "Notice", &"BodyLabel")
	_command_notice = _wrapped(row, "CommandNotice", &"BodyLabel", 15)
	_command_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_command_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_command_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_command_notice.add_theme_color_override("font_color", VoidTokens.DANGER)
	_respec_note = _wrapped(row, "RefundNote", &"BodyLabel", 17)
	_respec_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_respec_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_respec_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_respec = _respec_button(row, "Respec", "", _press_respec)
	var off := _box(Color(VoidTokens.PANEL_EDGE, 0.55), 1, Color(0, 0, 0, 0))
	off.content_margin_left = 14
	off.content_margin_right = 14
	_respec.add_theme_stylebox_override("disabled", off)
	_respec.add_theme_color_override("font_disabled_color", VoidTokens.INK_DISABLED)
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


func _panel(panel_name: String) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = panel_name
	var surface := StyleBoxFlat.new()
	surface.bg_color = VoidTokens.PANEL
	surface.border_color = VoidTokens.PANEL_EDGE
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(VoidTokens.RADIUS_PANEL)
	surface.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", surface)
	return frame


func _build_detail() -> Control:
	var frame := _panel("DetailPane")
	var pane := VBoxContainer.new()
	pane.add_theme_constant_override("separation", 4)
	frame.add_child(pane)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	pane.add_child(heading)
	_detail_icon = _skill_icon("DetailIcon", DETAIL_ICON_SIZE[1])
	heading.add_child(_detail_icon)
	_detail_name = _label(heading, "SkillName", &"HeadingLabel")
	pane.add_child(_build_detail_text())
	_equip_row = HBoxContainer.new()
	_equip_row.name = "EquipRow"
	_equip_row.add_theme_constant_override("separation", 4)
	pane.add_child(_equip_row)
	for index: int in RankRules.class_slots(RankRules.RANK_3):
		var equip := _widgets._button("", _press_equip.bind(index))
		equip.name = "EquipSlot%d" % (index + 1)
		equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		equip.add_theme_font_size_override("font_size", 16)
		_equip_row.add_child(equip)
		_equip_buttons.append(equip)
	_upgrade = _widgets._button("", _press_upgrade, true)
	_upgrade.name = "Upgrade"
	_upgrade.add_theme_font_size_override("font_size", 20)
	_upgrade.custom_minimum_size.y = ACTION_HEIGHT
	pane.add_child(_upgrade)
	_upgrade_reason = _wrapped(pane, "UpgradeReason", &"BodyLabel", 17)
	_upgrade_reason.add_theme_color_override("font_color", VoidTokens.DANGER)
	return frame


func _build_loadout() -> PanelContainer:
	var frame := _panel("LoadoutPane")
	var pane := VBoxContainer.new()
	_loadout_pane = pane
	frame.add_child(pane)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	pane.add_child(heading)
	var title := _label(heading, "LoadoutHeading", &"HeadingLabel")
	title.text = "Skill Loadout"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_status = _label(heading, "EditStatus", &"MutedLabel")
	_edit_status.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	_loadout_hint = _wrapped(pane, "LoadoutHint", &"MutedLabel", 15)
	_loadout_hint.custom_minimum_size.y = 32.0
	for index: int in RankRules.class_slots(RankRules.RANK_3):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		pane.add_child(line)
		_slot_lines.append(line)
		var button := _widgets._button("", _press_slot.bind(index))
		button.name = "SetSlot%d" % (index + 1)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = CLEAR_HEIGHT
		button.set_drag_forwarding(_drag_slot.bind(index), _can_drop_skill.bind(index), _drop_skill.bind(index))
		line.add_child(button)
		_slot_buttons.append(button)
		var content := HBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 8)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		button.add_child(content)
		var icon := _skill_icon("LoadoutIcon%d" % (index + 1), 28.0)
		content.add_child(icon)
		_slot_icons.append(icon)
		var slot_name := _label(content, "Loadout%d" % (index + 1), &"BodyLabel")
		slot_name.add_theme_font_size_override("font_size", 17)
		slot_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slot_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slot_names.append(slot_name)
		var clear := _widgets._button("Clear", _press_clear.bind(index))
		clear.name = "ClearSlot%d" % (index + 1)
		clear.custom_minimum_size.y = CLEAR_HEIGHT
		line.add_child(clear)
		_clear_buttons.append(clear)
	var future := HBoxContainer.new()
	future.add_theme_constant_override("separation", 6)
	pane.add_child(future)
	_locked_slot(future, "Slot 3 · Rank II")
	_locked_slot(future, "Slot 4 · Rank III")
	_locked_slots.assign(future.get_children())
	pane.add_child(HSeparator.new())
	var weapon := HBoxContainer.new()
	weapon.add_theme_constant_override("separation", 8)
	pane.add_child(weapon)
	_weapon_icon = _skill_icon("WeaponIcon", SLOT_ICON_SIZE)
	weapon.add_child(_weapon_icon)
	var weapon_text := VBoxContainer.new()
	weapon_text.add_theme_constant_override("separation", 0)
	weapon.add_child(weapon_text)
	_weapon_caption = _label(weapon_text, "WeaponCaption", &"MutedLabel")
	_weapon_caption.add_theme_font_size_override("font_size", 14)
	_weapon_name = _label(weapon_text, "WeaponActive", &"BodyLabel")
	_weapon_name.add_theme_font_size_override("font_size", 17)
	_weapon_name.mouse_filter = Control.MOUSE_FILTER_PASS
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	pane.add_child(actions)
	var automatic := _wrapped(actions, "AutomaticPassives", &"MutedLabel", 14)
	automatic.text = "Learned passives apply automatically."
	automatic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	automatic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_edit_loadout = _widgets._button("Edit", _begin_edit, true)
	_edit_loadout.name = "EditLoadout"
	_cancel_loadout = _widgets._button("Cancel", _cancel_edit)
	_cancel_loadout.name = "CancelLoadout"
	_apply_loadout = _widgets._button("Apply", _apply_edit, true)
	_apply_loadout.name = "ApplyLoadout"
	for button: Button in [_edit_loadout, _cancel_loadout, _apply_loadout]:
		button.custom_minimum_size.y = CLEAR_HEIGHT
		button.add_theme_font_size_override("font_size", 17)
		actions.add_child(button)
	return frame


func _locked_slot(parent: HBoxContainer, caption: String) -> void:
	var content := HBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.tooltip_text = "Locked"
	parent.add_child(content)
	var icon := _skill_icon("LockIcon", 14.0)
	icon.texture = LOCK_ICON
	icon.modulate = VoidTokens.INK_MUTED
	content.add_child(icon)
	var text := _label(content, "LockedSlot", &"MutedLabel")
	text.text = caption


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


## A branch head row, then one row per tier: its gate and one node per branch.
func _build_columns() -> void:
	for child: Node in _columns.get_children():
		child.free()
	_cards.clear()
	_grid.clear()
	_branch_heads.clear()
	_gate_cells.clear()
	_tier_rows.clear()
	var tree := V101SkillCatalog.for_class(_projection["profession"])
	_core_icon.texture = null if tree.is_empty() else Glyphs.texture(tree[0].skill_id)
	_core_icon.visible = _core_icon.texture != null
	if _projection["branches"].is_empty():
		return
	var head := _tree_row("BranchHeads")
	var caption := _label(head, "GateHeading", &"MutedLabel")
	caption.text = "Requires"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for branch: Dictionary in _projection["branches"]:
		var column := VBoxContainer.new()
		column.name = "Branch_%s" % branch["id"]
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 2)
		head.add_child(column)
		_widgets.section_header(column, "%s  ·  %s" % [String(branch["name"]).to_upper(), branch["family_name"]])
		_branch_heads[branch["id"]] = _label(column, "BranchSpent", &"MutedLabel")
		_grid.append([])
	var gates: Array = _projection["gates"]
	for index: int in gates.size():
		var row := _tree_row("Tier_%d" % (index + 1))
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_tier_rows.append(row)
		_gate_cells.append(_gate_cell(row, index + 1))
		for column: int in _projection["branches"].size():
			var skill: Dictionary = _projection["branches"][column]["skills"][index]
			var card := _card(skill["id"])
			row.add_child(card)
			_grid[column].append(card)
	_size_tree()


func _tree_row(row_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = row_name
	_columns.add_child(row)
	return row


func _gate_cell(row: HBoxContainer, tier: int) -> Dictionary:
	var cell := VBoxContainer.new()
	cell.name = "Gate_%d" % tier
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_theme_constant_override("separation", 4)
	row.add_child(cell)
	var chip := PanelContainer.new()
	chip.name = "GateChip_%d" % tier
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(chip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 3)
	chip.add_child(line)
	var lock := _skill_icon("GateLock_%d" % tier, 14.0)
	lock.texture = LOCK_ICON
	lock.modulate = VoidTokens.DANGER
	line.add_child(lock)
	var level := _label(line, "GateLevel_%d" % tier, &"BodyLabel")
	var points := _label(cell, "GatePoints_%d" % tier, &"MutedLabel")
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return {"cell": cell, "chip": chip, "lock": lock, "level": level, "points": points}


func _card(skill_id: StringName) -> Button:
	var card := _widgets._button("", _press_card.bind(skill_id))
	card.name = "Card_%s" % skill_id
	card.theme_type_variation = &"Button"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.focus_entered.connect(select.bind(skill_id))
	card.set_drag_forwarding(_drag_card.bind(skill_id), Callable(), Callable())
	card.add_theme_stylebox_override("focus", _card_styles["focus"])
	var icon := _skill_icon("SkillIcon", CARD_ICON_SIZE[0])
	icon.texture = Glyphs.texture(skill_id)
	card.add_child(icon)
	icon.visible = icon.texture != null
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_right = -CARD_PAD
	card.add_child(lines)
	_wrapped(lines, "Name", &"BodyLabel", NAME_FONT[0])
	_wrapped(lines, "Rank", &"MutedLabel", LINE_FONT[0])
	var pips := Control.new()
	pips.name = "Pips"
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.custom_minimum_size.y = 10.0
	pips.draw.connect(_draw_pips.bind(pips, skill_id))
	lines.add_child(pips)
	_wrapped(lines, "Status", &"MutedLabel", LINE_FONT[0])
	# Above the icon, so the state marks are never painted over.
	var marks := Control.new()
	marks.name = "Marks"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.draw.connect(_draw_marks.bind(marks, skill_id))
	card.add_child(marks)
	card.resized.connect(_fit_card.bind(card))
	card.item_rect_changed.connect(_columns.queue_redraw)
	_cards[skill_id] = card
	return card


func _size_tree() -> void:
	var tall := 1 if size.y >= TALL_HEIGHT else 0
	_branch_panel.size_flags_stretch_ratio = TREE_STRETCH[tall]
	_columns.add_theme_constant_override("separation", 6 if tall == 1 else 4)
	for row: Node in _columns.get_children():
		(row as HBoxContainer).add_theme_constant_override("separation", GUTTER[tall])
		(row.get_child(0) as Control).custom_minimum_size.x = GATE_WIDTH[tall]
	for gate: Dictionary in _gate_cells:
		(gate["level"] as Label).add_theme_font_size_override("font_size", NAME_FONT[tall] - 1)
		(gate["points"] as Label).add_theme_font_size_override("font_size", LINE_FONT[tall] - 1)
	for id: StringName in _cards:
		var card: Button = _cards[id]
		card.custom_minimum_size.y = CARD_HEIGHT[tall]
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER if tall == 1 else Control.SIZE_EXPAND_FILL
		(card.get_node("Lines/Name") as Label).add_theme_font_size_override("font_size", NAME_FONT[tall])
		for line: String in ["Lines/Rank", "Lines/Status"]:
			(card.get_node(line) as Label).add_theme_font_size_override("font_size", LINE_FONT[tall])
		_fit_card(card)


## Full names and gates stay in the tooltip and detail pane.
func _fit_card(card: Button) -> void:
	var icon := card.get_node("SkillIcon") as TextureRect
	var extent: float = CARD_ICON_SIZE[1 if size.y >= TALL_HEIGHT else 0]
	icon.custom_minimum_size = Vector2.ONE * extent
	icon.size = Vector2.ONE * extent
	icon.position = Vector2(CARD_PAD, (card.size.y - extent) * 0.5)
	(card.get_node("Lines") as Control).offset_left = CARD_PAD + extent + CARD_PAD * 0.75
	(card.get_node("Marks") as Control).queue_redraw()


func _box(border: Color, width: int, fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	return box


## The border says the state; selection only lightens the fill.
func _build_card_styles() -> void:
	for row: Array in [["learnable", VoidTokens.GOLD_BRIGHT, 3, Color("2b2618")],
			["learned", VoidTokens.HP_GOOD, 3, Color("162620")],
			["locked", VoidTokens.PANEL_EDGE, 1, Color("10151d")]]:
		_card_styles[row[0]] = _box(row[1], row[2], row[3])
		_card_styles[row[0] + "_selected"] = _box(row[1], row[2], (row[3] as Color).lightened(0.12))
	var ring := _box(Color(VoidTokens.INK, 0.85), 2, Color(0, 0, 0, 0))
	ring.draw_center = false
	ring.set_expand_margin_all(5)
	_card_styles["focus"] = ring


## Tier bands, then the only connectors: a capstone to the active it upgrades. Solid once that
## active is learned, dashed until then.
func _draw_tree() -> void:
	for index: int in _tier_rows.size():
		var row := _tier_rows[index]
		if index % 2 == 0:
			_columns.draw_rect(Rect2(0, row.position.y, _columns.size.x, row.size.y), Color(1, 1, 1, 0.03))
		_columns.draw_line(Vector2(0, row.position.y), Vector2(_columns.size.x, row.position.y),
			Color(1, 1, 1, 0.08), 1.0)
	var gutter: float = GUTTER[1 if size.y >= TALL_HEIGHT else 0]
	var origin := _columns.global_position
	for id: StringName in _cards:
		var target: StringName = _skills.get(id, {}).get("target_id", &"")
		if target == &"" or not _cards.has(target):
			continue
		var from: Button = _cards[target]
		var to: Button = _cards[id]
		var start := from.global_position - origin + Vector2(0, from.size.y * 0.5)
		var end := to.global_position - origin + Vector2(0, to.size.y * 0.5)
		var rail := minf(start.x, end.x) - gutter * 0.5
		var points := PackedVector2Array([start, Vector2(rail, start.y), Vector2(rail, end.y), end])
		var met: bool = _skills[id]["target_met"]
		var color := VoidTokens.HP_GOOD if met else VoidTokens.INK_MUTED
		if met:
			_columns.draw_polyline(points, color, 3.0)
		else:
			for step: int in points.size() - 1:
				_columns.draw_dashed_line(points[step], points[step + 1], color, 3.0, 7.0)
		var head := gutter * 0.5
		_columns.draw_colored_polygon(PackedVector2Array([end + Vector2(2, 0), end + Vector2(-head, -head * 0.7),
			end + Vector2(-head, head * 0.7)]), color)


## The state marks a node carries: `locked`, `equipped`, `learnable`, `raise`.
func marks_of(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var skill: Dictionary = _skills.get(id, {})
	if skill.is_empty():
		return out
	if skill["state"] == &"locked":
		out.append(&"locked")
	if _shown_slots().has(String(id)):
		out.append(&"equipped")
	if skill["state"] == &"learnable":
		out.append(&"learnable")
	elif skill["state"] == &"learned" and skill["can_upgrade"]:
		out.append(&"raise")
	return out


func _draw_marks(marks: Control, id: StringName) -> void:
	if not _skills.has(id):
		return
	var icon := marks.get_parent().get_node("SkillIcon") as TextureRect
	var area := Rect2(icon.position, icon.size)
	var radius := area.size.x * 0.17
	var corner := Vector2(area.end.x - radius * 0.35, area.position.y + radius * 0.35)
	for kind: StringName in marks_of(id):
		match kind:
			&"locked": _draw_mark(marks, kind, area.get_center(), radius * 1.35)
			&"equipped": _draw_mark(marks, kind, area.position + Vector2.ONE * radius * 0.35, radius,
				_shown_slots().find(String(id)) + 1)
			_: _draw_mark(marks, kind, corner, radius)
	if _selected == id or _picked == id:
		marks.draw_rect(Rect2(marks.size.x - 7, 10, 4, marks.size.y - 20), VoidTokens.INK)


## One shape per state, so a greyscale picture still tells them apart. The legend uses the same.
func _draw_mark(canvas: Control, kind: StringName, at: Vector2, radius: float, number: int = 0) -> void:
	var dark := VoidTokens.STONE_DEEP
	match kind:
		&"learnable": # A filled disc with a plus.
			canvas.draw_circle(at, radius + 1.5, dark)
			canvas.draw_circle(at, radius, VoidTokens.GOLD_BRIGHT)
			canvas.draw_rect(Rect2(at - Vector2(radius * 0.6, radius * 0.16), Vector2(radius * 1.2, radius * 0.32)), dark)
			canvas.draw_rect(Rect2(at - Vector2(radius * 0.16, radius * 0.6), Vector2(radius * 0.32, radius * 1.2)), dark)
		&"raise": # A dark disc with a chevron: learned and can go higher.
			canvas.draw_circle(at, radius + 1.5, VoidTokens.GOLD_BRIGHT)
			canvas.draw_circle(at, radius, dark)
			canvas.draw_polyline(PackedVector2Array([at + Vector2(-radius, radius) * 0.5, at + Vector2(0, -radius * 0.45),
				at + Vector2(radius, radius) * 0.5]), VoidTokens.GOLD_BRIGHT, maxf(2.0, radius * 0.28))
		&"equipped": # A square with the slot number.
			var plate := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
			canvas.draw_rect(plate.grow(1.5), dark)
			canvas.draw_rect(plate, VoidTokens.INK)
			var font := canvas.get_theme_default_font()
			var points := int(radius * 1.6)
			canvas.draw_string(font, Vector2(plate.position.x, at.y + points * 0.36), str(number),
				HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, points, dark)
		&"learned": # Filled rank pips.
			for step: int in 3:
				canvas.draw_rect(Rect2(at.x - radius + step * radius * 0.72, at.y - radius * 0.35,
					radius * 0.56, radius * 0.7), VoidTokens.HP_GOOD)
		&"locked": # A lock on a dark disc, over a dimmed icon.
			canvas.draw_circle(at, radius, Color(dark, 0.9))
			canvas.draw_arc(at, radius, 0.0, TAU, 32, VoidTokens.INK_MUTED, 1.5, true)
			canvas.draw_texture_rect(LOCK_ICON, Rect2(at - Vector2.ONE * radius * 0.7, Vector2.ONE * radius * 1.4),
				false, VoidTokens.INK)


func _draw_pips(pips: Control, id: StringName) -> void:
	if not _skills.has(id):
		return
	var skill: Dictionary = _skills[id]
	var width := minf(16.0, (pips.size.x - 4.0 * 3.0) / 5.0)
	for step: int in skill["max_rank"]:
		# Solid blocks: a 1 px outline loses edges when a 1280x720 window scales the canvas down.
		pips.draw_rect(Rect2(step * (width + 3.0), 1.0, width, 8.0),
			VoidTokens.HP_GOOD if step < skill["rank"] else Color(VoidTokens.INK_DISABLED, 0.45))


func _build_legend() -> Control:
	var legend := HBoxContainer.new()
	legend.name = "Legend"
	legend.add_theme_constant_override("separation", 10)
	for row: Array in [[&"learnable", "Can learn"], [&"raise", "Can raise"], [&"learned", "Learned"],
			[&"equipped", "In a slot"], [&"locked", "Locked"]]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		legend.add_child(item)
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(20, 20)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(func() -> void: _draw_mark(mark, row[0], mark.size * 0.5, 8.0, 1))
		item.add_child(mark)
		var label := _label(item, "Legend_%s" % row[0], &"MutedLabel")
		label.text = row[1]
	return legend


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
	_title.text = "%s · %s · Lv.%d" % [_projection["profession_label"], _projection["rank_label"], _projection["level"]] \
		if valid else String(_projection["profession_label"])
	_points.text = "Skill points: %d" % _projection["points"]
	_core.text = "" if String(_projection["core"]).is_empty() else "Core passive, always on: %s" % _projection["core"]
	_notice.text = _projection["notice"]
	for branch: Dictionary in _projection["branches"]:
		var spent: int = branch["spent"]
		(_branch_heads[branch["id"]] as Label).text = Model.INVALID_TEXT if spent < 0 else "%d SP spent" % spent
		for skill: Dictionary in branch["skills"]:
			_refresh_card(skill)
	_refresh_gates()
	_columns.queue_redraw()
	_refresh_detail()
	_refresh_respec()
	_refresh_loadout()
	_wire_focus()


func _refresh_card(skill: Dictionary) -> void:
	var card: Button = _cards[skill["id"]]
	var state: StringName = skill["state"]
	var style: StyleBox = _card_styles["%s%s" % [state, "_selected" if skill["id"] == _selected else ""]]
	for slot_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		card.add_theme_stylebox_override(slot_name, style)
	var locked := state == &"locked"
	var icon := card.get_node("SkillIcon") as TextureRect
	icon.modulate = Color(1, 1, 1, 0.4) if locked else Color.WHITE
	var title := card.get_node("Lines/Name") as Label
	title.text = skill["name"]
	title.add_theme_color_override("font_color", VoidTokens.INK_MUTED if locked else VoidTokens.INK)
	card.tooltip_text = "%s\n%s" % [skill.name, skill.effect if not skill.effect.is_empty() else skill.status]
	var learned := state == &"learned"
	var rank := card.get_node("Lines/Rank") as Label
	rank.visible = learned
	rank.text = "Rank %d/%d" % [skill["rank"], skill["max_rank"]]
	var pips := card.get_node("Lines/Pips") as Control
	pips.visible = learned
	pips.queue_redraw()
	var status: Label = card.get_node("Lines/Status")
	status.text = "" if learned else (String(skill["status"]) if state == &"learnable" else String(skill["note"]))
	status.visible = not status.text.is_empty()
	status.add_theme_color_override("font_color",
		VoidTokens.GOLD_BRIGHT if state == &"learnable" else VoidTokens.INK_MUTED)
	(card.get_node("Marks") as Control).queue_redraw()


## V101-D117: an unmet level is boxed, locked and coloured, not only coloured.
func _refresh_gates() -> void:
	var gates: Array = _projection["gates"]
	for index: int in mini(gates.size(), _gate_cells.size()):
		var gate: Dictionary = gates[index]
		var cell: Dictionary = _gate_cells[index]
		var unmet: bool = _projection["level"] < gate["level"]
		var box := _box(VoidTokens.DANGER, 2 if unmet else 0, Color(0, 0, 0, 0))
		box.content_margin_left = 5
		box.content_margin_right = 5
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		(cell["chip"] as PanelContainer).add_theme_stylebox_override("panel", box)
		(cell["lock"] as TextureRect).visible = unmet
		var level := cell["level"] as Label
		level.text = "Lv.%d" % gate["level"]
		level.add_theme_color_override("font_color", VoidTokens.DANGER if unmet else VoidTokens.INK)
		var points := cell["points"] as Label
		points.visible = gate["points"] > 0
		points.text = "%d points" % gate["points"]
		(cell["cell"] as Control).tooltip_text = "" if gate["points"] == 0 \
			else "Needs %d SP spent in this branch" % gate["points"]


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
	var next := ""
	for i in lines.size():
		if lines[i].begins_with("Next rank: "):
			next = lines[i]
			lines.remove_at(i)
			break
	# The next rank is always said (V101-D117): before learning it is the whole first line.
	var unlearned: bool = not effect.is_empty() and skill["rank"] == 0
	if unlearned:
		next = "Next rank: %s" % lines[0].trim_prefix("Rank 1: ")
		lines.remove_at(0)
	elif next.is_empty() and not effect.is_empty() and skill["rank"] >= skill["max_rank"]:
		next = "Max rank reached"
	_comparison.text = next
	_comparison.visible = not next.is_empty()
	_detail_effect.text = "\n".join(lines)
	_detail_effect.visible = not _detail_effect.text.is_empty()
	# Current before next; without a current value the next rank leads.
	_comparison.get_parent().move_child(_comparison, 1 if unlearned else 2)
	# V101-D117: a skill without an area gets no preview box.
	_diagram.preview(_selected if not effect.is_empty() and Diagram.has_area(_selected) else &"",
		_build_model.get("learned", {}))
	var can: bool = not empty and skill["can_upgrade"]
	var verb := "Learn" if empty or skill["rank"] == 0 else "Rank up"
	_upgrade.text = "%s (%d SP)" % [verb, skill["cost"]] if not empty and skill["cost"] > 0 else verb
	Widgets.set_disabled(_upgrade, not can or _editing or _applying)
	_upgrade_reason.text = "" if empty else String(skill["reason"])
	_upgrade_reason.visible = not _upgrade_reason.text.is_empty()


## V101-D117: one button per unlocked class slot for a learned active. Each press is one Apply
## of the saved loadout with that change, under the same slot rule as the draft.
func _refresh_equip() -> void:
	var tall := size.y >= TALL_HEIGHT
	var shown: bool = not _editing and bool(_skills.get(_selected, {}).get("can_slot", false))
	var loadout: Array = _projection["loadout"]
	var at := loadout.find(String(_selected))
	var short := _slot_count > 2 and not tall
	_equip_row.visible = shown
	for index: int in _equip_buttons.size():
		var button := _equip_buttons[index]
		button.visible = shown and index < _slot_count
		button.custom_minimum_size.y = ACTION_HEIGHT if tall else COMPACT_ACTION_HEIGHT
		var here := at == index
		button.text = ("In %d" if short else "In slot %d") % (index + 1) if here \
			else ("Equip %d" if short else "Equip slot %d") % (index + 1)
		var fits := _fits(loadout, _selected, index)
		var tip := ""
		if here or (not fits and at >= 0 and index == loadout.size()):
			tip = "Already in Slot %d" % (at + 1)
		elif not fits:
			tip = "Fill Slot %d first" % (loadout.size() + 1)
		elif index < loadout.size():
			tip = ("Swaps with %s" if at >= 0 else "Replaces %s") % Model.skill_name(StringName(loadout[index]))
		button.tooltip_text = tip
		button.theme_type_variation = &"PrimaryButton" if at < 0 and index == loadout.size() else &"Button"
		var off: bool = not fits or _applying or _confirming or not _projection["valid"]
		Widgets.set_disabled(button, off)
		# The slot the skill is already in stays green: it is a state, not a refusal.
		if here:
			button.add_theme_stylebox_override("disabled", _card_styles["learned"])
			button.add_theme_color_override("font_disabled_color", VoidTokens.HP_GOOD)
		else:
			button.remove_theme_stylebox_override("disabled")
			button.remove_theme_color_override("font_disabled_color")


func _refresh_loadout() -> void:
	var slots := _shown_slots()
	var source := _dragged if _dragged != &"" else _picked
	var level: int = _projection["level"]
	_slot_count = clampi(_projection["slot_count"], 2, _slot_buttons.size())
	for index: int in _locked_slots.size():
		_locked_slots[index].visible = index + 2 >= _slot_count
	_locked_slots[0].get_parent().visible = _slot_count < _slot_buttons.size()
	# Three or four rows must still leave the screen inside 1280x720.
	var tall := size.y >= TALL_HEIGHT
	var compact := _slot_count > 2 or not tall
	_detail_icon.custom_minimum_size = Vector2.ONE * float(DETAIL_ICON_SIZE[1 if tall else 0])
	_upgrade.custom_minimum_size.y = ACTION_HEIGHT if tall else COMPACT_ACTION_HEIGHT
	_loadout_pane.add_theme_constant_override("separation", 2 if compact else 5)
	_detail_scroll.custom_minimum_size.y = COMPACT_TEXT_HEIGHT if compact else TEXT_MIN_HEIGHT
	for index: int in _slot_buttons.size():
		for button: Button in [_slot_buttons[index], _clear_buttons[index]]:
			button.custom_minimum_size.y = COMPACT_SLOT_HEIGHT if compact else CLEAR_HEIGHT
		_slot_icons[index].custom_minimum_size = Vector2.ONE * (22.0 if compact else 28.0)
	_loadout_hint.custom_minimum_size.y = 0.0 if compact else 32.0
	_edit_status.text = "Editing" if _editing else ""
	if _editing:
		_loadout_hint.text = "Drag or select a learned active, then choose a slot."
	elif level == AttributeAllocation.BASE_CAP:
		_loadout_hint.text = "Lv.30 → 31 · Learn your first active at Lv.31 for 1 SP."
	else:
		_loadout_hint.text = AUTO_ORDER_HINTS[_slot_count]
	for index: int in _slot_buttons.size():
		var id := StringName(slots[index]) if index < slots.size() else &""
		var name_text: String = "Empty" if id == &"" else Model.skill_name(id)
		var button := _slot_buttons[index]
		var shown := index < _slot_count
		_slot_lines[index].visible = shown
		button.visible = shown # Focus wiring reads the button's own flag.
		var valid := _valid_target(source, index)
		var chosen := id != &"" and id == source
		_slot_icons[index].texture = null if id == &"" else Glyphs.texture(id)
		_slot_names[index].text = "%d: %s" % [index + 1, name_text]
		button.accessibility_name = "Slot %d · %s" % [index + 1, name_text]
		button.theme_type_variation = &"SelectedButton" if valid or chosen else &"Button"
		Widgets.set_disabled(button, not _editing or _applying or not (valid or chosen or (source == &"" and id != &"")))
		_clear_buttons[index].visible = _editing and shown
		_clear_buttons[index].tooltip_text = _clear_tip(index)
		Widgets.set_disabled(_clear_buttons[index], not _editing or _applying or id == &"")
	_edit_loadout.visible = not _editing
	Widgets.set_disabled(_edit_loadout, not _projection["valid"] or _applying or _confirming)
	_cancel_loadout.visible = _editing
	_apply_loadout.visible = _editing
	Widgets.set_disabled(_cancel_loadout, _applying)
	Widgets.set_disabled(_apply_loadout, _applying or _draft == _projection["loadout"])
	for button: Button in _navigation:
		Widgets.set_disabled(button, _applying or (_editing and _draft != _projection["loadout"]))
	_refresh_equip()
	var family: StringName = _projection["weapon_family"]
	_weapon_caption.text = "Weapon skill"
	_weapon_name.text = "No weapon equipped"
	_weapon_icon.texture = null
	_weapon_name.tooltip_text = ""
	if family != &"":
		var weapon: Dictionary = SkillFacts.for_family(family, SkillFacts.mastery_level(_build_model, family)).active
		_weapon_name.tooltip_text = String(weapon["tip"])
		_weapon_caption.text = "Weapon skill · %s" % SkillFacts.family_name(family)
		_weapon_name.text = String(weapon["tip"]).get_slice(" · ", 0)
		_weapon_icon.texture = _widgets.icon(String(weapon["icon_id"]))


func _clear_tip(index: int) -> String:
	if _slot_count == 2:
		return "Clear Slot 1. If Slot 2 is filled, it moves up to Slot 1." if index == 0 else "Clear Slot 2."
	if index == _slot_count - 1:
		return "Clear Slot %d." % (index + 1)
	return "Clear Slot %d. Later skills move up one slot." % (index + 1)


func _refresh_respec() -> void:
	var respec: Dictionary = _projection["respec"]
	var reason := String(respec["reason"])
	# A profession with nothing live to learn has nothing to refund either.
	var shown: bool = _projection["valid"] and _notice.text.is_empty()
	_confirming = _confirming and shown and reason.is_empty()
	_core_row.visible = not _confirming and not _core.text.is_empty() # The question takes its room.
	_respec_note.text = String(respec["ask"]) if _confirming else Model.REFUND_NOTE
	_respec_note.add_theme_color_override("font_color", VoidTokens.HP_LOW if _confirming else VoidTokens.INK_MUTED)
	_respec.visible = shown and not _confirming
	# A disabled button says why on its face.
	_respec.text = "Refund all · %d gold" % respec["cost"] if reason.is_empty() else String(respec["short"])
	_respec.tooltip_text = reason if not reason.is_empty() else Model.REFUND_NOTE
	Widgets.set_disabled(_respec, not reason.is_empty() or _editing or _applying)
	_respec_confirm.visible = _confirming
	_respec_confirm.text = "Refund for %d gold" % respec["cost"]
	_respec_cancel.visible = _confirming
	_sync_notice()


func _sync_notice() -> void:
	_command_notice.visible = not _notice_text.is_empty() and not _confirming
	_respec_note.visible = _projection["valid"] and _notice.text.is_empty() and not _command_notice.visible


## Explicit order for Tab and for the d-pad: cards by branch, the detail text when it scrolls,
## the enabled actions, the filled slots, Close.
func _wire_focus() -> void:
	var actions: Array[Control] = []
	if _detail_scroll.focus_mode != Control.FOCUS_NONE:
		actions.append(_detail_scroll)
	for button: Button in _equip_buttons + [_upgrade] + _slot_buttons + _clear_buttons \
			+ [_edit_loadout, _cancel_loadout, _apply_loadout]:
		if button.visible and not button.disabled:
			actions.append(button)
	for button: Button in [_respec, _respec_confirm, _respec_cancel] + _navigation:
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
		# The Equip buttons sit in one row.
		if here.get_parent() == _equip_row:
			if index > 0 and actions[index - 1].get_parent() == _equip_row:
				_neighbor(here, SIDE_LEFT, actions[index - 1])
			if index < actions.size() - 1 and actions[index + 1].get_parent() == _equip_row:
				_neighbor(here, SIDE_RIGHT, actions[index + 1])
	_neighbor(_close, SIDE_TOP, _close)
	_neighbor(_close, SIDE_BOTTOM, actions[0] if not actions.is_empty() else card)
	_neighbor(_close, SIDE_LEFT, card)
	_neighbor(_close, SIDE_RIGHT, _close)


func _neighbor(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


# --- commands ------------------------------------------------------------------------------------
func _press_card(skill_id: StringName) -> void:
	select(skill_id)
	if _editing:
		_pick(skill_id)
		for index: int in _slot_buttons.size():
			if _valid_target(_picked, index):
				_slot_buttons[index].grab_focus()
				break
		return
	for button: Button in [_upgrade] + _equip_buttons + [_edit_loadout]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return


## A press during the wait is dropped; the button stays enabled, so nothing flickers.
func _press_upgrade() -> void:
	if _editing or _applying or int(clock_msec.call()) < _upgrade_wait_until:
		return
	var skill: Dictionary = _skills.get(_selected, {})
	if not skill.is_empty() and skill["can_upgrade"]:
		skill_command.emit(skill["operation"], _selected, -1)


func _press_respec() -> void:
	if _editing or _applying or not String(_projection["respec"]["reason"]).is_empty():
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


func _shown_slots() -> Array:
	return _draft if _editing else _projection["loadout"]


func _begin_edit() -> void:
	if _editing or _applying or _confirming or not _projection["valid"]:
		return
	_draft = _projection["loadout"].duplicate()
	_edit_revision = _projection["revision"]
	_editing = true
	show_notice("")
	_refresh()
	_focus_default()


func _cancel_edit() -> void:
	if not _editing or _applying:
		return
	_reset_draft()
	_refresh()
	_restore_action_focus()


func _reset_draft() -> void:
	_editing = false
	_draft.clear()
	_picked = &""
	_dragged = &""
	_draft_generation += 1


func _apply_edit() -> void:
	if not _editing or _applying or _draft == _projection["loadout"]:
		return
	_applying = true
	_refresh()
	loadout_apply.emit(_draft.duplicate(), _edit_revision)


func _navigate(target: StringName) -> void:
	if _applying or (_editing and _draft != _projection["loadout"]):
		return
	_reset_draft()
	navigation_requested.emit(target)


func _restore_action_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused) and focused.is_visible_in_tree():
		return
	if _edit_loadout.visible and not _edit_loadout.disabled:
		_edit_loadout.grab_focus()
	elif _apply_loadout.visible and not _apply_loadout.disabled:
		_apply_loadout.grab_focus()
	else:
		_focus_default()


func _can_pick(id: StringName) -> bool:
	return _editing and not _applying and bool(_skills.get(id, {}).get("can_slot", false))


func _pick(id: StringName) -> void:
	# Inspecting a passive or locked active must disarm the previous source.
	_picked = id if _can_pick(id) and _picked != id else &""
	_refresh()


## The slot rule: no gap, and no second copy. Placing a slotted skill elsewhere swaps.
func _fits(slots: Array, id: StringName, index: int) -> bool:
	return index >= 0 and index < _slot_count and index <= slots.size() and slots.find(String(id)) != index \
		and (index < slots.size() or not slots.has(String(id)))


static func _placed(slots: Array, id: StringName, index: int) -> Array:
	var out := slots.duplicate()
	var wire := String(id)
	var source := out.find(wire)
	if index == out.size():
		out.append(wire)
	else:
		if source >= 0:
			out[source] = out[index]
		out[index] = wire
	return out


func _valid_target(id: StringName, index: int) -> bool:
	return _can_pick(id) and _fits(_draft, id, index)


func _place(id: StringName, index: int) -> void:
	if not _valid_target(id, index):
		return
	_draft = _placed(_draft, id, index)
	_picked = &""
	_dragged = &""
	_refresh()
	_slot_buttons[index].grab_focus()


func _press_equip(index: int) -> void:
	if _editing or _applying or _confirming or not _projection["valid"] \
			or not bool(_skills.get(_selected, {}).get("can_slot", false)) \
			or not _fits(_projection["loadout"], _selected, index):
		return
	var wanted := _placed(_projection["loadout"], _selected, index)
	show_notice("")
	_applying = true
	_quick = true
	_refresh()
	loadout_apply.emit(wanted, int(_projection["revision"]))


func _press_slot(index: int) -> void:
	if not _editing or _applying:
		return
	var id := StringName(_draft[index]) if index < _draft.size() else &""
	if _picked == &"" or _picked == id:
		_pick(id)
	else:
		_place(_picked, index)


func _press_clear(index: int) -> void:
	if not _editing or _applying or index >= _draft.size():
		return
	_draft.remove_at(index)
	_picked = &""
	_refresh()
	_restore_action_focus()


func _drag_card(_position: Vector2, id: StringName) -> Variant:
	return _start_skill_drag(_cards[id], id)


func _drag_slot(_position: Vector2, index: int) -> Variant:
	if index >= _draft.size():
		return null
	return _start_skill_drag(_slot_buttons[index], StringName(_draft[index]))


func _start_skill_drag(origin: Control, id: StringName) -> Variant:
	if not _can_pick(id):
		if _picked != &"":
			_pick(&"") # A rejected drag does not emit the usual card press.
		return null
	_dragged = id
	_picked = &""
	_refresh_loadout()
	var preview := _skill_icon("DraggedSkill", CARD_ICON_SIZE[0])
	preview.texture = Glyphs.texture(id)
	origin.set_drag_preview(preview)
	return {"owner": get_instance_id(), "generation": _draft_generation, "id": id}


func _can_drop_skill(_position: Vector2, data: Variant, index: int) -> bool:
	return data is Dictionary and data.get("owner") == get_instance_id() \
		and data.get("generation") == _draft_generation and data.get("id") == _dragged \
		and _valid_target(_dragged, index)


func _drop_skill(position: Vector2, data: Variant, index: int) -> void:
	if _can_drop_skill(position, data, index):
		_place(_dragged, index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragged != &"":
		_dragged = &""
		_refresh()
