class_name V101W2WearableVisuals
extends RefCounted
## Closed read-only registration of the seven wearables, Tier I here and Tier II/III in V101TierArt
## (docs/v1.0.1/continuous-loop/W2_WEARABLE_VERTICAL_SLICE.md, "Product appearance").
## Art is bound only when template id, tier and slot all match exactly. Item
## names and quality never select art. Necklace and ring are icon only.
## Mounts, pivots, rotation, scale and layer come from each R02 registration.json.

const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const DIR := "res://assets/characters/equipment/w2_wearables/"
const TIER := 1
const SLOTS: Array[StringName] = [&"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring"]
const WORN_SLOTS: Array[StringName] = [&"helmet", &"chest", &"pants", &"gloves", &"boots"]
## "Armor Gloves" stays distinct from the weapon family named Gloves.
const NAMES := {&"helmet": "Helmet", &"chest": "Chest Armor", &"pants": "Pants",
	&"gloves": "Armor Gloves", &"boots": "Boots", &"necklace": "Necklace", &"ring": "Ring"}

## Body draws once at z 0. far_gear sits just above it, near_gear above far
## pieces, near limbs above torso pieces; weapons (z 4..5) stay on top.
const Z_FAR := 1
const Z_TORSO := 2
const Z_NEAR_LIMB := 3

const _ICONS: Dictionary = {
	&"helmet": preload("res://assets/characters/equipment/w2_wearables/helmet_icon.png"),
	&"chest": preload("res://assets/characters/equipment/w2_wearables/chest_icon.png"),
	&"pants": preload("res://assets/characters/equipment/w2_wearables/pants_icon.png"),
	&"gloves": preload("res://assets/characters/equipment/w2_wearables/gloves_icon.png"),
	&"boots": preload("res://assets/characters/equipment/w2_wearables/boots_icon.png"),
	&"necklace": preload("res://assets/characters/equipment/w2_wearables/necklace_icon.png"),
	&"ring": preload("res://assets/characters/equipment/w2_wearables/ring_icon.png"),
}
const _ATLASES: Dictionary = {
	&"helmet": preload("res://assets/characters/equipment/w2_wearables/helmet_atlas.png"),
	&"chest": preload("res://assets/characters/equipment/w2_wearables/chest_atlas.png"),
	&"pants": preload("res://assets/characters/equipment/w2_wearables/pants_atlas.png"),
	&"gloves": preload("res://assets/characters/equipment/w2_wearables/gloves_atlas.png"),
	&"boots": preload("res://assets/characters/equipment/w2_wearables/boots_atlas.png"),
}
## Atlas cells are 128 px, in manifest order.
const _PARTS: Dictionary = {
	&"helmet": [
		{"part_id": "helmet_cap", "mount": "helmet_center", "cell": 0, "pivot": Vector2(64, 94),
			"rotation_degrees": 90.0, "scale": 0.7115384615384616, "z": Z_TORSO},
	],
	&"chest": [
		{"part_id": "chest_shell", "mount": "chest", "cell": 0, "pivot": Vector2(64, 64),
			"rotation_degrees": 90.0, "scale": 0.625, "z": Z_TORSO},
	],
	&"pants": [
		{"part_id": "waist_band", "mount": "waist", "cell": 0, "pivot": Vector2(64, 64),
			"rotation_degrees": 0.0, "scale": 0.28846153846153844, "z": Z_TORSO},
		{"part_id": "cuisse_l", "mount": "leg_l", "cell": 1, "pivot": Vector2(64, 64),
			"rotation_degrees": -90.0, "scale": 0.3137254901960784, "z": Z_FAR},
		{"part_id": "cuisse_r", "mount": "leg_r", "cell": 2, "pivot": Vector2(64, 64),
			"rotation_degrees": -90.0, "scale": 0.3137254901960784, "z": Z_NEAR_LIMB},
	],
	&"gloves": [
		{"part_id": "bracer_l", "mount": "forearm_l", "cell": 0, "pivot": Vector2(64, 64),
			"rotation_degrees": -90.0, "scale": 0.2222222222222222, "z": Z_FAR},
		{"part_id": "bracer_r", "mount": "forearm_r", "cell": 1, "pivot": Vector2(64, 64),
			"rotation_degrees": -90.0, "scale": 0.2222222222222222, "z": Z_NEAR_LIMB},
	],
	&"boots": [
		{"part_id": "boot_l", "mount": "boot_l", "cell": 0, "pivot": Vector2(52, 68),
			"rotation_degrees": 0.0, "scale": 0.22448979591836735, "z": Z_FAR},
		{"part_id": "boot_r", "mount": "boot_r", "cell": 1, "pivot": Vector2(52, 68),
			"rotation_degrees": 0.0, "scale": 0.22448979591836735, "z": Z_NEAR_LIMB},
	],
}
## Legacy V1 armor fit mounts that a worn piece replaces while it is shown.
const _COVERS: Dictionary = {
	&"helmet": ["helmet_center"], &"chest": ["chest", "shoulder_l", "shoulder_r"],
	&"pants": ["waist", "leg_l", "leg_r"], &"gloves": ["forearm_l", "forearm_r"],
	&"boots": ["boot_l", "boot_r"],
}


