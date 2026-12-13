extends Node2D
## Static arena markings stay on a separate canvas item while actors move above them.

const FLOOR := preload("res://assets/tiles/arena_floor/arena_floor.svg")
var _bounds := Rect2()


func set_bounds(bounds: Rect2) -> void:
	if bounds != _bounds:
		_bounds = bounds
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(FLOOR, _bounds, true)
	draw_rect(_bounds, Color("605034"), false, 3.0)
	draw_rect(_bounds.grow(-8.0), Color(0.55, 0.40, 0.23, 0.43), false, 1.0)
	var center := _bounds.get_center()
	var radius := minf(_bounds.size.x, _bounds.size.y) * 0.31
	var brass := Color(0.76, 0.50, 0.24, 0.31)
	draw_arc(center, radius, 0, TAU, 80, brass, 2.0, true)
	draw_arc(center, radius - 13.0, 0, TAU, 80, brass, 1.0, true)
	draw_arc(center, radius * 0.48, 0, TAU, 64, brass, 1.0, true)
	for index: int in range(12):
		var ray := Vector2.from_angle(TAU * index / 12.0)
		draw_line(center + ray * (radius - 13.0), center + ray * (radius + 6.0), brass, 1.5, true)
	for x: float in [_bounds.position.x + 24.0, _bounds.end.x - 24.0]:
		for y: float in [_bounds.position.y + 24.0, _bounds.end.y - 24.0]:
			var anchor := Vector2(x, y)
			draw_circle(anchor, 18.0, Color(0.34, 0.18, 0.42, 0.20), true, -1.0, true)
			draw_circle(anchor, 5.0, Color(0.62, 0.35, 0.68, 0.55), true, -1.0, true)
