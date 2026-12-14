@tool
class_name RigArmorGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

@export var part: StringName = &"body"
var look: GearDisplay.Entry

func _draw() -> void:
	var tier: int = 0 if look == null else look.tier
	match part:
		&"body":
			_draw_body(tier)
		&"shoulder":
			_draw_shoulder(tier)
		&"arm":
			_draw_bracer(tier)
		&"leg":
			_draw_greave(tier)

func _fill(tier: int) -> Color:
	if tier == 0:
		return Color("485066") if class_id == &"mage" else Color("3d4556")
	return look.primary

func _under(tier: int) -> Color:
	if tier == 0:
		return CLOTH_BLUE_DEEP if class_id == &"mage" else Color("2a303c")
	return look.secondary

func _trim(tier: int) -> Color:
	if tier == 0:
		return VoidTokens.MAGE_ACCENT if class_id == &"mage" else VoidTokens.GOLD_DEEP
	return look.accent

func _draw_body(tier: int) -> void:
	var mage: bool = class_id == &"mage"
	var fill: Color = CLOTH_BLUE if (mage and tier == 0) else _fill(tier)
	var under: Color = _under(tier)
	var trim: Color = _trim(tier)
	if mage:
		# Robe skirt flaps hang over the thighs and swing with the torso.
		plate(PackedVector2Array([
			Vector2(-2.4, -2.5), Vector2(3.6, -2.5), Vector2(7.4, 8.0), Vector2(3.0, 6.2), Vector2(0.2, 9.8), Vector2(-2.0, 5.0),
		]), under)
		plate(PackedVector2Array([
			Vector2(-1.0, -2.5), Vector2(-5.6, -2.5), Vector2(-9.4, 8.6), Vector2(-5.0, 6.4), Vector2(-3.4, 10.0),
		]), under)
	plate(PackedVector2Array([
		Vector2(-5.6, -1.4), Vector2(-6.4, -13.2), Vector2(-3.4, -17.2), Vector2(3.6, -17.2),
		Vector2(6.8, -13.4), Vector2(5.6, -1.4),
	]), fill)
	draw_colored_polygon(PackedVector2Array([Vector2(-5.8, -4.2), Vector2(5.8, -4.2), Vector2(5.6, -1.4), Vector2(-5.6, -1.4)]), under)
	draw_polyline(PackedVector2Array([Vector2(-5.8, -4.2), Vector2(5.8, -4.2)]), VoidTokens.OUTLINE, 0.8, true)
	draw_rect(Rect2(Vector2(1.4, -4.6), Vector2(3.0, 3.6)), trim, true)
	match tier:
		0:
			draw_line(Vector2(-5.0, -12.0), Vector2(4.8, -5.0), trim, 1.1, true)
		1:
			plate(PackedVector2Array([Vector2(-4.6, -11.5), Vector2(-0.8, -12.2), Vector2(-1.2, -8.4), Vector2(-4.8, -8.0)]), look.accent.darkened(0.1), 0.8)
			plate(PackedVector2Array([Vector2(1.0, -9.6), Vector2(4.6, -10.4), Vector2(4.4, -6.2), Vector2(0.8, -6.6)]), look.accent.darkened(0.25), 0.8)
			draw_line(Vector2(-3.8, -9.8), Vector2(-1.8, -9.9), look.secondary, 0.6, true)
			draw_line(Vector2(-5.0, -15.4), Vector2(4.6, -6.4), look.secondary, 1.2, true)
		2:
			plate(PackedVector2Array([Vector2(-5.2, -5.6), Vector2(-6.0, -13.0), Vector2(-3.2, -16.4), Vector2(3.4, -16.4), Vector2(6.4, -13.2), Vector2(5.2, -5.6), Vector2(0.0, -4.6)]), fill.lightened(0.08), 1.0)
			draw_line(Vector2(0.4, -15.8), Vector2(0.2, -6.0), look.accent, 1.0, true)
			draw_line(Vector2(-5.2, -10.4), Vector2(5.4, -10.4), look.secondary, 0.9, true)
			for p: Vector2 in [Vector2(-3.6, -13.4), Vector2(4.2, -13.4), Vector2(-3.8, -7.4), Vector2(4.0, -7.4)]:
				draw_circle(p, 0.8, look.accent, true, -1.0, true)
		3:
			plate(PackedVector2Array([Vector2(-5.6, -5.4), Vector2(-6.8, -13.4), Vector2(-3.4, -17.6), Vector2(3.8, -17.6), Vector2(7.2, -13.6), Vector2(5.6, -5.4), Vector2(0.0, -3.8)]), fill, 1.0)
			var seam: PackedVector2Array = PackedVector2Array([Vector2(0.2, -16.8), Vector2(-1.8, -11.0), Vector2(0.6, -7.2), Vector2(0.2, -4.6)])
			draw_polyline(seam, Color(look.accent.r, look.accent.g, look.accent.b, 0.32), 3.0, true)
			draw_polyline(seam, look.accent, 1.0, true)
			draw_line(Vector2(-5.6, -11.6), Vector2(-1.8, -11.0), look.accent, 0.8, true)
			draw_line(Vector2(5.8, -11.6), Vector2(0.6, -9.6), look.accent, 0.8, true)
			draw_circle(Vector2(0.6, -9.2), 1.5, look.accent.lightened(0.4), true, -1.0, true)

