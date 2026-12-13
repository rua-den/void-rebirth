@tool
class_name RigHeadGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

func _draw() -> void:
	var o: float = OUTLINE_W
	draw_circle(Vector2.ZERO, RigSpec.HEAD_R + o, VoidTokens.OUTLINE, true, -1.0, true)
	draw_circle(Vector2.ZERO, RigSpec.HEAD_R, LIMB, true, -1.0, true)
	draw_arc(Vector2.ZERO, RigSpec.HEAD_R - 1.4, -1.2, 0.6, 10, Color(LIMB_RIM.r, LIMB_RIM.g, LIMB_RIM.b, 0.7), 0.8, true)
	var eye: Color = VoidTokens.MAGE_GLOW if class_id == &"mage" else VoidTokens.GOLD_BRIGHT
	draw_line(Vector2(2.2, -0.6), Vector2(5.2, -0.9), eye, 1.5, true)
