extends RefCounted
## Exact phaser painted atlas on unchanged native host. Live cue, animation and stock fallback remain native.

const ROOT := "res://assets/characters/phaser_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["BackThigh", "FrontThigh", "FrontCalf", "BackCalf", "BackFoot", "FrontFoot", "Torso", "BackFore", "BackArm", "Head", "Pelvis", "BackFist", "FrontFore", "FrontArm", "Spike1", "Spike0", "Handle", "Blade", "PhaserShard2", "Spike2", "PhaserShard1", "PhaserShard0"]
const STOCK_PAINT := ["Horn", "Jaw", "Tooth", "Brow", "Ribs", "Edge"]

static var _paint := PartAtlas.new(&"phaser", "res://game/presentation/enemies/scenes/grunt.tscn",
	ROOT + "phaser_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
