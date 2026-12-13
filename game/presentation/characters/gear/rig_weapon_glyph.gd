@tool
class_name RigWeaponGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

var look: GearDisplay.Entry
## Cast/strike energy 0..1, set by the rig; brightens the crystal or blade.
var charge: float = 0.0
var phase: float = 0.0

## Strength multiplier of the staff-head halo: the tier-3 orb is calmer so it does not wash out the hood.
func halo_scale() -> float:
	return 0.55 if look != null and look.tier == 3 else 1.0

func tip_offset() -> Vector2:
	return Vector2(tip_length(), 0.0)

func tip_length() -> float:
	var tier: int = 0 if look == null else look.tier
	if class_id == &"mage":
		return 31.0 + 2.0 * float(tier)
	return 26.0 + 2.5 * float(maxi(tier - 1, 0)) + (1.0 if tier == 3 else 0.0)

func _draw() -> void:
	if class_id == &"mage":
		_draw_staff()
	else:
		_draw_sword()

func _draw_sword() -> void:
	var tier: int = 0 if look == null else look.tier
	var length: float = tip_length()
	var steel: Color = Color("aeb7c4") if tier == 0 else look.primary
	var guard: Color = VoidTokens.GOLD_DEEP if tier == 0 else look.secondary
	var edge: Color = SILVER if tier == 0 else look.accent
	draw_line(Vector2(-5.0, 0.0), Vector2(3.2, 0.0), VoidTokens.OUTLINE, 4.2, true)
	draw_line(Vector2(-4.4, 0.0), Vector2(3.0, 0.0), Color("5a4630"), 2.2, true)
	draw_circle(Vector2(-5.6, 0.0), 2.2, VoidTokens.OUTLINE, true, -1.0, true)
	draw_circle(Vector2(-5.6, 0.0), 1.3, guard, true, -1.0, true)
	if tier == 2:
		draw_arc(Vector2(-0.8, 0.0), 5.2, -1.2, 1.2, 8, VoidTokens.OUTLINE, 3.2, true)
		draw_arc(Vector2(-0.8, 0.0), 5.2, -1.2, 1.2, 8, guard, 1.4, true)
	draw_line(Vector2(3.4, -5.2), Vector2(3.4, 5.2), VoidTokens.OUTLINE, 4.4, true)
	draw_line(Vector2(3.4, -4.6), Vector2(3.4, 4.6), guard, 2.2, true)
	match tier:
		0:
			plate(PackedVector2Array([Vector2(4.4, -2.0), Vector2(length - 6.0, -2.2), Vector2(length, 0.0), Vector2(length - 6.0, 2.2), Vector2(4.4, 2.0)]), steel, 1.0)
			draw_line(Vector2(6.0, 0.0), Vector2(length - 4.5, 0.0), edge, 0.9, true)
		1:
			plate(PackedVector2Array([
				Vector2(4.4, -2.1), Vector2(10.0, -2.3), Vector2(13.0, -1.5), Vector2(17.0, -2.4), Vector2(length - 5.0, -2.2),
				Vector2(length, 0.4), Vector2(length - 6.0, 2.3), Vector2(19.0, 2.0), Vector2(15.5, 2.8), Vector2(11.0, 1.8), Vector2(4.4, 2.1),
			]), steel, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(8.0, -2.0), Vector2(12.0, -2.2), Vector2(11.0, 0.6), Vector2(7.5, 0.8)]), look.secondary)
			draw_colored_polygon(PackedVector2Array([Vector2(17.0, 0.4), Vector2(22.0, 0.0), Vector2(21.0, 2.2), Vector2(16.0, 2.0)]), look.secondary)
			draw_line(Vector2(6.0, -0.4), Vector2(length - 5.0, -0.2), look.accent, 0.7, true)
		2:
			plate(PackedVector2Array([
				Vector2(4.4, -1.8), Vector2(12.0, -2.6), Vector2(20.0, -3.8), Vector2(length - 0.6, -3.4), Vector2(length + 1.0, -0.4),
				Vector2(length - 4.0, 2.8), Vector2(18.0, 3.8), Vector2(10.0, 2.8), Vector2(4.4, 2.0),
			]), steel, 1.0)
			draw_line(Vector2(7.0, -0.2), Vector2(length - 1.5, -1.6), SILVER, 1.0, true)
		3:
			var blade: PackedVector2Array = PackedVector2Array([
				Vector2(4.4, -2.2), Vector2(10.0, -3.4), Vector2(14.0, -3.0), Vector2(18.0, -4.4), Vector2(23.0, -3.4),
				Vector2(length - 5.0, -3.4), Vector2(length + 1.0, 0.0), Vector2(length - 5.0, 2.8), Vector2(4.4, 2.2),
			])
			glow(Vector2(length * 0.55, 0.0), length * 0.42, look.accent, 0.8 + charge)
			plate(blade, look.primary, 1.0)
			draw_polyline(PackedVector2Array([Vector2(6.0, 2.0), Vector2(length - 5.0, 2.6), Vector2(length, 0.0)]), look.accent, 1.2, true)
			draw_line(Vector2(7.0, -0.6), Vector2(length - 7.0, -0.6), look.secondary, 1.0, true)
	if charge > 0.0 and tier < 3:
		draw_line(Vector2(5.0, 0.0), Vector2(length, 0.0), Color(1.0, 0.95, 0.8, 0.5 * charge), 2.0, true)

