extends RefCounted
## Mount the original Drowned Prior art without replacing its active cues.

const ROOT := "res://assets/characters/drowned_prior_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Tabard", "BackArm", "BackFore", "Pauldron", "Head",
	"ShieldArm", "Slab", "DrownedPriorBell",
]
const STOCK_PAINT := [
	"Slit", "Eye", "Crest", "Face", "Edge", "BandA",
	"BandB", "Boss", "DrownedPriorMitre", "DrownedPriorMitreInset", "DrownedPriorClapper",
]

static var _paint := PartAtlas.new(&"drowned_prior", "res://game/presentation/enemies/scenes/shieldbearer.tscn",
	ROOT + "drowned_prior_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
