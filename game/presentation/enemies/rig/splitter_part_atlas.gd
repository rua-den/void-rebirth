extends RefCounted
## The Volcanic Splitter uses the Brute animation joints with its own R01 art.

const ROOT := "res://assets/characters/splitter_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Torso", "BackArm", "NearArm", "Head", "ChestPlate", "ChestSeam", "BackFore",
	"NearFore", "BackFist", "NearFist", "FrontThigh", "BackThigh", "BackCalf",
	"FrontCalf", "BackFoot", "FrontFoot", "Belt",
]
const STOCK_PAINT := [
	"Neck", "BackPauldron", "BackSpikeA", "BackSpikeB", "NearPauldron", "NearSpikeA",
	"NearSpikeB", "BackKnuckle0", "BackKnuckle1", "BackKnuckle2", "NearKnuckle0",
	"NearKnuckle1", "NearKnuckle2", "Horn1", "Horn2", "Jaw", "Tusk1", "Tusk2",
	"Brow", "Eye", "BackSplitterSpur", "FrontSplitterSpur", "BackSplitterSpurCore",
	"FrontSplitterSpurCore",
]

static var _paint := PartAtlas.new(&"splitter", "res://game/presentation/enemies/scenes/brute.tscn",
	ROOT + "splitter_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
