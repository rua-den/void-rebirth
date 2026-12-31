class_name V101RankProfessionConfirmation
extends ColorRect
## Presentation only. The caller verifies the quote and binds the token to each
## callback. Cancel, scope invalidation and any save belong to that caller.

const SkillTreeModel = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const RankMenu = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd")

var _opener: Rect2
var _confirm_action: Callable
var _cancel_action: Callable
var _cancel: Button
var _confirm: Button
var _resolved := false
var _swallow_pointer := false


static func create(profession: StringName, refunded_points: int, opener: Rect2,
		confirm: Callable, cancel: Callable) -> V101RankProfessionConfirmation:
	var out := V101RankProfessionConfirmation.new()
	out.name = "FirstAdvancementConfirmation"
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_STOP
	out.color = Color(0.03, 0.024, 0.046, 0.86)
	out.z_index = 500
	out._opener = opener
	out._confirm_action = confirm
	out._cancel_action = cancel
	out._build(profession, refunded_points)
	return out


## V101-D91/D92/D95: the Rank II or III checklist. `status` is the detached `rank_up_status`;
## Promote is enabled only when every requirement is met on a saved profile. The same focus trap
## and input rules as the class confirmation apply.
static func create_rank_up(status: Dictionary, opener: Rect2, confirm: Callable,
		cancel: Callable) -> V101RankProfessionConfirmation:
	var out := V101RankProfessionConfirmation.new()
	out.name = "RankUpConfirmation"
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_STOP
	out.color = Color(0.03, 0.024, 0.046, 0.86)
	out.z_index = 500
	out._opener = opener
	out._confirm_action = confirm
	out._cancel_action = cancel
	out._build_rank_up(status)
	return out


static func requirement_text(entry: Dictionary) -> String:
	var values := [int(entry.get("have", 0)), int(entry.get("need", 0))]
	var text := ""
	match StringName(entry.get("id", "")):
		AdvancementGate.MISSING_LEVEL:
			text = "Level %d / %d" % values
		AdvancementGate.MISSING_AREA_CLEAR:
			text = "Defeat Herald of the Void"
		AdvancementGate.MISSING_RIFT_FLOOR:
			text = "Void Rift floor %d / %d" % values
		AdvancementGate.MISSING_FRAGMENTS:
			text = "Class Fragments %d / %d" % values
		AdvancementGate.MISSING_GEAR_SCORE:
			text = "Gear Score %d / %d" % values
	return "%s  ·  %s" % [text, "Met" if entry.get("met", false) else "Missing"]


func _ready() -> void:
	_cancel.grab_focus.call_deferred()


func _build(profession: StringName, refunded_points: int) -> void:
	var copy := _build_box()
	var widgets := Widgets.new()
	copy.add_child(widgets.styled_label("Confirm class", &"HeadingLabel"))
	var valid := (profession != &"base" and V101ItemTemplate.CLASSES.has(profession)
		and refunded_points >= 0 and _confirm_action.is_valid() and _cancel_action.is_valid())
	if valid:
		copy.add_child(widgets.styled_label("%s · Rank I" % RankMenu.profession_label(profession), &"HeadingLabel"))
		copy.add_child(widgets.styled_label("Refunds %d attribute points." % refunded_points, &"MutedLabel"))
	_add_note(copy, "The choice is permanent. Gear and reserve EXP are kept. No EXP is released yet."
		if valid else "No valid confirmation.")
	if valid:
		_add_note(copy, _rank_note(profession)).name = "FirstAdvancementWarning"
	_build_controls(copy, widgets, "FirstAdvancement", "Confirm class", valid)


