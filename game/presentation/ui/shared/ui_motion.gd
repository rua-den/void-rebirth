extends RefCounted
## One place for hover, focus and press feedback and for the short panel fade-in. Only
## `self_modulate` / `modulate` are tweened, so layout, hit targets and focus order never move.

const HOVER := Color(1.14, 1.14, 1.14)
const PRESS := Color(0.82, 0.82, 0.82)
const FEEDBACK_SECONDS: float = 0.08
const PANEL_SECONDS: float = 0.14


static func attach(button: BaseButton) -> void:
	var apply := func() -> void: _apply(button)
	for cue: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered,
			button.focus_exited, button.button_down, button.button_up]:
		cue.connect(apply)


## The colour a button should settle on for its current input state.
static func target(button: BaseButton) -> Color:
	if button.disabled:
		return Color.WHITE
	if button.button_pressed and not button.toggle_mode:
		return PRESS
	return HOVER if button.is_hovered() or button.has_focus() else Color.WHITE


static func _apply(button: BaseButton) -> void:
	if not button.is_inside_tree():
		button.self_modulate = target(button)
		return
	button.create_tween().tween_property(button, "self_modulate", target(button), FEEDBACK_SECONDS)


static func fade_in(panel: CanvasItem) -> void:
	if panel == null or not panel.is_inside_tree():
		return
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, PANEL_SECONDS)
