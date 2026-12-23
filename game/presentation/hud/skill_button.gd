extends Button
## Round icon button for the equipped weapon's active skill. The label, hover frame, radial cooldown
## sweep, ready glow and key hint are drawn here from a view dictionary produced by
## SkillCooldownModel; the button owns no cooldown logic and starts nothing itself. A click presses
## the same `pressed` signal as before, so the caller keeps the scope-token request path.
## Busy is a soft dim. During a real cooldown the sweep is extrapolated between facade samples at
## the current speed so it moves smoothly, and every sample snaps it back to the authority.

const Model = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const Style = preload("res://game/presentation/hud/hud_style.gd")

const DIAMETER: float = 88.0
const ICON_EXTENT: float = 50.0
## While cooling, the glyph moves up and shrinks so the number has its own place below it.
const COOL_ICON_EXTENT: float = 32.0
const COOL_NUMBER_SIZE: Vector2 = Vector2(56.0, 28.0)
const AUTO_SIZE: Vector2 = Vector2(42.0, 17.0)
const KEY_HINT: String = "Q"
const AUTO_MARK: String = "AUTO"
const SWEEP_STEPS: int = 90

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
var _cool_text: String = ""
var _cool_text_origin: Vector2 = Vector2.ZERO
var _sweep_fraction: float = -1.0
var _sweep_points: PackedVector2Array = PackedVector2Array()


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
	# Redraw only when the visible label (integer tenths, whole seconds from 10 s) or the sweep step
	# changes. Integer maths only: no string is built or hashed per frame.
	var ticks := displayed_ticks()
	var total := maxf(1.0, float(view.get("total_ticks", 0)))
	var tenths := ceili(ceil(ticks) * 10.0 / float(Model.TICKS_PER_SECOND))
	@warning_ignore("integer_division")
	var shown := tenths if tenths < 100 else (tenths + 9) / 10 + 1000
	var steps := int(ticks / total * float(SWEEP_STEPS))
	var signature := steps * 100000 + shown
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
	# Soft ready glow behind the plate (two rings; auto-cast is on, so ready is a state, not a prompt).
	if ready_now:
		draw_circle(c, radius + 3.0, Color(VoidTokens.GOLD_BRIGHT, 0.10))
		draw_circle(c, radius + 6.0, Color(VoidTokens.GOLD_BRIGHT, 0.05))
	draw_circle(c, radius, Color(Style.DISC, 0.97 * tone + 0.03))
	var parts := layout(size, cooling)
	if _icon != null and not cooling:
		draw_texture_rect(_icon, parts["icon"], false, Color(1.0, 1.0, 1.0, tone))
	if cooling:
		var remaining_fraction := clampf(displayed_ticks() / maxf(1.0, float(view.get("total_ticks", 1))), 0.0, 1.0)
		_draw_sweep(c, radius - 1.0, remaining_fraction)
		# Over the sweep, not under it, so the glyph stays readable while it recharges.
		if _icon != null:
			draw_texture_rect(_icon, parts["icon"], false, Style.COOLING_TINT)
		var number: Rect2 = parts["number"]
		draw_style_box(Style.pill(), number)
		_draw_cooldown_text(number.get_center(), int(ceil(displayed_ticks())))
	# Rim: state colour and keyboard focus.
	var rim := VoidTokens.PANEL_EDGE
	var rim_width := 3.0
	if ready_now:
		rim = VoidTokens.GOLD_BRIGHT
		rim_width = 4.0
	elif cooling:
		rim = VoidTokens.GOLD_DEEP
	elif state == Model.State.BUSY:
		rim = Style.DISC_EDGE_DIM
	if is_hovered() and not disabled:
		rim = rim.lightened(0.25)
	draw_arc(c, radius, 0.0, TAU, 48, rim, rim_width, true)
	if _flash > 0.0:
		draw_circle(c, radius, Color(Style.FLASH, Style.FLASH.a * _flash))
	if has_focus():
		draw_arc(c, radius + 5.0, 0.0, TAU, 48, VoidTokens.INK, 3.0, true)
	_draw_marks(parts, state != Model.State.UNAVAILABLE)


