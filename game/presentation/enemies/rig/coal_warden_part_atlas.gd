extends RefCounted
## Mount the original Coal Warden art without replacing its active cues.

const ROOT := "res://assets/characters/coal_warden_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Tabard", "BackArm", "BackFore", "Pauldron", "Head",
	"ShieldArm", "Slab",
]
const STOCK_PAINT := [
	"Slit", "Eye", "Crest", "Face", "Edge", "BandA",
	"BandB", "Boss", "CoalCrown", "CoalCrownCore", "CoalBackFin", "CoalBackFinCore",
	"CoalNearFin", "CoalNearFinCore",
]

static var _paint := PartAtlas.new(&"coal_warden", "res://game/presentation/enemies/scenes/shieldbearer.tscn",
	ROOT + "coal_warden_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
