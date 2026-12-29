extends Control
## Small read-only skill tile: icon, role badge and one short number. The full sentence lives in
## the tooltip. Pointer-transparent to the game (tooltip only) and never takes keyboard focus.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const Style = preload("res://game/presentation/hud/hud_style.gd")

const TILE_SIZE: Vector2 = Vector2(56.0, 78.0)
const ICON_EXTENT: float = 34.0
const PILL_HEIGHT: float = 20.0
const PILL_PAD: float = 4.0
const EDGE: float = 2.0

var role: StringName = &"normal"
var number_text: String = ""
var _icon: Texture2D
var _badge: Texture2D


func _init() -> void:
	custom_minimum_size = TILE_SIZE
	size = TILE_SIZE
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(queue_redraw)


## `icon_id` is a registry id such as `skill_sword_normal`.
func show_skill(icon_id: String, p_role: StringName, number: String, tip: String) -> void:
	role = p_role
	number_text = number
	tooltip_text = tip
	_icon = Registry.texture(icon_id)
	# W10 glyphs already encode role by shape and colour.
	_badge = null if _icon is ImageTexture else Registry.texture("role_" + String(p_role))
	queue_redraw()


func _plate_rect() -> Rect2:
	return Rect2(Vector2(EDGE, EDGE), Vector2.ONE * (size.x - EDGE * 2.0))


func icon_rect() -> Rect2:
	return Rect2(_plate_rect().get_center() - Vector2.ONE * ICON_EXTENT * 0.5, Vector2.ONE * ICON_EXTENT)


## Measure at the settled Control size rather than when the skill facts first arrive.
func number_layout() -> Dictionary:
	if number_text.is_empty():
		return {}
	var font := get_theme_default_font()
	var font_size := Style.FONT_TILE_NUMBER
	var width := size.x - EDGE * 2.0
	var measure := font.get_string_size(number_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	while font_size > 8 and measure > width - PILL_PAD * 2.0:
		font_size -= 1
		measure = font.get_string_size(number_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var pill_width := clampf(ceilf(measure) + PILL_PAD * 2.0, 30.0, width)
	var y := maxf(_plate_rect().end.y + EDGE, size.y - PILL_HEIGHT - EDGE)
	var rect := Rect2(Vector2((size.x - pill_width) * 0.5, y), Vector2(pill_width, PILL_HEIGHT))
	var baseline := y + (PILL_HEIGHT + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	return {"rect": rect, "font_size": font_size, "baseline": baseline}


func _draw() -> void:
	var plate := _plate_rect()
	draw_style_box(Style.tile_plate(role), plate)
	if _icon != null:
		draw_texture_rect(_icon, icon_rect(), false)
	if _badge != null:
		draw_texture_rect(_badge, Rect2(plate.position + Vector2(3.0, 3.0), Vector2(15.0, 15.0)), false)
	var number := number_layout()
	if number.is_empty():
		return
	var rect: Rect2 = number["rect"]
	draw_style_box(Style.tile_pill(), rect)
	draw_string(get_theme_default_font(), Vector2(rect.position.x + PILL_PAD, number["baseline"]),
		number_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - PILL_PAD * 2.0, number["font_size"], VoidTokens.INK)
