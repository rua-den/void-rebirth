extends RefCounted
## Exact gearwright art on existing colossus sockets. Retains the authored combat cues.

const ROOT := "res://assets/characters/gearwright_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Torso", "Head", "ShoulderRock", "Hips", "BackArm", "NearArm", "BackFore", "NearFore", "BackFist", "NearFist", "BackThigh", "FrontThigh", "BackCalf", "FrontCalf", "BackFoot", "FrontFoot"]
const STOCK_PAINT := ["ChestBlock", "CrackA", "CrackB", "Brow", "Jaw", "Eye", "EyeB", "ShoulderShard", "BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0", "NearSeam1", "NearSeam2", "GearPistonBack", "GearPistonBackCap", "GearPistonBackRim", "GearPistonNear", "GearPistonNearCap", "GearPistonNearRim", "GearRing", "GearPlate", "GearSlot0", "GearSlot1", "GearSlot2", "GearCrown", "GearVisor"]

static var _paint := PartAtlas.new(&"gearwright", "res://game/presentation/enemies/scenes/colossus.tscn",
	ROOT + "gearwright_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
