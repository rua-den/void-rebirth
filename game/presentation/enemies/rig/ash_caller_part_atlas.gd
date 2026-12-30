extends RefCounted
## Mount the Ash Caller R01 cowl and bellows while keeping the stock mouth warning.

const ROOT := "res://assets/characters/ash_caller_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Gland", "NeckSeg", "Head", "FrontArm", "FrontFore",
]
const STOCK_PAINT := [
	"GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2",
	"Belly", "Snout", "Mouth", "Frill", "Eye", "AshCowl", "AshVent0", "AshVent1", "AshVent2",
]

static var _paint := PartAtlas.new(&"ash_caller", "res://game/presentation/enemies/scenes/spitter.tscn",
	ROOT + "ash_caller_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
