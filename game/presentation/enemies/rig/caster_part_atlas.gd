extends RefCounted
## Exact Caster R02 material atlas on the unchanged Spitter host. Live cues remain native.

const ROOT := "res://assets/characters/caster_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot", "Torso", "Gland", "NeckSeg", "Head", "FrontArm", "FrontFore", "CasterRuneLeft", "CasterRuneRight"]
const STOCK_PAINT := ["GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2", "Belly", "Snout", "Mouth", "Frill"]

static var _paint := PartAtlas.new(&"caster", "res://game/presentation/enemies/scenes/spitter.tscn",
	ROOT + "caster_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
