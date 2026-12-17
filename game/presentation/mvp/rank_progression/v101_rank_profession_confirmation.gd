class_name V101RankProfessionConfirmation
extends ColorRect
## Presentation only. The caller verifies the quote and binds the token to each
## callback. Cancel, scope invalidation and any save belong to that caller.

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


func _ready() -> void:
	_cancel.grab_focus.call_deferred()


func _build(profession: StringName, refunded_points: int) -> void:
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
	var widgets := Widgets.new()
	copy.add_child(widgets.styled_label("Xác nhận chọn nghề", &"HeadingLabel"))
	var valid := (profession != &"base" and V101ItemTemplate.CLASSES.has(profession)
		and refunded_points >= 0 and _confirm_action.is_valid() and _cancel_action.is_valid())
	if valid:
		copy.add_child(widgets.styled_label("%s · Hạng I" % RankMenu.profession_label(profession), &"HeadingLabel"))
		copy.add_child(widgets.styled_label("Hoàn %d điểm thuộc tính." % refunded_points, &"MutedLabel"))
	var note := widgets.styled_label(
		"Lựa chọn là cố định. Giữ nguyên trang bị và EXP dự trữ. Chưa giải ngân EXP."
		if valid else "Chưa có phiếu xác nhận hợp lệ.", &"BodyLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(note)
	if valid:
		var warning := widgets.styled_label(
			"Trong bản thử này, chọn nghề xong nhân vật chỉ xem được, không thể vào trận hoặc mở Túi đồ. Bấm Hủy để tiếp tục chơi Base.",
			&"BodyLabel")
		warning.name = "FirstAdvancementReadOnlyWarning"
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(warning)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	copy.add_child(controls)
	_cancel = widgets._button("Hủy", _finish.bind(false))
	_cancel.name = "CancelFirstAdvancement"
	_confirm = widgets._button("Xác nhận chọn nghề", _finish.bind(true), true)
	_confirm.name = "ConfirmFirstAdvancement"
	for button: Button in [_cancel, _confirm]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(button)
	Widgets.set_disabled(_confirm, not valid)
	# Two-button focus trap, with only Cancel focusable if the display is invalid.
	_link_focus(_cancel, _confirm if valid else _cancel)
	_link_focus(_confirm, _cancel)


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
