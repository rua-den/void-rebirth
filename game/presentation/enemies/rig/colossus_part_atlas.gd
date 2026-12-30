extends RefCounted
## R01 paint mounted on the existing Quarry bones. A missing or incomplete
## resource leaves the entire procedural body available as one fallback.

const ROOT := "res://assets/characters/colossus_part_atlas/"
const SOURCE_SCENE := "res://game/presentation/enemies/scenes/colossus.tscn"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Hips", "Torso", "Head", "BackArm", "BackFore", "BackFist", "NearArm", "NearFore", "NearFist",
]
const STOCK_PAINT := [
	"Beam0", "Beam1", "Beam2", "Beam3", "ChestBlock", "CrackA", "CrackB",
	"Brow", "Jaw", "Eye", "EyeB", "ShoulderRock", "ShoulderShard",
	"BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0", "NearSeam1", "NearSeam2",
]

static var _paint := PartAtlas.new(&"quarry_colossus", SOURCE_SCENE,
	ROOT + "colossus_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
