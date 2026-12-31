extends RefCounted
## Mount the Abbess's exact paint while retaining the Warden's live effects and sword.

const ROOT := "res://assets/characters/abbess_of_tides_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Cape", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "ThighPlate", "BackPauldron", "BackArm", "BackFore", "BackFist",
	"NearArm", "NearFore", "NearFist", "FrontPauldron", "Helm",
	"AbbessBackVeil", "AbbessFrontVeil", "AbbessBell",
]
const STOCK_PAINT := [
	"CapeFoldA", "CapeFoldB", "BackPauldronSpike0", "BackPauldronSpike1", "BackPauldronSpike2",
	"BackPauldronTrim", "FrontPauldronSpike0", "FrontPauldronSpike1", "FrontPauldronSpike2",
	"FrontPauldronTrim", "HornL0", "HornL1", "HornL2", "HornR0", "HornR1", "HornR2",
	"Face", "Mouth", "CrownBand", "CrownSpike0", "CrownSpike1", "CrownSpike2", "CrownSpike3",
	"CrownSpike4", "Cavity", "Rib0", "Rib1", "Rib2", "Rib3", "Spine", "Belt", "Buckle",
	"AbbessBackBranch", "AbbessFrontBranch", "AbbessCrown", "AbbessCrownStone",
	"AbbessMantle", "AbbessClapper",
]

static var _paint := PartAtlas.new(&"abbess_of_tides", "res://game/presentation/enemies/scenes/warden.tscn",
	ROOT + "abbess_of_tides_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
