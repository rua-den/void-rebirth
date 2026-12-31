extends RefCounted
## Mount Undertow's Abbey shell and gills on the Spitter joints with its live mouth warning.

const ROOT := "res://assets/characters/undertow_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Gland", "NeckSeg", "Head", "FrontArm", "FrontFore",
]
const STOCK_PAINT := [
	"GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2",
	"Belly", "Snout", "Mouth", "Frill", "Eye", "UndertowCrest", "UndertowTail",
]

static var _paint := PartAtlas.new(&"undertow", "res://game/presentation/enemies/scenes/spitter.tscn",
	ROOT + "undertow_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
