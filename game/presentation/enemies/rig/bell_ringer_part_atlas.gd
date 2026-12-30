extends RefCounted
## Original Bell Ringer armor and bell on the stock Grunt articulation.

const ROOT := "res://assets/characters/bell_ringer_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Torso", "Head", "Pelvis", "BackArm", "BackFore", "BackFist", "FrontArm", "FrontFore",
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot", "BellRingerBell",
]
const STOCK_PAINT := [
	"Spike0", "Spike1", "Spike2", "Jaw", "Tooth", "Horn", "Eye", "Brow", "Ribs",
	"BellRingerHood", "BellRingerClapper",
]

static var _paint := PartAtlas.new(&"bell_ringer", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "bell_ringer_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
