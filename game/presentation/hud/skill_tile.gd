extends Control
## Small read-only skill tile: placeholder-or-real icon, a role badge and one short number. It shows
## the equipped weapon's normal or passive at a glance; the full sentence lives in the tooltip.
## Pointer-transparent to the game (tooltip only) and never takes keyboard focus.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const Style = preload("res://game/presentation/hud/hud_style.gd")

const TILE_SIZE: Vector2 = Vector2(56.0, 62.0)
const ICON_EXTENT: float = 34.0

var role: StringName = &"normal"
var number_text: String = ""
var _icon: Texture2D
var _badge: Texture2D
var _pill_rect: Rect2 = Rect2()
var _text_origin: Vector2 = Vector2.ZERO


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
	_pill_rect = Rect2()
	if not number.is_empty():
		var text_size := _font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Style.FONT_TILE_NUMBER)
		var pill_width := maxf(text_size.x + 12.0, 30.0)
		_pill_rect = Rect2(Vector2((size.x - pill_width) * 0.5, size.y - 22.0), Vector2(pill_width, 20.0))
		_text_origin = _pill_rect.position + Vector2((pill_width - text_size.x) * 0.5, 10.0 + text_size.y * 0.3)
	queue_redraw()


func _font() -> Font:
	return get_theme_default_font()


func _draw() -> void:
	var plate := Rect2(Vector2(2.0, 2.0), Vector2(size.x - 4.0, size.x - 4.0))
	draw_style_box(Style.tile_plate(role), plate)
	if _icon != null:
		draw_texture_rect(_icon, Rect2(plate.get_center() - Vector2.ONE * ICON_EXTENT * 0.5, Vector2.ONE * ICON_EXTENT), false)
	if _badge != null:
		draw_texture_rect(_badge, Rect2(plate.position + Vector2(3.0, 3.0), Vector2(15.0, 15.0)), false)
	if number_text.is_empty():
		return
	draw_style_box(Style.tile_pill(), _pill_rect)
	draw_string(_font(), _text_origin, number_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Style.FONT_TILE_NUMBER, VoidTokens.INK)
