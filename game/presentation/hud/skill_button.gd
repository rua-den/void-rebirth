extends Button
## Round icon button for the equipped weapon's active skill. The label, hover frame, radial cooldown
## sweep, ready glow and key hint are drawn here from a view dictionary produced by
## SkillCooldownModel; the button owns no cooldown logic and starts nothing itself. A click presses
## the same `pressed` signal as before, so the caller keeps the scope-token request path.
## Busy is a soft dim. During a real cooldown the sweep is extrapolated between facade samples at
## the current speed so it moves smoothly, and every sample snaps it back to the authority.

const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")

const DIAMETER: float = 88.0
const ICON_EXTENT: float = 50.0
const KEY_HINT: String = "Q"

var view: Dictionary = {}
var _family: StringName = &""
var _icon: Texture2D
var _role_badge: Texture2D
var _sample_msec: int = 0
var _rate: float = 0.0
var _dim: float = 1.0
var _flash: float = 0.0
var _dim_tween: Tween
var _flash_tween: Tween
var _shown_tenths: int = -1
var _shortcut_value: Shortcut


func _init() -> void:
	custom_minimum_size = Vector2(DIAMETER, DIAMETER)
	size = custom_minimum_size
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var none := StyleBoxEmpty.new()
	for style_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style_name, none)
	set_process(false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Q
	var shortcut_value := Shortcut.new()
	shortcut_value.events = [key]
	shortcut = shortcut_value
	_shortcut_value = shortcut_value
	shortcut_in_tooltip = false


## The Q shortcut is ignored while the Pack popup or inventory is open. Clicks are unaffected.
func set_shortcut_blocked(blocked: bool) -> void:
	shortcut = null if blocked else _shortcut_value


func is_shortcut_blocked() -> bool:
	return shortcut == null


func set_family(family: StringName) -> void:
	if family == _family and _icon != null:
		return
	_family = family
	_icon = Registry.texture(Registry.skill_id(family, &"active"))
	_role_badge = Registry.texture("role_active")
	queue_redraw()


func family() -> StringName:
	return _family


## Applies a new model view. `rate` is real-time ticks per second (0 when paused) for the sweep.
func apply_view(next: Dictionary, tooltip: String, rate: float) -> void:
	var previous_state: int = int(view.get("state", Model.State.UNAVAILABLE))
	var state: int = int(next.get("state", Model.State.UNAVAILABLE))
	var changed: bool = view.get("state") != next.get("state") or view.get("remaining_ticks") != next.get("remaining_ticks") \
		or view.get("total_ticks") != next.get("total_ticks")
	view = next
	_sample_msec = Time.get_ticks_msec()
	_rate = rate
	tooltip_text = tooltip
	# Only a settled cooldown or ready state may be pressed; busy and unavailable stay inert but keep focus.
	disabled = state != Model.State.READY
	set_process(state == Model.State.COOLDOWN and rate > 0.0)
	if previous_state == Model.State.COOLDOWN and state == Model.State.READY:
		_start_flash()
	if previous_state != state:
		_tween_dim(1.0 if state == Model.State.READY or state == Model.State.COOLDOWN else 0.62)
	if changed:
		queue_redraw()


func displayed_ticks() -> float:
	var remaining := float(view.get("remaining_ticks", 0))
	if int(view.get("state", 0)) != Model.State.COOLDOWN or _rate <= 0.0:
		return remaining
	var elapsed := float(Time.get_ticks_msec() - _sample_msec) / 1000.0
	# Never show 0 while the authority still reports a cooldown; only a READY sample may show it.
	return maxf(1.0, remaining - elapsed * _rate)


func _process(_delta: float) -> void:
	var tenths := int(ceil(displayed_ticks() / float(Model.TICKS_PER_SECOND) * 10.0))
	var total := float(view.get("total_ticks", 0))
	var steps := int(displayed_ticks() / maxf(1.0, total) * 120.0)
	var signature := tenths * 1000 + steps
	if signature != _shown_tenths:
		_shown_tenths = signature
		queue_redraw()


func _start_flash() -> void:
	if not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.45)


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _tween_dim(target: float) -> void:
	if not is_inside_tree():
		_dim = target
		return
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = create_tween()
	_dim_tween.tween_method(_set_dim, _dim, target, 0.14)


