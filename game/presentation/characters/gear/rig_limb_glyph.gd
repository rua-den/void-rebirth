@tool
class_name RigLimbGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

@export var length: float = 17.0
@export var w_start: float = 6.0
@export var w_end: float = 5.0
## Far-side limbs are drawn darker so overlapping legs and arms stay readable.
@export var far_side: bool = false

func _draw() -> void:
	capsule(Vector2.ZERO, Vector2(0.0, length), w_start, w_end, LIMB.darkened(0.22) if far_side else LIMB, not far_side)
