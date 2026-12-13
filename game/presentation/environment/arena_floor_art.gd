extends RefCounted
## Placeholder floor drawing strategy. No actor or simulation references.
const _FLOOR_PATH: String = "res://assets/tiles/arena_floor/arena_floor.svg"
var _floor: Texture2D


func load_texture() -> void:
	if ResourceLoader.exists(_FLOOR_PATH):
		_floor = load(_FLOOR_PATH) as Texture2D


func draw(canvas: CanvasItem, rect: Rect2) -> void:
	if _floor != null:
		canvas.draw_texture_rect(_floor, rect, true)
	else:
		canvas.draw_rect(rect, Color("1d212b"))
	canvas.draw_rect(rect, Color("c9a227"), false, 3.0)
