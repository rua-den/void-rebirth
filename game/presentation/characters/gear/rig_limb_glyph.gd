@tool
class_name RigLimbGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

@export var length: float = 17.0
@export var w_start: float = 6.0
@export var w_end: float = 5.0
## Far-side limbs are drawn in a lighter cool tone with a rim light so they stay readable on dark floors.
@export var far_side: bool = false

func _draw() -> void:
	if far_side:
		capsule(Vector2.ZERO, Vector2(0.0, length), w_start, w_end, LIMB_FAR, true, LIMB_FAR_RIM, 0.75)
	else:
		capsule(Vector2.ZERO, Vector2(0.0, length), w_start, w_end, LIMB)
