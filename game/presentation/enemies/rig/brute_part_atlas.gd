extends RefCounted
## Mount the original Brute R01 paint on the existing animated joints.

const ROOT := "res://assets/characters/brute_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Head", "BackArm", "BackFore", "BackFist", "NearArm", "NearFore", "NearFist",
]
const STOCK_PAINT := [
	"ChestPlate", "ChestSeam", "Belt", "Neck", "BackPauldron", "BackSpikeA", "BackSpikeB",
	"NearPauldron", "NearSpikeA", "NearSpikeB", "BackKnuckle0", "BackKnuckle1", "BackKnuckle2",
	"NearKnuckle0", "NearKnuckle1", "NearKnuckle2", "Horn1", "Horn2", "Jaw", "Tusk1",
	"Tusk2", "Brow", "Eye",
]

static var _paint := PartAtlas.new(&"brute", "res://game/presentation/enemies/scenes/brute.tscn",
	ROOT + "brute_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
