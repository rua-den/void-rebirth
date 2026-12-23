extends Control
## Pointer side of the floor loot. It covers the screen but only exists for the pointer over an item
## cell (`_has_point`), so every other click reaches what is below. It never takes keyboard focus.
## Draws the hover ring and the item name above the arena, and only when the hover changes.

const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const FloorLootLayer = preload("res://game/presentation/arena/floor_loot_layer.gd")

signal picked(floor_id: int)

var _arena: Node2D
var _layer: FloorLootLayer
## The free arena area of the HUD; nothing outside it is clickable.
var _zone: Control
var _enabled := false
var _hovered := -1


func _init() -> void:
	name = "FloorLootPicker"
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(_hover.bind(-1))


func bind(arena: Node2D, layer: FloorLootLayer, zone: Control) -> void:
	_arena = arena
	_layer = layer
	_zone = zone


func set_enabled(enabled: bool) -> void:
	if enabled != _enabled:
		_enabled = enabled
		refresh()


## The floor or the camera changed: drop a stale hover and redraw it in its new place.
func refresh() -> void:
	if _hovered >= 0 and (not _enabled or _layer.hit_rect(_hovered).size == Vector2.ZERO):
		_hovered = -1
	queue_redraw()


func hovered_id() -> int:
	return _hovered


## The text shown for the hovered item; empty without one.
func hover_text() -> String:
	if _hovered < 0:
		return ""
	var quality := _layer.quality_of(_hovered)
	return _layer.item_name(_hovered) + ("" if quality.is_empty() else "  ·  " + quality.capitalize())


## Clickable rectangle of an item in this control's coordinates.
func screen_rect(floor_id: int) -> Rect2:
	var local := _layer.hit_rect(floor_id)
	return _arena.transform * local if local.size != Vector2.ZERO else Rect2()


func item_under(point: Vector2) -> int:
	if not _enabled or _arena == null or not _arena.is_visible_in_tree() or _layer.count() == 0:
		return -1
	if _zone != null and not _zone.get_global_rect().has_point(get_global_transform() * point):
		return -1
	return _layer.item_at(_arena.transform.affine_inverse() * point)


func _has_point(point: Vector2) -> bool:
	return item_under(point) >= 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(item_under((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
			return
		var id := item_under(button.position)
		if id >= 0:
			accept_event()
			picked.emit(id)


func _hover(floor_id: int) -> void:
	if floor_id != _hovered:
		_hovered = floor_id
		queue_redraw()


func _draw() -> void:
	if _hovered < 0:
		return
	var area := screen_rect(_hovered)
	var tint: Color = GearIcon.QUALITY_TINTS.get(_layer.quality_of(_hovered), VoidTokens.INK)
	draw_rect(area.grow(1.0), tint.lightened(0.35), false, 2.0)
	var font := get_theme_font(&"font", &"Label")
	var font_size := VoidTokens.FONT_SMALL + 4
	var text := hover_text()
	var extent := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) + Vector2(20.0, 10.0)
	var at := Vector2(area.get_center().x - extent.x * 0.5, area.position.y - extent.y - 6.0)
	if at.y < 4.0:
		at.y = area.end.y + 6.0
	at.x = clampf(at.x, 4.0, maxf(4.0, size.x - extent.x - 4.0))
	draw_style_box(GearIcon.frame_box(Color("0d121a"), tint, 8, 2), Rect2(at, extent))
	draw_string(font, at + Vector2(10.0, 5.0 + font.get_ascent(font_size)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, VoidTokens.INK)
