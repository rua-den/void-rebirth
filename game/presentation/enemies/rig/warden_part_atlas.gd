extends RefCounted
## Mount the original Hollow Warden R01 paint and retain the rig's separate phase cues.

const ROOT := "res://assets/characters/warden_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Steel", "Cape", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "ThighPlate", "BackPauldron", "BackArm", "BackFore", "BackFist", "NearArm", "NearFore",
	"NearFist", "FrontPauldron", "Helm",
]
const STOCK_PAINT := [
	"CapeFoldA", "CapeFoldB", "Handle", "Guard", "Fuller", "BackPauldronSpike0",
	"BackPauldronSpike1", "BackPauldronSpike2", "BackPauldronTrim", "FrontPauldronSpike0",
	"FrontPauldronSpike1", "FrontPauldronSpike2", "FrontPauldronTrim", "HornL0", "HornL1", "HornL2",
	"HornR0", "HornR1", "HornR2", "Face", "Mouth", "CrownBand", "CrownSpike0", "CrownSpike1",
	"CrownSpike2", "CrownSpike3", "CrownSpike4", "Cavity", "Rib0", "Rib1", "Rib2", "Rib3", "Spine",
	"Belt", "Buckle",
]

static var _paint := PartAtlas.new(&"hollow_warden", "res://game/presentation/enemies/scenes/warden.tscn",
	ROOT + "warden_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
