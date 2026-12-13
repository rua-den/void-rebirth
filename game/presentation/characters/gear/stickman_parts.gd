extends RefCounted
## Original articulated armor drawn at the rig's existing joint scale.

const INK := Color("0a0c14")
const STEEL := Color("78879b")
const SILVER := Color("d8e0e8")
const GOLD := Color("e5ac54")
const EMBER := Color("ffcb77")
const RED := Color("831e39")
const BLUE := Color("5374c4")
const ICE := Color("9be9ff")
const CLOTH := Color("272448")


const ATLAS_PATH := "res://assets/characters/rig/armor_atlas.png"
const ATLAS_LAYOUT := "res://assets/characters/rig/armor_layout.tres"
const ATLAS_COLUMNS := 8
const ATLAS_CELL := 96
const ATLAS_RASTER_SCALE := 2
const ATLAS_ORIGIN := Vector2(36, 44)
const ATLAS_PARTS: Array[StringName] = [
	&"Mantle", &"Torso", &"BackThigh", &"BackCalf", &"BackFoot", &"FrontThigh", &"FrontCalf", &"FrontFoot",
	&"BackUpperArm", &"BackForearm", &"FrontUpperArm", &"FrontForearm", &"WeaponGear", &"BodyGear", &"Head", &"HelmetGear",
]


static func atlas_slot(part: StringName, class_id: StringName) -> int:
	var slot := ATLAS_PARTS.find(part)
	if slot < 0:
		return -1
	return slot + ATLAS_PARTS.size() if class_id == &"mage" else slot


static func atlas_region(slot: int) -> Rect2:
	var size := Vector2.ONE * ATLAS_CELL * ATLAS_RASTER_SCALE
	var cell := Vector2(slot % ATLAS_COLUMNS, floori(float(slot) / ATLAS_COLUMNS))
	return Rect2(cell * size, size)


class Glyph extends Node2D:
	var atlas: Texture2D
	var atlas_source := Rect2()
	var atlas_destination := Rect2()

	func _draw() -> void:
		if atlas != null:
			draw_texture_rect_region(atlas, atlas_destination, atlas_source)
		else:
			_draw_shape()

	func _draw_shape() -> void:
		pass

	func plate(points: PackedVector2Array, fill: Color, width: float = 1.2) -> void:
		draw_colored_polygon(points, fill)
		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, INK, width, true)


class StickLink extends Glyph:
	var length: float = 12.0
	var thickness: float = 7.0
	var accent: Color = GOLD

	func _draw_shape() -> void:
		var half := thickness * 0.5
		var tip := Vector2(length, 0)
		draw_line(Vector2.ZERO, tip, INK, thickness + 1.8, true)
		draw_circle(Vector2.ZERO, half, INK, true, -1.0, true)
		draw_circle(tip, half - 0.2, INK, true, -1.0, true)
		plate(PackedVector2Array([
			Vector2(0, -half * 0.52), Vector2(2, -half), Vector2(length * 0.76, -half * 0.86),
			Vector2(length, -half * 0.25), Vector2(length - 1, half * 0.56), Vector2(2, half * 0.72),
		]), accent.darkened(0.66), 0.9)
		draw_line(Vector2(2, -half * 0.55), Vector2(length * 0.73, -half * 0.48), accent.darkened(0.13), 0.8, true)


class MantleGlyph extends Glyph:
	var class_id: StringName = &"warrior"

	func _draw_shape() -> void:
		var mage := class_id == &"mage"
		var cloth := CLOTH if mage else RED
		var hem := BLUE if mage else GOLD
		plate(PackedVector2Array([
			Vector2(-4, -2), Vector2(3, 7), Vector2(-5, 23), Vector2(-6, 35),
			Vector2(-14, 31), Vector2(-21, 35), Vector2(-17, 21), Vector2(-15, 7),
		]), cloth, 1.6)
		draw_polyline(PackedVector2Array([Vector2(-7, 6), Vector2(-13, 16), Vector2(-16, 29)]), cloth.lightened(0.31), 1.5, true)
		draw_polyline(PackedVector2Array([Vector2(-19, 31), Vector2(-14, 27), Vector2(-7, 31)]), hem, 1.05, true)


