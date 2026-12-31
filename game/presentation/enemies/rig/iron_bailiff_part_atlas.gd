extends RefCounted
## Exact iron_bailiff art on existing shieldbearer sockets. Retains the authored combat cues.

const ROOT := "res://assets/characters/iron_bailiff_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Torso", "Head", "Pauldron", "BackArm", "BackFore", "Tabard", "ShieldArm", "Slab", "BackThigh", "FrontThigh", "BackCalf", "FrontCalf", "BackFoot", "FrontFoot"]
const STOCK_PAINT := ["Slit", "Eye", "Crest", "Face", "Edge", "BandA", "BandB", "Boss", "BailiffCrown", "BailiffVisor", "BailiffPiston", "BailiffPistonCap", "BailiffPistonRim", "BailiffCore"]

static var _paint := PartAtlas.new(&"iron_bailiff", "res://game/presentation/enemies/scenes/shieldbearer.tscn",
	ROOT + "iron_bailiff_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