static func template_id(slot: StringName) -> StringName:
	return StringName("w2_wear_t%d_%s" % [TIER, slot]) if SLOTS.has(slot) else &""


## Registered tier of an exact wearable id, otherwise 0.
static func tier_of(id: StringName) -> int:
	if SLOTS.has(slot_of(id)):
		return int(TierArt.wearable(id).get("tier", TIER))
	return 0


## The slot of an exact registered wearable id, otherwise empty.
static func slot_of(id: StringName) -> StringName:
	for slot: StringName in SLOTS:
		if id == template_id(slot):
			return slot
	return TierArt.wearable(id).get("slot", &"")


static func display_name(id: StringName) -> String:
	return NAMES.get(slot_of(id), "")


## Fail closed: all of id, tier and slot must agree.
static func matches(id: StringName, tier: int, slot: StringName) -> bool:
	return SLOTS.has(slot) and slot_of(id) == slot and tier == tier_of(id)


## A read-model item row under its equipment/slot key.
static func matches_row(row: Variant, slot: StringName) -> bool:
	if not row is Dictionary:
		return false
	var tier: Variant = row.get("tier")
	var id := StringName(str(row.get("template_id", "")))
	if not (tier is int or tier is float) or tier != tier_of(id):
		return false
	return (String(row.get("slot_id", "")) == String(slot) and String(row.get("weapon_family", "")) == ""
		and matches(id, tier_of(id), slot))


static func icon(id: StringName, tier: int, slot: StringName) -> Texture2D:
	if not matches(id, tier, slot):
		return null
	return _ICONS[slot] if tier == TIER else TierArt.icon(TierArt.wearable(id))


## Detached overlay parts; empty for icon-only slots and every mismatch.
static func parts(id: StringName, tier: int, slot: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not matches(id, tier, slot):
		return result
	if tier != TIER:
		var tiered := TierArt.wearable(id)
		var pixels := TierArt.atlas(tiered)
		if pixels == null:
			return result
		for row: Dictionary in tiered["parts"]:
			var part := row.duplicate()
			part["atlas"] = pixels
			part["scale"] = (row["scale"] as Vector2).x
			result.append(part)
		return result
	if not _PARTS.has(slot):
		return result
	for row: Dictionary in _PARTS[slot]:
		var part := row.duplicate()
		part["atlas"] = _ATLASES[slot]
		part["region"] = Rect2(128 * int(row["cell"]), 0, 128, 128)
		result.append(part)
	return result


static func covered_mounts(slot: StringName) -> Array:
	return _COVERS.get(slot, [])