func _build_rank_up(status: Dictionary) -> void:
	var copy := _build_box()
	var widgets := Widgets.new()
	var rank := RankMenu.rank_label(StringName(status.get("target_rank", "")))
	var profession := StringName(status.get("profession", ""))
	copy.add_child(widgets.styled_label("Promote to %s" % rank, &"HeadingLabel"))
	copy.add_child(widgets.styled_label(RankMenu.profession_label(profession), &"MutedLabel"))
	var fragments_missing := false
	for entry: Dictionary in status.get("requirements", []):
		var line := widgets.styled_label(requirement_text(entry), &"BodyLabel")
		line.name = "Requirement_%s" % entry["id"]
		line.add_theme_color_override("font_color",
			VoidTokens.HP_GOOD if entry["met"] else VoidTokens.HP_LOW)
		copy.add_child(line)
		fragments_missing = fragments_missing or (not entry["met"]
			and StringName(entry["id"]) == AdvancementGate.MISSING_FRAGMENTS)
	if fragments_missing:
		_add_note(copy, "Each Herald of the Void clear counts as one Class Fragment.")
	var valid: bool = (status.get("ready", false) and _confirm_action.is_valid()
		and _cancel_action.is_valid())
	copy.add_child(widgets.styled_label(
		"Refunds %d attribute points." % int(status.get("refunded_points", 0)), &"MutedLabel"))
	_add_note(copy, "Class, gear and skills are kept. Banked EXP buys at most 5 levels.")
	var closing := "The promotion is permanent."
	if not status.get("saved", false):
		closing = "Waiting for the save. Try again shortly."
	elif not status.get("ready", false):
		closing = "Meet every requirement to promote."
	_add_note(copy, closing).name = "RankUpNote"
	_build_controls(copy, widgets, "RankUp", "Promote", valid)


func _build_box() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 560
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#241a30")
	style.border_color = Color("#9776b4")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	for edge: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(edge, 24.0)
	box.add_theme_stylebox_override("panel", style)
	center.add_child(box)
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_theme_constant_override("separation", 12)
	box.add_child(copy)
	return copy


func _add_note(copy: VBoxContainer, text: String) -> Label:
	var note := Widgets.new().styled_label(text, &"BodyLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(note)
	return note


func _build_controls(copy: VBoxContainer, widgets: Widgets, suffix: String, confirm_text: String,
		valid: bool) -> void:
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	copy.add_child(controls)
	_cancel = widgets._button("Cancel", _finish.bind(false))
	_cancel.name = "Cancel" + suffix
	_confirm = widgets._button(confirm_text, _finish.bind(true), true)
	_confirm.name = "Confirm" + suffix
	for button: Button in [_cancel, _confirm]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(button)
	Widgets.set_disabled(_confirm, not valid)
	# Two-button focus trap, with only Cancel focusable if the display is invalid.
	_link_focus(_cancel, _confirm if valid else _cancel)
	_link_focus(_confirm, _cancel)


## What Rank I really gives today. Skills work once the profession has a live combat definition.
static func _rank_note(profession: StringName) -> String:
	var skills := "Some %s skills work now." if SkillTreeModel.has_live_skills(profession) \
		else "%s skills are not available yet; your skill points are banked."
	return (("Rank I can use its class weapons and unlock more areas through progression. %s"
		+ " Skill points can be refunded for gold in Skill Build. Tap Cancel to stay Base.")
		% (skills % RankMenu.profession_label(profession)))


func _link_focus(from: Button, other: Button) -> void:
	var path := NodePath(".") if from == other else NodePath("../" + String(other.name))
	from.focus_next = path
	from.focus_previous = path
	for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		from.set_focus_neighbor(side, path)


func _input(event: InputEvent) -> void:
	if _resolved or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed:
			return
		var escape: bool = key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE
		var enter: bool = (key.keycode in [KEY_ENTER, KEY_KP_ENTER]
			or key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER])
		if escape or (enter and (key.echo or get_viewport().gui_get_focus_owner() != _confirm)):
			get_viewport().set_input_as_handled()
			if not key.echo:
				_finish(false)
		return
	if event is InputEventMouseButton:
		var pointer := event as InputEventMouseButton
		if pointer.button_index != MOUSE_BUTTON_LEFT:
			return
		var from_opener: bool = _opener.has_point(pointer.position)
		if pointer.pressed:
			_swallow_pointer = pointer.double_click or from_opener
		if _swallow_pointer or pointer.double_click or from_opener:
			get_viewport().set_input_as_handled()
		if not pointer.pressed:
			_swallow_pointer = false


func _finish(confirm: bool) -> void:
	if _resolved or (confirm and _confirm.disabled):
		return
	_resolved = true
	var action := _confirm_action if confirm else _cancel_action
	if action.is_valid():
		action.call()