func _set_dim(value: float) -> void:
	_dim = value
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 4.0
	var state: int = int(view.get("state", Model.State.UNAVAILABLE))
	var ready_now := state == Model.State.READY
	var cooling := state == Model.State.COOLDOWN
	var tone := _dim
	# Soft ready glow behind the plate.
	if ready_now:
		for ring: int in 3:
			draw_circle(c, radius + 3.0 + float(ring) * 2.5, Color(VoidTokens.GOLD_BRIGHT, 0.10 - float(ring) * 0.03))
	draw_circle(c, radius, Color(0.075, 0.10, 0.145, 0.97 * tone + 0.03))
	if _icon != null:
		var tint := Color(1.0, 1.0, 1.0, tone)
		if cooling:
			tint = Color(0.62, 0.64, 0.7, 0.9)
		draw_texture_rect(_icon, Rect2(c - Vector2.ONE * ICON_EXTENT * 0.5, Vector2.ONE * ICON_EXTENT), false, tint)
	if cooling:
		var remaining_fraction := clampf(displayed_ticks() / maxf(1.0, float(view.get("total_ticks", 1))), 0.0, 1.0)
		_draw_sweep(c, radius - 1.0, remaining_fraction)
		var seconds := Model.seconds_text(int(ceil(displayed_ticks())))
		_draw_centered_text(c + Vector2(0.0, 2.0), seconds, 28)
	# Rim: state colour and keyboard focus.
	var rim := VoidTokens.PANEL_EDGE
	var rim_width := 3.0
	if ready_now:
		rim = VoidTokens.GOLD_BRIGHT
		rim_width = 4.0
	elif cooling:
		rim = VoidTokens.GOLD_DEEP
	elif state == Model.State.BUSY:
		rim = Color(VoidTokens.INK_MUTED, 0.6)
	if is_hovered() and not disabled:
		rim = rim.lightened(0.25)
	draw_arc(c, radius, 0.0, TAU, 64, rim, rim_width, true)
	if _flash > 0.0:
		draw_circle(c, radius, Color(1.0, 0.95, 0.75, 0.55 * _flash))
	if has_focus():
		draw_arc(c, radius + 5.0, 0.0, TAU, 64, VoidTokens.INK, 3.0, true)
	_draw_key_hint(c, radius)


## Dark wedge over the part of the cooldown that is still left, starting at the top and shrinking
## clockwise; the elapsed part is revealed and outlined by a lit arc.
func _draw_sweep(c: Vector2, radius: float, remaining_fraction: float) -> void:
	if remaining_fraction <= 0.0:
		return
	var start := -PI * 0.5 + (1.0 - remaining_fraction) * TAU
	var points := PackedVector2Array([c])
	var steps := maxi(3, int(ceil(64.0 * remaining_fraction)))
	for step: int in steps + 1:
		var angle := start + (remaining_fraction * TAU) * float(step) / float(steps)
		points.append(c + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, Color(0.02, 0.03, 0.05, 0.66))
	var elapsed := 1.0 - remaining_fraction
	if elapsed > 0.0:
		draw_arc(c, radius - 3.0, -PI * 0.5, -PI * 0.5 + elapsed * TAU, 48, VoidTokens.GOLD, 5.0, true)


func _draw_key_hint(c: Vector2, radius: float) -> void:
	var badge := Rect2(c + Vector2(radius * 0.38, radius * 0.5), Vector2(26.0, 22.0))
	draw_style_box(_hint_style(), badge)
	var font := get_theme_default_font()
	var font_size := 15
	var text_size := font.get_string_size(KEY_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	draw_string(font, badge.position + Vector2((badge.size.x - text_size.x) * 0.5, badge.size.y * 0.5 + text_size.y * 0.32),
		KEY_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, VoidTokens.INK)


func _hint_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.92)
	style.border_color = VoidTokens.PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	return style


func _draw_centered_text(center: Vector2, text: String, font_size: int) -> void:
	var font := get_theme_default_font()
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var origin := center + Vector2(-text_size.x * 0.5, text_size.y * 0.32)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 6, Color(0.0, 0.0, 0.0, 0.9))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, VoidTokens.INK)
