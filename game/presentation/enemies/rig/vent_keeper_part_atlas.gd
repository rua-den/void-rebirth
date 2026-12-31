extends RefCounted
## Exact vent_keeper art on existing spitter sockets. Retains the authored combat cues.

const ROOT := "res://assets/characters/vent_keeper_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Torso", "Gland", "Head", "NeckSeg", "FrontArm", "FrontFore", "BackThigh", "FrontThigh", "BackCalf", "FrontCalf", "BackFoot", "FrontFoot"]
const STOCK_PAINT := ["GlandSpotA", "GlandSpotB", "GlandSpotC", "Quill0", "Quill1", "Quill2", "Belly", "Snout", "Mouth", "Frill", "Eye", "VentPistonA", "VentPistonACap", "VentPistonARim", "VentPistonB", "VentPistonBCap", "VentPistonBRim", "VentRing", "VentGlass"]

static var _paint := PartAtlas.new(&"vent_keeper", "res://game/presentation/enemies/scenes/spitter.tscn",
	ROOT + "vent_keeper_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