func _draw_shoulder(tier: int) -> void:
	if tier == 0:
		if class_id == &"mage":
			plate(PackedVector2Array([Vector2(-4.2, 1.4), Vector2(-3.6, -3.4), Vector2(2.0, -4.6), Vector2(4.6, 0.0), Vector2(3.4, 3.6)]), CLOTH_BLUE, 0.9)
		return
	var fill: Color = look.primary
	var trim: Color = look.accent
	match tier:
		1:
			plate(PackedVector2Array([Vector2(-4.4, 2.0), Vector2(-3.6, -3.6), Vector2(1.6, -4.8), Vector2(4.8, -0.6), Vector2(3.8, 3.8)]), fill, 0.9)
			draw_line(Vector2(-2.6, -2.4), Vector2(2.6, -0.4), look.secondary, 0.8, true)
		2:
			plate(PackedVector2Array([Vector2(-5.2, 2.4), Vector2(-4.6, -4.4), Vector2(2.0, -6.0), Vector2(6.0, -1.0), Vector2(5.0, 4.4)]), fill, 1.0)
			plate(PackedVector2Array([Vector2(-4.4, 4.6), Vector2(4.6, 4.6), Vector2(3.8, 8.0), Vector2(-3.6, 8.0)]), fill.darkened(0.15), 0.9)
			draw_circle(Vector2(0.4, -1.8), 0.8, trim, true, -1.0, true)
		3:
			plate(PackedVector2Array([Vector2(-5.6, 2.6), Vector2(-5.2, -4.6), Vector2(-1.0, -11.0), Vector2(2.6, -5.8), Vector2(6.8, -1.0), Vector2(5.2, 4.8)]), fill, 1.0)
			plate(PackedVector2Array([Vector2(-4.6, 5.0), Vector2(4.8, 5.0), Vector2(3.8, 9.0), Vector2(-3.4, 9.0)]), look.secondary, 0.9)
			draw_polyline(PackedVector2Array([Vector2(-3.8, -3.0), Vector2(-1.0, -8.4), Vector2(2.0, -3.0)]), trim, 1.0, true)

func _draw_bracer(tier: int) -> void:
	var trim: Color = _trim(tier)
	if tier == 0:
		draw_line(Vector2(-2.6, 6.2), Vector2(2.6, 6.2), trim, 1.3, true)
		return
	var fill: Color = look.primary
	plate(PackedVector2Array([Vector2(-3.4, 2.0), Vector2(3.4, 2.0), Vector2(3.9, 8.8), Vector2(-3.9, 8.8)]), fill, 0.9)
	draw_line(Vector2(-3.6, 5.4), Vector2(3.6, 5.4), look.secondary if tier != 3 else look.accent, 0.8, true)

func _draw_greave(tier: int) -> void:
	var trim: Color = _trim(tier)
	if tier == 0:
		draw_line(Vector2(-3.0, 12.0), Vector2(3.0, 12.0), trim, 1.3, true)
		return
	var fill: Color = look.primary
	plate(PackedVector2Array([Vector2(-3.4, 3.0), Vector2(3.4, 3.0), Vector2(4.0, 9.0), Vector2(3.2, 14.6), Vector2(-3.2, 14.6), Vector2(-4.0, 9.0)]), fill, 0.9)
	if tier >= 2:
		plate(PackedVector2Array([Vector2(-3.4, -3.6), Vector2(3.8, -3.8), Vector2(5.4, 0.8), Vector2(0.4, 3.4), Vector2(-3.8, 1.0)]), fill.lightened(0.06), 0.9)
	if tier == 3:
		draw_line(Vector2(0.4, 4.0), Vector2(0.4, 13.4), look.accent, 0.9, true)
	else:
		draw_line(Vector2(-3.6, 9.0), Vector2(3.6, 9.0), look.secondary, 0.8, true)
