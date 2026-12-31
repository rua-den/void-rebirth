extends RefCounted
## Exact herald_of_the_void painted atlas on unchanged native host. Live cue, animation and stock fallback remain native.

const ROOT := "res://assets/characters/herald_of_the_void_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["FrontThigh", "BackCalf", "FrontCalf", "BackThigh", "BackFoot", "Torso", "BackArm", "Hips", "Head", "FrontFoot", "BackFore", "NearFore", "BackFist", "NearArm", "NearFist", "HeraldShard0", "HeraldRuneLeft", "HeraldShard1", "HeraldShard2", "HeraldShard3", "HeraldRuneRight", "ShoulderRock"]
const STOCK_PAINT := ["Brow", "Jaw", "ChestBlock", "CrackA", "CrackB", "ShoulderShard", "BackSeam0", "BackSeam1", "BackSeam2", "NearSeam0", "NearSeam1", "NearSeam2"]

static var _paint := PartAtlas.new(&"herald_of_the_void", "res://game/presentation/enemies/scenes/colossus.tscn",
	ROOT + "herald_of_the_void_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