func _draw_staff() -> void:
	var tier: int = 0 if look == null else look.tier
	var top: float = tip_length()
	var wood: Color = Color("6a5438")
	var crystal: Color = VoidTokens.MAGE_ACCENT
	var core: Color = VoidTokens.MAGE_GLOW
	var butt: float = -15.0
	match tier:
		1:
			wood = look.primary.darkened(0.25)
			crystal = Color("6a7ea8")
			core = Color("b8c8e8")
		2:
			wood = Color("5a4630")
		3:
			wood = Color("2c2646")
			crystal = look.secondary.lightened(0.55)
			core = look.accent
	var shaft_top: float = top - 8.0
	draw_line(Vector2(butt, 0.0), Vector2(shaft_top, 0.0), VoidTokens.OUTLINE, 4.6, true)
	draw_line(Vector2(butt + 0.6, 0.0), Vector2(shaft_top, 0.0), wood, 2.6, true)
	draw_line(Vector2(butt + 2.0, -0.7), Vector2(shaft_top - 1.0, -0.7), wood.lightened(0.25), 0.7, true)
	var head: Vector2 = Vector2(top - 3.0, 0.0)
	match tier:
		0:
			plate(PackedVector2Array([Vector2(shaft_top - 1.0, -2.4), Vector2(shaft_top + 3.0, -4.2), Vector2(shaft_top + 2.0, 0.0), Vector2(shaft_top + 3.0, 4.2), Vector2(shaft_top - 1.0, 2.4)]), VoidTokens.GOLD_DEEP, 0.9)
		1:
			draw_line(Vector2(-6.0, -1.6), Vector2(-4.0, 1.8), VoidTokens.OUTLINE, 1.0, true)
			draw_line(Vector2(6.0, 1.8), Vector2(8.0, -1.8), VoidTokens.OUTLINE, 1.0, true)
			draw_line(Vector2(12.0, -2.6), Vector2(12.0, 2.6), look.secondary, 2.0, true)
			plate(PackedVector2Array([Vector2(shaft_top - 2.0, -2.4), Vector2(shaft_top + 2.0, -3.6), Vector2(shaft_top + 1.0, 0.0), Vector2(shaft_top + 2.0, 3.6), Vector2(shaft_top - 2.0, 2.4)]), look.secondary, 0.9)
		2:
			draw_line(Vector2(butt, -2.4), Vector2(butt, 2.4), look.secondary, 2.0, true)
			draw_line(Vector2(7.0, -2.6), Vector2(7.0, 2.6), look.accent, 2.0, true)
			plate(PackedVector2Array([Vector2(shaft_top - 2.0, -2.2), Vector2(top - 6.0, -6.4), Vector2(top + 0.5, -5.0), Vector2(top - 3.0, -2.6), Vector2(top - 3.0, 2.6), Vector2(top + 0.5, 5.0), Vector2(top - 6.0, 6.4), Vector2(shaft_top - 2.0, 2.2)]), look.secondary, 0.9)
		3:
			draw_line(Vector2(butt, -2.0), Vector2(butt, 2.0), look.accent, 1.6, true)
			draw_arc(Vector2(shaft_top - 3.0, 0.0), 6.6, -1.1, 1.1, 8, VoidTokens.OUTLINE, 3.0, true)
			draw_arc(Vector2(shaft_top - 3.0, 0.0), 6.6, -1.1, 1.1, 8, look.accent, 1.2, true)
	var r: float = 3.8 + float(tier) * 0.6
	var bob: float = 0.0 if tier < 3 else sin(phase * 2.2) * 0.9
	head += Vector2(0.0, bob)
	var halo: float = halo_scale()
	glow(head, r * (2.4 + 1.3 * charge) * (0.8 if tier == 3 else 1.0), core, (0.8 + charge * 0.9) * halo)
	plate(PackedVector2Array([head + Vector2(-r * 1.25, 0.0), head + Vector2(0.0, -r), head + Vector2(r * 1.25, 0.0), head + Vector2(0.0, r)]), crystal, 1.0)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-r * 0.8, 0.0), head + Vector2(0.0, -r * 0.6), head + Vector2(r * 0.4, 0.0), head + Vector2(0.0, r * 0.2)]), core)
	draw_line(head + Vector2(-r * 0.6, -r * 0.1), head + Vector2(0.0, -r * 0.7), Color.WHITE, 0.8, true)
