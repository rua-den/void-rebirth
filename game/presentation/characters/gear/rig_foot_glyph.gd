@tool
class_name RigFootGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

var look: GearDisplay.Entry
@export var far_side: bool = false

func _draw() -> void:
	var tier: int = 0 if look == null else look.tier
	var upper: Color = BOOT
	var trim: Color = VoidTokens.GOLD_DEEP if class_id != &"mage" else VoidTokens.MAGE_ACCENT
	if tier == 1:
		upper = look.primary.darkened(0.15)
		trim = look.accent
	elif tier == 2:
		upper = look.primary.darkened(0.3)
		trim = look.accent
	elif tier == 3:
		upper = look.primary
		trim = look.accent
	if far_side:
		upper = upper.darkened(0.12).lerp(LIMB_FAR_RIM, 0.22)
	plate(PackedVector2Array([
		Vector2(-3.0, -4.0), Vector2(2.6, -4.0), Vector2(3.6, 0.2), Vector2(8.8, 1.2),
		Vector2(9.0, 3.2), Vector2(-3.4, 3.2),
	]), upper, 1.0)
	draw_line(Vector2(-3.2, 2.6), Vector2(8.8, 2.6), Color(0.0, 0.0, 0.0, 0.55), 1.0, true)
	draw_line(Vector2(-2.6, -2.2), Vector2(2.2, -2.2), trim, 0.9, true)
	if tier == 3:
		draw_line(Vector2(3.0, 0.8), Vector2(8.0, 1.8), look.accent, 0.8, true)
