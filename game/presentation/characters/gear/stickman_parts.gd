extends RefCounted
## Original placeholder stickman geometry. Rig transforms and gameplay-independent pose logic live elsewhere.

const _INK := Color("101218")
const _SLATE := Color("8d929d")
const _BONE := Color("e8e4dc")
const _WARRIOR := Color("d9a441")
const _MAGE := Color("5fa8ff")
const _ICE := Color("b8ddff")


class StickLink extends Node2D:
	var length: float = 12.0
	var thickness: float = 7.0

	func _draw() -> void:
		var end := Vector2(length, 0.0)
		draw_line(Vector2.ZERO, end, Color("080a0f"), thickness + 2.0, true)
		draw_line(Vector2.ZERO, end, _INK, thickness, true)
		draw_line(Vector2(0.0, -1.5), Vector2(length, -1.5), _SLATE, 1.0, true)
		for point: Vector2 in [Vector2.ZERO, end]:
			draw_circle(point, thickness * 0.5 + 1.0, Color("080a0f"))
			draw_circle(point, thickness * 0.5, _INK)
			draw_circle(point + Vector2(-0.8, -1.0), 0.55, _SLATE)


class GearGlyph extends Node2D:
	var class_id: StringName = &"warrior"
	var slot: StringName = &"helmet"

	func _draw() -> void:
		if slot == &"helmet":
			_draw_head_gear()
		elif slot == &"body":
			_draw_body_gear()

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var result := points.duplicate()
		if not result.is_empty():
			result.append(result[0])
		return result

	func _draw_head_gear() -> void:
		if class_id == &"warrior":
			var cap := PackedVector2Array([
				Vector2(-8.0, -3.0), Vector2(-7.0, -10.0), Vector2(-2.0, -13.0),
				Vector2(5.0, -12.0), Vector2(9.0, -7.0), Vector2(8.0, -1.0),
				Vector2(3.0, -4.0), Vector2(-2.0, -3.0)
			])
			draw_colored_polygon(cap, _WARRIOR)
			draw_polyline(_closed(cap), _INK, 2.2, true)
			draw_line(Vector2(-6.0, -2.0), Vector2(8.0, -2.0), _INK, 2.0, true)
			draw_line(Vector2(1.0, -10.0), Vector2(5.0, -9.0), Color("f4c766"), 1.1, true)
		else:
			var hood := PackedVector2Array([
				Vector2(-8.0, 1.0), Vector2(-9.0, -5.0), Vector2(-5.0, -11.0),
				Vector2(1.0, -14.0), Vector2(8.0, -10.0), Vector2(11.0, -4.0),
				Vector2(7.0, 3.0), Vector2(5.0, -2.0), Vector2(-2.0, -4.0)
			])
			draw_colored_polygon(hood, _INK)
			draw_polyline(_closed(hood), _MAGE, 1.8, true)
			draw_line(Vector2(-7.0, -4.0), Vector2(-4.0, -9.0), _ICE, 1.0, true)

	func _draw_body_gear() -> void:
		if class_id == &"warrior":
			var pauldron := PackedVector2Array([
				Vector2(2.0, -4.0), Vector2(7.0, -7.0), Vector2(13.0, -4.0),
				Vector2(14.0, 1.0), Vector2(10.0, 5.0), Vector2(4.0, 3.0)
			])
			draw_colored_polygon(pauldron, _WARRIOR)
			draw_polyline(_closed(pauldron), _INK, 2.0, true)
			draw_line(Vector2(7.0, -3.0), Vector2(11.0, -2.0), Color("f4c766"), 1.1, true)
			draw_line(Vector2(-3.0, 3.0), Vector2(4.0, 10.0), _WARRIOR, 1.4, true)
		else:
			var mantle := PackedVector2Array([
				Vector2(-6.0, -4.0), Vector2(-1.0, -7.0), Vector2(5.0, -5.0),
				Vector2(9.0, 1.0), Vector2(5.0, 8.0), Vector2(-5.0, 7.0),
				Vector2(-9.0, 2.0)
			])
			draw_colored_polygon(mantle, _INK)
			draw_polyline(_closed(mantle), _MAGE, 1.8, true)
			draw_line(Vector2(-2.0, -3.0), Vector2(2.0, 4.0), _ICE, 1.0, true)


class HeadGlyph extends Node2D:
	var class_id: StringName = &"warrior"

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 8.2, Color("080a0f"))
		draw_circle(Vector2.ZERO, 7.1, _INK)
		var face := PackedVector2Array([
			Vector2(-3.0, -4.0), Vector2(3.0, -4.0), Vector2(6.0, -1.0),
			Vector2(5.0, 4.0), Vector2(1.0, 6.0), Vector2(-4.0, 3.0)
		])
		draw_colored_polygon(face, _BONE)
		draw_circle(Vector2(3.2, -0.5), 0.8, _INK)


class WeaponGlyph extends Node2D:
	var class_id: StringName = &"warrior"

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var result := points.duplicate()
		if not result.is_empty():
			result.append(result[0])
		return result

	func _draw() -> void:
		if class_id == &"warrior":
			var blade := PackedVector2Array([
				Vector2(-2.0, -2.0), Vector2(4.0, -26.0), Vector2(8.0, -32.0),
				Vector2(8.0, -24.0), Vector2(2.0, 1.0)
			])
			draw_colored_polygon(blade, _WARRIOR)
			draw_polyline(_closed(blade), _INK, 1.8, true)
			draw_line(Vector2(-4.0, -1.0), Vector2(5.0, 2.0), _INK, 3.2, true)
			draw_line(Vector2(1.0, 1.0), Vector2(-3.0, 7.0), _INK, 3.5, true)
			draw_line(Vector2(1.0, 1.0), Vector2(-2.0, 6.0), _WARRIOR, 1.1, true)
		else:
			draw_line(Vector2(0.0, 0.0), Vector2(3.0, -14.0), Color("080a0f"), 5.0, true)
			var crystal := PackedVector2Array([
				Vector2(3.0, -20.0), Vector2(7.0, -16.0), Vector2(4.0, -10.0),
				Vector2(0.0, -13.0), Vector2(0.0, -18.0)
			])
			draw_line(Vector2(0.0, 0.0), Vector2(3.0, -14.0), _MAGE, 2.1, true)
			draw_colored_polygon(crystal, _MAGE)
			draw_polyline(_closed(crystal), _INK, 1.6, true)
			draw_line(Vector2(2.0, -19.0), Vector2(4.0, -15.0), _ICE, 1.2, true)


class FootGlyph extends Node2D:
	var direction: float = 1.0

	func _draw() -> void:
		var heel := Vector2.ZERO
		var toe := Vector2(direction * 7.0, 2.0)
		draw_line(heel, toe, Color("080a0f"), 7.0, true)
		draw_line(heel, toe, _INK, 5.0, true)
		draw_line(heel + Vector2(0.0, -1.3), toe + Vector2(0.0, -1.3), _SLATE, 0.8, true)
