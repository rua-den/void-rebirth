extends Control
## Small read-only skill tile: placeholder-or-real icon, a role badge and one short number. It shows
## the equipped weapon's normal or passive at a glance; the full sentence lives in the tooltip.
## Pointer-transparent to the game (tooltip only) and never takes keyboard focus.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")

const TILE_SIZE: Vector2 = Vector2(56.0, 62.0)
const ICON_EXTENT: float = 34.0

var role: StringName = &"normal"
var number_text: String = ""
var _icon: Texture2D
var _badge: Texture2D


func _init() -> void:
	custom_minimum_size = TILE_SIZE
	size = TILE_SIZE
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS


## `icon_id` is a registry id such as `skill_sword_normal`.
func show_skill(icon_id: String, p_role: StringName, number: String, tip: String) -> void:
	role = p_role
	number_text = number
	tooltip_text = tip
	_icon = Registry.texture(icon_id)
	_badge = Registry.texture("role_" + String(p_role))
	queue_redraw()


func _draw() -> void:
	var plate := Rect2(Vector2(2.0, 2.0), Vector2(size.x - 4.0, size.x - 4.0))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.10, 0.145, 0.95)
	style.border_color = VoidTokens.PANEL_EDGE if role == &"normal" else VoidTokens.GOLD_DEEP
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	draw_style_box(style, plate)
	if _icon != null:
		draw_texture_rect(_icon, Rect2(plate.get_center() - Vector2.ONE * ICON_EXTENT * 0.5, Vector2.ONE * ICON_EXTENT), false)
	if _badge != null:
		draw_texture_rect(_badge, Rect2(plate.position + Vector2(3.0, 3.0), Vector2(15.0, 15.0)), false)
	if number_text.is_empty():
		return
	var font := get_theme_default_font()
	var font_size := 14
	var text_size := font.get_string_size(number_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var pill := Rect2(Vector2((size.x - maxf(text_size.x + 12.0, 30.0)) * 0.5, size.y - 22.0), Vector2(maxf(text_size.x + 12.0, 30.0), 20.0))
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.03, 0.04, 0.06, 0.94)
	pill_style.border_color = VoidTokens.PANEL_EDGE
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(9)
	draw_style_box(pill_style, pill)
	draw_string(font, pill.position + Vector2((pill.size.x - text_size.x) * 0.5, pill.size.y * 0.5 + text_size.y * 0.3),
		number_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, VoidTokens.INK)
