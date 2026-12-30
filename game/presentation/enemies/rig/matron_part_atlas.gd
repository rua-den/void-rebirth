extends RefCounted
## Mount the original Mire Matron R01 paint and retain the rig's separate phase cues.

const ROOT := "res://assets/characters/matron_part_atlas/"
const PartAtlas := preload("res://game/presentation/enemies/rig/enemy_part_atlas.gd")
const REQUIRED := [
	"Stub0", "Stub2", "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
	"Torso", "Hump", "Belly", "Sac0", "Sac1", "Sac2", "Sac3", "Sac4", "Skull", "JawBone",
]
const STOCK_PAINT := [
	"Fold0", "Fold1", "Fold2", "Sac0Shine", "Sac1Shine", "Sac2Shine", "Sac3Shine", "Sac4Shine",
	"Sac0Embryo", "Sac1Embryo", "Sac2Embryo", "Sac3Embryo", "Sac4Embryo", "Reed0", "Reed1", "Reed2",
	"Reed3", "Reed4", "Eye", "EyeB", "Tooth0", "Tooth1", "Tooth2", "Tooth3", "Fang0", "Fang1",
	"Fang2", "Fang3",
]

static var _paint := PartAtlas.new(&"mire_matron", "res://game/presentation/enemies/scenes/matron.tscn",
	ROOT + "matron_parts.png", ROOT + "manifest.tres", REQUIRED, STOCK_PAINT)


static func set_enabled(rig: EnemyRig, enabled: bool) -> bool:
	return _paint.set_enabled(rig, enabled)
