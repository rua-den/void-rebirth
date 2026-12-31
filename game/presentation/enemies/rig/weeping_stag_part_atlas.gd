extends RefCounted
## Exact weeping_stag painted atlas on unchanged native host. Live cue painters stay native.

const ROOT := "res://assets/characters/weeping_stag_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Steel", "Cape", "Helm", "WeepingStagHornLeft", "WeepingStagHornRight", "BackPauldron", "FrontPauldron", "BackArm", "BackFore", "BackFist", "NearArm", "NearFore", "NearFist", "Torso", "ThighPlate", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot", "Belt", "CrownBand"]
const STOCK_PAINT := ["CapeFoldA", "CapeFoldB", "Handle", "Guard", "Fuller", "Face", "Mouth", "HornL0", "HornL1", "HornL2", "HornR0", "HornR1", "HornR2", "Cavity", "Rib0", "Rib1", "Rib2", "Rib3", "Spine", "Buckle", "CrownSpike0", "CrownSpike1", "CrownSpike2", "CrownSpike3", "CrownSpike4", "BackPauldronSpike0", "BackPauldronSpike1", "BackPauldronSpike2", "BackPauldronTrim", "FrontPauldronSpike0", "FrontPauldronSpike1", "FrontPauldronSpike2", "FrontPauldronTrim"]

static var _paint := PartAtlas.new(&"weeping_stag", "res://game/presentation/enemies/scenes/warden.tscn",
	ROOT + "weeping_stag_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
