@tool
class_name RigTorsoGlyph
extends RigGlyph
## Drawn rig part (see RigSpec for axes). Top-level script so it can be saved in the rig .tscn.

func _draw() -> void:
	capsule(Vector2(0.0, -0.5), Vector2(0.0, -RigSpec.TORSO + 1.0), 6.4, 8.0, LIMB)
