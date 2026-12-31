extends RefCounted
## Exact encounter_rift painted atlas on unchanged native host. Live cue, animation and stock fallback remain native.

const ROOT := "res://assets/characters/encounter_rift_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["EncounterRiftPillarLeft", "EncounterRiftPillarRight", "EncounterRiftShard"]
const STOCK_PAINT := []

static var _paint := PartAtlas.new(&"encounter_rift", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "encounter_rift_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
