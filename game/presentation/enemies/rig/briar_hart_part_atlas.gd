extends RefCounted
## Exact briar_hart painted atlas on unchanged native host. Live cue painters stay native.

const ROOT := "res://assets/characters/briar_hart_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := ["Stub0", "Stub2", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot", "Torso", "Belly", "Hump", "Sac0", "Sac1", "Sac2", "Sac3", "Sac4", "Skull", "JawBone", "BriarHartHornLeft", "BriarHartHornRight"]
const STOCK_PAINT := ["Fold0", "Fold1", "Fold2", "Reed0", "Reed1", "Reed2", "Reed3", "Reed4", "Sac0Shine", "Sac0Embryo", "Sac1Shine", "Sac1Embryo", "Sac2Shine", "Sac2Embryo", "Sac3Shine", "Sac3Embryo", "Sac4Shine", "Sac4Embryo", "Tooth0", "Tooth1", "Tooth2", "Tooth3", "Fang0", "Fang1", "Fang2", "Fang3"]

static var _paint := PartAtlas.new(&"briar_hart", "res://game/presentation/enemies/scenes/matron.tscn",
	ROOT + "briar_hart_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
