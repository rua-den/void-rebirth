extends RefCounted
## Original Turret paint on its seven stationary painters.

const ROOT := "res://assets/characters/turret_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"TurretChassis", "TurretStem", "TurretHousing", "TurretSleeve", "TurretCollar",
	"TurretIndicatorRing", "TurretIndicatorGlass",
]

static var _paint := PartAtlas.new(&"turret", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "turret_parts.png", ROOT + "manifest.tres", REQUIRED, [])


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
