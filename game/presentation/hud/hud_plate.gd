extends VBoxContainer
## Slim translucent HUD plate. Same role as the shared plate, but it hugs its content (small bleed),
## lets the arena show through, and draws a single cached style box with no corner brackets.

const BLEED := Vector2(12.0, 6.0)
const FILL := Color(0.045, 0.062, 0.09, 0.68)
const EDGE := Color(0.227, 0.278, 0.337, 0.75)

static var _surface: StyleBoxFlat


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
	draw_style_box(_surface, Rect2(-BLEED, size + BLEED * 2.0))
