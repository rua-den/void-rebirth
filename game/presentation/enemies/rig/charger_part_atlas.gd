extends RefCounted
## Exact Charger R01 paint. The Brute rig's transforms and the live eye stay native.

const ROOT := "res://assets/characters/charger_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"BackArm", "BackFore", "BackFist", "NearArm", "NearFore", "NearFist", "BackPauldron", "NearPauldron",
	"Torso", "Neck", "Head", "ChargerLance", "ChargerCore", "ChargerPiston", "ChargerPistonCap", "ChargerPistonRim", "Belt"]
const STOCK_PAINT := ["ChestPlate", "ChestSeam", "BackSpikeA", "BackSpikeB", "NearSpikeA", "NearSpikeB",
	"BackKnuckle0", "BackKnuckle1", "BackKnuckle2", "NearKnuckle0", "NearKnuckle1", "NearKnuckle2",
	"Horn1", "Horn2", "Jaw", "Tusk1", "Tusk2", "Brow"]

static var _paint := PartAtlas.new(&"charger", "res://game/presentation/enemies/scenes/brute.tscn",
	ROOT + "charger_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