## Where the glyph, the number, the AUTO mark and the key hint go for a button of `extent`; they
## never cover each other while cooling.
static func layout(extent: Vector2, cooling: bool) -> Dictionary:
	var c := extent * 0.5
	var radius := minf(extent.x, extent.y) * 0.5 - 4.0
	var parts := {"icon": Rect2(c - Vector2.ONE * ICON_EXTENT * 0.5, Vector2.ONE * ICON_EXTENT), "number": Rect2(),
		"auto": Rect2(c + Vector2(-AUTO_SIZE.x * 0.5, radius - 13.0), AUTO_SIZE),
		"key": Rect2(c + Vector2(radius * 0.5, -radius - 2.0), Vector2(24.0, 20.0))}
	if cooling:
		parts["icon"] = Rect2(c + Vector2(-COOL_ICON_EXTENT * 0.5, -36.0), Vector2.ONE * COOL_ICON_EXTENT)
		parts["number"] = Rect2(c + Vector2(-COOL_NUMBER_SIZE.x * 0.5, -2.0), COOL_NUMBER_SIZE)
	return parts


## Dark wedge over the part of the cooldown that is still left, starting at the top and shrinking
## clockwise; the elapsed part is revealed and outlined by a lit arc. The wedge polygon is rebuilt
## only when the 4-degree step changes.
func _draw_sweep(c: Vector2, radius: float, remaining_fraction: float) -> void:
	if remaining_fraction <= 0.0:
		return
	var quantized := float(ceili(remaining_fraction * float(SWEEP_STEPS))) / float(SWEEP_STEPS)
	if quantized != _sweep_fraction or _sweep_points.is_empty():
		_sweep_fraction = quantized
		_sweep_points = _wedge(quantized)
	var points := PackedVector2Array()
	points.resize(_sweep_points.size())
	for index: int in _sweep_points.size():
		points[index] = c + _sweep_points[index] * radius
	draw_colored_polygon(points, Style.SWEEP)
	var elapsed := 1.0 - quantized
	if elapsed > 0.0:
		draw_arc(c, radius - 3.0, -PI * 0.5, -PI * 0.5 + elapsed * TAU, 32, VoidTokens.GOLD, 5.0, true)


## Unit-circle wedge for a remaining fraction, centre first.
static func _wedge(remaining_fraction: float) -> PackedVector2Array:
	var start := -PI * 0.5 + (1.0 - remaining_fraction) * TAU
	var steps := maxi(3, int(ceil(48.0 * remaining_fraction)))
	var points := PackedVector2Array([Vector2.ZERO])
	for step: int in steps + 1:
		var angle := start + (remaining_fraction * TAU) * float(step) / float(steps)
		points.append(Vector2(cos(angle), sin(angle)))
	return points


func _draw_cooldown_text(c: Vector2, ticks: int) -> void:
	var text := Model.seconds_text(ticks)
	if text != _cool_text:
		_cool_text = text
		var text_size := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Style.FONT_COOLDOWN)
		_cool_text_origin = Vector2(-text_size.x * 0.5, text_size.y * 0.32)
	var font := get_theme_default_font()
	var origin := c + _cool_text_origin
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Style.FONT_COOLDOWN, 6, Style.TEXT_OUTLINE)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Style.FONT_COOLDOWN, VoidTokens.INK)


## Q key hint (upper right) and a quiet AUTO mark (bottom centre): the skill fires by itself, Q is optional.
func _draw_marks(parts: Dictionary, show_auto: bool) -> void:
	var font := get_theme_default_font()
	var key_badge: Rect2 = parts["key"]
	draw_style_box(Style.pill(), key_badge)
	draw_string(font, key_badge.position + Vector2(0.0, 14.5), KEY_HINT, HORIZONTAL_ALIGNMENT_CENTER, key_badge.size.x, Style.FONT_KEY, VoidTokens.INK)
	if show_auto:
		var auto_badge: Rect2 = parts["auto"]
		draw_style_box(Style.pill(), auto_badge)
		draw_string(font, auto_badge.position + Vector2(0.0, 13.0), AUTO_MARK, HORIZONTAL_ALIGNMENT_CENTER, auto_badge.size.x, Style.FONT_AUTO, VoidTokens.INK_MUTED)
