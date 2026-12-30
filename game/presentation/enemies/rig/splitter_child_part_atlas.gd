extends RefCounted
## Original Splitter Child art on its existing articulated Swarmer host.

const ROOT := "res://assets/characters/splitter_child_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Torso", "Head", "Jaw", "BackWing", "FrontWing", "BackArm", "FrontArm", "BackFore",
	"FrontFore", "BackClaw", "FrontClaw", "BackThigh", "FrontThigh", "BackCalf",
	"FrontCalf", "BackFoot", "FrontFoot", "Tail1", "Tail2", "Stinger",
]
const STOCK_PAINT := [
	"Belly", "EarBack", "EarFront", "Snout", "Fangs", "Eye", "WingBone",
	"BackSplitterSpur", "BackSplitterSpurCore", "FrontSplitterSpur", "FrontSplitterSpurCore",
]

static var _paint := PartAtlas.new(&"splitter_child", "res://game/presentation/enemies/scenes/swarmer.tscn",
	ROOT + "splitter_child_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
