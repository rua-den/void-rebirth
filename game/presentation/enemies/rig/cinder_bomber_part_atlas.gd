extends RefCounted
## Original Cinder Bomber armor and furnace on the stock Grunt articulation.

const ROOT := "res://assets/characters/cinder_bomber_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Torso", "Head", "Pelvis", "BackArm", "BackFore", "BackFist", "FrontArm", "FrontFore",
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
]
const STOCK_PAINT := [
	"Spike0", "Spike1", "Spike2", "Jaw", "Tooth", "Horn", "Eye", "Brow", "Ribs",
	"CinderVessel", "CinderVesselCore", "CinderFlue",
]

static var _paint := PartAtlas.new(&"cinder_bomber", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "cinder_bomber_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
