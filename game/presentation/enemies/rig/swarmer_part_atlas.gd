extends RefCounted
## Exact Swarmer R01 paint. The stock animation joints stay in place when
## the R01 drawing replaces the old ears, tail, wing bones and other marks.

const ROOT := "res://assets/characters/swarmer_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"BackWing", "Torso", "BackArm", "BackFore", "BackClaw", "Head", "Jaw",
	"FrontArm", "FrontFore", "FrontClaw", "FrontWing",
]
const STOCK_PAINT := [
	"Belly", "EarBack", "EarFront", "Snout", "Fangs", "Eye", "Tail1", "Tail2",
	"Stinger", "WingBone",
]

static var _paint := PartAtlas.new(&"swarmer", "res://game/presentation/enemies/scenes/swarmer.tscn",
	ROOT + "swarmer_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
