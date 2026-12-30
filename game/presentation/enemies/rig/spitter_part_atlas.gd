extends RefCounted
## Mount the original Spitter R01 body and retain the separate mouth warning.

const ROOT := "res://assets/characters/spitter_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Gland", "NeckSeg", "Head", "FrontArm", "FrontFore",
]
const STOCK_PAINT := [
	"GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2",
	"Belly", "Snout", "Mouth", "Frill", "Eye",
]

static var _paint := PartAtlas.new(&"spitter", "res://game/presentation/enemies/scenes/spitter.tscn",
	ROOT + "spitter_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
