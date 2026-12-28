extends Node2D
## Two snapshot-backed rectangles. No drawing timer or extrapolated boundary.

const EDGE := Color("ffdba9")
const INK := Color("1a1029")
var current: Rect2
var future: Rect2


func project(active: ImpactShape, preview: ImpactShape) -> void:
	var now_rect := _rect(active)
	var next_rect := _rect(preview)
	if now_rect != current or next_rect != future:
		current = now_rect
		future = next_rect
		queue_redraw()


static func _rect(shape: ImpactShape) -> Rect2:
	if shape == null or shape.kind != ImpactShape.Kind.OUTSIDE_RECT:
		return Rect2()
	var half := shape.rect_half_extents()
	return Rect2(shape.center - half, half * 2.0)


func _draw() -> void:
	if current.has_area():
		_outline(current, false)
	if future.has_area() and future != current:
		_outline(future, true)


func _outline(rect: Rect2, dashed: bool) -> void:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var axis := a.direction_to(b)
		var inside := axis.orthogonal() * -1.0
		var length := a.distance_to(b)
		var segments := maxi(1, int(length / 42.0))
		if not dashed:
			draw_line(a, b, INK, 8.0, true)
			draw_line(a, b, EDGE, 3.0, true)
		for j in segments:
			var p := a.lerp(b, (j + 0.5) / segments)
			if dashed:
				draw_line(p - axis * 8.0, p + axis * 8.0, Color(EDGE, 0.76), 2.8, true)
			else:
				draw_line(p - inside * 9.0 - axis * 7.0, p - inside * 20.0 + axis * 5.0,
					Color(EDGE, 0.28), 2.5, true)
				draw_polyline(PackedVector2Array([p - axis * 6.0, p + inside * 9.0,
					p + axis * 6.0]), EDGE, 2.8, true)
