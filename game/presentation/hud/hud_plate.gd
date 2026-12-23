extends VBoxContainer
## Slim translucent HUD plate. Same role as the shared plate, but it hugs its content (small bleed),
## lets the arena show through, and draws a single cached style box with no corner brackets.

const BLEED := Vector2(12.0, 6.0)
const FILL := Color(0.045, 0.062, 0.09, 0.68)
const EDGE := Color(0.227, 0.278, 0.337, 0.75)

## A milestone flash is one short gold edge that fades; it never moves or resizes the plate.
const PULSE_SECONDS: float = 0.7
## Reduced effects holds the edge and then removes it: two redraws, no animation.
const PULSE_HOLD_SECONDS: float = 0.5

static var _surface: StyleBoxFlat

var _alert: bool = false
var _pulse: float = 0.0
var _pulse_color: Color = VoidTokens.GOLD_BRIGHT
var _pulse_tween: Tween
var _held: bool = false


func _init() -> void:
	add_theme_constant_override("separation", 4)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	if _surface == null:
		_surface = StyleBoxFlat.new()
		_surface.bg_color = FILL
		_surface.border_color = EDGE
		_surface.set_border_width_all(1)
		_surface.set_corner_radius_all(10)
	var area := Rect2(-BLEED, size + BLEED * 2.0)
	draw_style_box(_surface, area)
	if _alert:
		draw_rect(area.grow(-1.0), VoidTokens.HP_CRITICAL, false, 2.0)
	if _pulse > 0.0:
		draw_rect(area.grow(-1.0), Color(_pulse_color, _pulse), false, 3.0)


## Steady red edge while the value on this plate is critical.
func set_alert(on: bool) -> void:
	if on != _alert:
		_alert = on
		queue_redraw()


func is_alert() -> bool:
	return _alert


func pulse(color: Color = VoidTokens.GOLD_BRIGHT, reduced: bool = true) -> void:
	_pulse_color = color
	_set_pulse(1.0)
	if not is_inside_tree():
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	if reduced:
		_pulse_tween.tween_interval(PULSE_HOLD_SECONDS)
		_pulse_tween.tween_callback(_set_pulse.bind(0.0))
	else:
		_pulse_tween.tween_method(_set_pulse, 1.0, 0.0, PULSE_SECONDS)
	if _held:
		_pulse_tween.pause()


## A paused game holds the flash where it is.
func set_held(held: bool) -> void:
	_held = held
	if _pulse_tween != null and _pulse_tween.is_valid():
		if held:
			_pulse_tween.pause()
		else:
			_pulse_tween.play()


## The flash still on screen, so a rebuilt HUD can finish it; empty when none is showing.
func flash_state() -> Dictionary:
	if _pulse <= 0.0:
		return {}
	var running := _pulse_tween != null and _pulse_tween.is_valid()
	return {"color": _pulse_color, "elapsed": _pulse_tween.get_total_elapsed_time() if running else 0.0}


func resume_flash(state: Dictionary, reduced: bool) -> void:
	if state.is_empty():
		return
	pulse(state["color"], reduced)
	var elapsed := float(state["elapsed"])
	if elapsed > 0.0 and _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.custom_step(elapsed)


func pulse_strength() -> float:
	return _pulse


func _set_pulse(value: float) -> void:
	_pulse = value
	queue_redraw()