class GearGlyph extends Glyph:
	var class_id: StringName = &"warrior"
	var slot: StringName = &"helmet"

	func _draw_shape() -> void:
		if slot == &"helmet":
			_draw_head_gear()
		else:
			_draw_body_gear()

	func _draw_head_gear() -> void:
		if class_id == &"warrior":
			plate(PackedVector2Array([
				Vector2(-9, -3), Vector2(-8, -10), Vector2(-3, -14), Vector2(2, -12),
				Vector2(8, -13), Vector2(11, -7), Vector2(5, -8), Vector2(1, -4),
				Vector2(-2, -6), Vector2(-6, 1),
			]), SILVER)
			draw_polyline(PackedVector2Array([Vector2(-6, -7), Vector2(-2, -11), Vector2(3, -9)]), Color.WHITE, 0.9, true)
			draw_line(Vector2(-7, -1), Vector2(8, -1), GOLD, 1.2, true)
		else:
			plate(PackedVector2Array([
				Vector2(-10, 3), Vector2(-10, -5), Vector2(-5, -12), Vector2(1, -14),
				Vector2(9, -10), Vector2(11, -4), Vector2(7, 4), Vector2(6, -3), Vector2(1, -7),
				Vector2(-4, -3), Vector2(-5, 5),
			]), CLOTH)
			draw_polyline(PackedVector2Array([Vector2(-8, -3), Vector2(-4, -10), Vector2(1, -12), Vector2(8, -8)]), BLUE, 1.15, true)

	func _draw_body_gear() -> void:
		var mage := class_id == &"mage"
		var accent := BLUE if mage else GOLD
		var armor := CLOTH if mage else Color("303746")
		plate(PackedVector2Array([
			Vector2(-9, 0), Vector2(-3, -3), Vector2(7, -3), Vector2(12, 2),
			Vector2(7, 11), Vector2(3, 18), Vector2(-5, 17), Vector2(-7, 8),
		]), armor, 1.4)
		plate(PackedVector2Array([
			Vector2(3, -3), Vector2(10, -5), Vector2(15, -1), Vector2(14, 3), Vector2(8, 7), Vector2(5, 3),
		]), accent.darkened(0.24))
		draw_polyline(PackedVector2Array([Vector2(-6, 1), Vector2(-1, 5), Vector2(3, 11), Vector2(8, 7)]), accent, 1.1, true)
		draw_line(Vector2(-4, 15), Vector2(4, 16), accent, 1.7, true)
		draw_circle(Vector2(3, 6), 1.9, ICE if mage else EMBER, true, -1.0, true)


class HeadGlyph extends Glyph:
	var class_id: StringName = &"warrior"

	func _draw_shape() -> void:
		draw_circle(Vector2.ZERO, 7.7, INK, true, -1.0, true)
		var accent := ICE if class_id == &"mage" else EMBER
		draw_line(Vector2(1.4, 1.7), Vector2(4.7, 1.0), accent, 1.5, true)
		draw_line(Vector2(-1, 5.3), Vector2(2, 6.0), STEEL.darkened(0.42), 0.8, true)


class WeaponGlyph extends Glyph:
	const BLADE_TIP := Vector2(7, -38)
	const STAFF_TIP := Vector2(2, -29)
	var class_id: StringName = &"warrior"

	func _draw_shape() -> void:
		if class_id == &"warrior":
			plate(PackedVector2Array([
				Vector2(-2, 1), Vector2(-2, -24), BLADE_TIP, Vector2(11, -28), Vector2(5, -2),
			]), STEEL, 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(1, -4), Vector2(1, -23), BLADE_TIP, Vector2(8, -25)]), SILVER)
			draw_line(Vector2(-6, 0), Vector2(8, 3), INK, 4.8, true)
			draw_line(Vector2(-6, -1), Vector2(8, 2), GOLD, 2.3, true)
			draw_line(Vector2(1, 1), Vector2(-1, 9), INK, 4.0, true)
			draw_circle(Vector2(-1, 9), 1.7, GOLD, true, -1.0, true)
		else:
			draw_line(Vector2(-2, 10), Vector2(3, -24), INK, 4.9, true)
			draw_line(Vector2(-2, 9), Vector2(3, -22), STEEL, 2.1, true)
			plate(PackedVector2Array([
				Vector2(-4, -20), STAFF_TIP, Vector2(9, -23), Vector2(8, -16), Vector2(2, -12), Vector2(-3, -15),
			]), BLUE, 1.5)
			draw_colored_polygon(PackedVector2Array([STAFF_TIP, Vector2(8, -22), Vector2(2, -14), Vector2(0, -20)]), ICE)
			draw_line(Vector2(0, -10), Vector2(6, -9), GOLD, 1.5, true)


class FootGlyph extends Glyph:
	var direction: float = 1.0
	var accent: Color = GOLD

	func _draw_shape() -> void:
		plate(PackedVector2Array([
			Vector2(-2 * direction, -3), Vector2(3 * direction, -2), Vector2(8 * direction, 1),
			Vector2(8 * direction, 4), Vector2(-2 * direction, 4),
		]), Color("293040"), 1.1)
		draw_line(Vector2(3 * direction, 0), Vector2(7 * direction, 2), accent, 0.8, true)
