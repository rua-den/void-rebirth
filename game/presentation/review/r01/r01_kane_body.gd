extends "res://game/presentation/characters/live/live_equipment_rig.gd"
## Register actual R01 face and core pixels onto the existing animated body.
## Stock limbs, separate equipment, motion library, mount/impact timing stay live.
const SOURCE := preload("res://assets/review/r01/kane-candidate.png")
const HEAD_UV := Rect2(369, 162, 325, 332)
const CORE_UV := Rect2(487, 532, 42, 53)
var _head_points := PackedVector2Array()
var _head_uv := PackedVector2Array()

func _ready() -> void:
	super._ready()
	for i in 64:
		var dir := Vector2.from_angle(TAU * i / 64.0)
		_head_points.append(dir * (Motion.HEAD_RADIUS + 1.0))
		_head_uv.append((HEAD_UV.get_center() + dir * HEAD_UV.size * 0.5) / SOURCE.get_size())

func _draw() -> void:
	super._draw()
	if _pose.is_empty() or _head_points.is_empty():
		return
	var facing := Transform2D(Vector2(-1 if _left else 1, 0), Vector2.DOWN, Vector2.ZERO)
	draw_set_transform_matrix(facing * Transform2D(0.0, Vector2(_pose["head"])))
	draw_colored_polygon(_head_points, Color.WHITE, _head_uv, SOURCE)
	var hip: Vector2 = _pose["hip"]
	var neck: Vector2 = _pose["neck"]
	var at := hip.lerp(neck, 0.72)
	draw_set_transform_matrix(facing * Transform2D((neck - hip).angle() + PI / 2, at))
	draw_texture_rect_region(SOURCE, Rect2(-5.3, -6.7, 10.6, 13.4), CORE_UV)
	draw_set_transform_matrix(Transform2D.IDENTITY)
