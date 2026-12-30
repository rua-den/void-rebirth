extends RefCounted
## Mount the original R01 body and equipment on the existing shieldbearing rig.

const ROOT := "res://assets/characters/shieldbearer_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Slab", "Haft", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf",
	"FrontFoot", "Torso", "Tabard", "BackArm", "BackFore", "Pauldron", "Head", "ShieldArm",
]
const STOCK_PAINT := [
	"Slit", "Eye", "Crest", "MaulHead", "Face", "Edge", "BandA", "BandB", "Boss",
]

static var _paint := PartAtlas.new(&"shieldbearer",
	"res://game/presentation/enemies/scenes/shieldbearer.tscn",
	ROOT + "shieldbearer_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
