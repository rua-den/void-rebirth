@tool
class_name RigCapeGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

var swing: float = 0.0
var flutter: float = 0.0

func _draw() -> void:
	var mage: bool = class_id == &"mage"
	var cloth: Color = CLOTH_BLUE if mage else VoidTokens.CAPE_CRIMSON
	var deep: Color = CLOTH_BLUE_DEEP if mage else Color("6a1a28")
	var trim: Color = VoidTokens.MAGE_ACCENT if mage else VoidTokens.GOLD_DEEP
	var len_k: float = 0.72 if mage else 1.0
	var s: float = swing + 0.28
	var f: float = flutter
	var hem_y: float = 30.0 * len_k
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(2.4, 0.2), Vector2(-2.6, -1.2), Vector2(-4.0 - 5.0 * s, 11.0 * len_k - 1.5 * s),
		Vector2(-6.8 - 13.0 * s, hem_y - 2.0 - 6.0 * s + f),
		Vector2(-4.2 - 10.0 * s, hem_y + 1.6 - 4.0 * s - f * 0.5),
		Vector2(-1.2 - 8.0 * s, hem_y - 3.0 - 4.5 * s + f * 0.4),
		Vector2(1.6 - 6.0 * s, hem_y + 2.0 - 3.5 * s),
		Vector2(3.4 - 3.5 * s, hem_y - 4.0 - 2.5 * s),
		Vector2(3.4, 11.0 * len_k),
	])
	plate(pts, cloth, 1.2)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-0.5, 0.0), Vector2(-4.0 - 5.0 * s, 11.0 * len_k - 1.5 * s),
		Vector2(-4.2 - 10.0 * s, hem_y + 1.0 - 4.0 * s - f * 0.5), Vector2(-1.2 - 8.0 * s, hem_y - 3.0 - 4.5 * s + f * 0.4),
		Vector2(0.5, 11.0 * len_k),
	]), deep)
	draw_polyline(PackedVector2Array([pts[3], pts[4], pts[5], pts[6], pts[7]]), trim, 1.0, true)
	draw_line(Vector2(0.2, 0.8), Vector2(-2.0 - 7.0 * s, hem_y - 4.0 - 3.0 * s), cloth.lightened(0.28), 0.8, true)
