extends RefCounted
## Original Riveter paint on the Grunt joints and the original cylinder mount.

const ROOT := "res://assets/characters/riveter_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Torso", "Head", "RiveterCylinder", "Pelvis", "FrontArm", "BackArm", "FrontFore", "BackFore",
	"BackFist", "FrontThigh", "BackThigh", "FrontCalf", "BackCalf", "FrontFoot", "BackFoot",
]
const STOCK_PAINT := [
	"Spike0", "Spike1", "Spike2", "Jaw", "Tooth", "Horn", "Eye", "Brow", "Ribs",
	"RiveterCylinderHousing", "RiveterCylinderCore", "RiveterVisor",
]

static var _paint := PartAtlas.new(&"riveter", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "riveter_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
