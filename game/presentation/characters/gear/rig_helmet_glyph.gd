@tool
class_name RigHelmetGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

## 0 = hair hangs, 1 = streams fully behind; set by the rig from motion.
var swing: float = 0.0
var flutter: float = 0.0

func _draw() -> void:
	if class_id == &"mage":
		_draw_hood()
	else:
		_draw_helm()

func _draw_helm() -> void:
	var s: float = swing
	var f: float = flutter
	# White hair first so the helmet overlaps its roots.
	plate(PackedVector2Array([
		Vector2(4.5, -8.4), Vector2(-3.0, -9.0), Vector2(-9.0 - 5.0 * s, -8.0 + 2.0 * s),
		Vector2(-16.0 - 10.0 * s, -5.0 + 3.0 * s + f), Vector2(-9.5 - 6.0 * s, -4.0 + 1.5 * s),
		Vector2(-17.0 - 10.0 * s, -0.5 + 5.0 * s - f), Vector2(-9.0 - 4.0 * s, 0.0 + 1.5 * s),
		Vector2(-13.0 - 8.0 * s, 5.0 + 6.0 * s + f * 0.5), Vector2(-6.0, 1.5),
	]), HAIR)
	draw_line(Vector2(-3.0, -8.0), Vector2(-12.0 - 7.0 * s, -4.5 + 3.0 * s + f * 0.6), Color("aab4c8"), 0.7, true)
	draw_line(Vector2(-4.0, -4.5), Vector2(-13.0 - 7.0 * s, -0.5 + 4.0 * s - f * 0.5), Color("aab4c8"), 0.7, true)
	plate(PackedVector2Array([
		Vector2(-6.9, 3.2), Vector2(-7.5, -2.8), Vector2(-4.9, -7.4), Vector2(0.0, -9.4),
		Vector2(4.9, -7.9), Vector2(7.4, -3.8), Vector2(7.6, -1.6), Vector2(2.6, -2.3),
		Vector2(-0.5, 0.6), Vector2(-2.6, 3.6),
	]), STEEL)
	draw_polyline(PackedVector2Array([Vector2(-5.5, -4.6), Vector2(-2.0, -7.9), Vector2(3.6, -7.0)]), SILVER, 1.0, true)
	draw_line(Vector2(-6.4, 0.8), Vector2(6.8, -1.2), VoidTokens.GOLD, 1.0, true)

func _draw_hood() -> void:
	var s: float = swing
	var f: float = flutter
	# Hood tail streams backward with the cape.
	plate(PackedVector2Array([
		Vector2(-6.0, -6.0), Vector2(-12.0 - 7.0 * s, -4.0 + 2.0 * s + f), Vector2(-17.0 - 9.0 * s, 0.5 + 4.0 * s),
		Vector2(-9.0 - 4.0 * s, 1.5 + 1.0 * s), Vector2(-8.0, 3.0),
	]), CLOTH_BLUE_DEEP)
	plate(PackedVector2Array([
		Vector2(-8.0, 5.0), Vector2(-8.8, -2.0), Vector2(-5.2, -8.6), Vector2(0.5, -11.2),
		Vector2(5.6, -8.2), Vector2(7.6, -3.6), Vector2(5.8, -3.2), Vector2(3.6, -1.5),
		Vector2(3.3, 2.8), Vector2(0.6, 5.6), Vector2(-3.0, 6.8),
	]), CLOTH_BLUE)
	draw_polyline(PackedVector2Array([Vector2(-6.0, -4.5), Vector2(-3.0, -9.0), Vector2(1.5, -10.4), Vector2(5.2, -7.6)]), VoidTokens.MAGE_ACCENT, 1.0, true)
	draw_line(Vector2(3.6, -1.5), Vector2(3.3, 2.8), VoidTokens.MAGE_GLOW, 0.8, true)
