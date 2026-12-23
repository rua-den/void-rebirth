extends RefCounted
## One place for hover, focus and press feedback and for the short panel fade-in. Only
## `self_modulate` / `modulate` are tweened, so layout, hit targets and focus order never move.

const HOVER := Color(1.14, 1.14, 1.14)
const PRESS := Color(0.82, 0.82, 0.82)
const FEEDBACK_SECONDS: float = 0.08
const PANEL_SECONDS: float = 0.14
const _GOAL := &"motion_goal"
const _TWEEN := &"motion_tween"

## Set by the shell from the live reduced-effects setting: tints and panels then change at once.
static var reduced: bool = false


static func attach(button: BaseButton) -> void:
	var apply := func() -> void: _apply(button)
	for cue: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered,
			button.focus_exited, button.button_down, button.button_up,
			# A button redraws when it is disabled, enabled or loses the pointer: no other signal
			# tells that it became disabled while hovered.
			button.draw]:
		cue.connect(apply)


## The colour a button should settle on for its current input state.
static func target(button: BaseButton) -> Color:
	if button.disabled:
		return Color.WHITE
	if button.button_pressed and not button.toggle_mode:
		return PRESS
	return HOVER if button.is_hovered() or button.has_focus() else Color.WHITE


static func _apply(button: BaseButton) -> void:
	var goal := target(button)
	if button.get_meta(_GOAL, Color.WHITE) == goal:
		return
	button.set_meta(_GOAL, goal)
	if button.has_meta(_TWEEN) and (button.get_meta(_TWEEN) as Tween).is_valid():
		(button.get_meta(_TWEEN) as Tween).kill()
	if reduced or not button.is_inside_tree():
		button.self_modulate = goal
		return
	var tween := button.create_tween()
	tween.tween_property(button, "self_modulate", goal, FEEDBACK_SECONDS)
	button.set_meta(_TWEEN, tween)


static func fade_in(panel: CanvasItem) -> void:
	if panel == null or not panel.is_inside_tree():
		return
	if reduced:
		panel.modulate.a = 1.0
		return
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, PANEL_SECONDS)
