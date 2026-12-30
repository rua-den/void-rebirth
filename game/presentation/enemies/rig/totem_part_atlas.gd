extends RefCounted
## Original relic paint on the same six stationary shrine mounts.

const ROOT := "res://assets/characters/totem_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"TotemPlinth", "TotemMonolith", "TotemProngLeft", "TotemProngRight", "TotemWard", "TotemInlay",
]

static var _paint := PartAtlas.new(&"totem", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "totem_parts.png", ROOT + "manifest.tres", REQUIRED, [])


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
