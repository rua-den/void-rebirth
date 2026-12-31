extends RefCounted
## Mount the original Ember Khan art without replacing its active cues.

const ROOT := "res://assets/characters/ember_khan_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Hips", "Torso", "ShoulderRock", "Head", "BackArm", "BackFore",
	"BackFist", "NearArm", "NearFore", "NearFist",
]
const STOCK_PAINT := [
	"ChestBlock", "CrackA", "CrackB", "Brow", "Jaw", "Eye",
	"EyeB", "ShoulderShard", "BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0",
	"NearSeam1", "NearSeam2", "KhanCrown", "KhanCrownCore", "KhanBackFin", "KhanBackFinCore",
	"KhanNearFin", "KhanNearFinCore",
]

static var _paint := PartAtlas.new(&"ember_khan", "res://game/presentation/enemies/scenes/colossus.tscn",
	ROOT + "ember_khan_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
