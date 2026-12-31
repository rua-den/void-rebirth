extends RefCounted
## Exact rift_keeper painted atlas on unchanged native host. Live cue, animation and stock fallback remain native.

const ROOT := "res://assets/characters/rift_keeper_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Slab", "RiftKeeperPillarRight", "RiftKeeperPillarLeft", "Head", "Torso", "BackArm", "Pauldron", "BackFore", "Tabard", "ShieldArm", "BackThigh", "FrontThigh", "BackCalf", "BackFoot", "FrontCalf", "Crest", "FrontFoot"]
const STOCK_PAINT := ["Slit", "Face", "Edge", "BandA", "BandB", "Boss"]

static var _paint := PartAtlas.new(&"rift_keeper", "res://game/presentation/enemies/scenes/shieldbearer.tscn",
	ROOT + "rift_keeper_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
