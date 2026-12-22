class_name V101W2WearableContent
extends RefCounted
## The seven shared Tier I wearables of W2_WEARABLE_VERTICAL_SLICE.
## Ranges: SKILLS_AND_WEAPONS 1.1 (T1). Affixes: 1.2 (EXT-22). Slot weights:
## the planned WORLD_AND_LOOT slot table moved into Area 01 without area boosts.
## Data only: no grants, drops or persistence are enabled by these definitions.

const TIER: int = 1
const LEVEL: int = 1
const ID_PREFIX: String = "w2_wear_t1_"
const SLOTS: Array[StringName] = [
	&"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring",
]
const QUALITIES: Array[StringName] = [&"bronze", &"silver", &"gold"]
const _AFFIX_QUALITIES: Array[StringName] = [&"silver", &"gold"]
const _DEFENSE_POOL: StringName = &"w2_wear_t1_defense"
const _RING_POOL: StringName = &"w2_wear_t1_ring"
const WEAPON_WEIGHT: int = 30
const SLOT_WEIGHTS: Dictionary = {
	&"helmet": 10, &"chest": 12, &"pants": 10, &"gloves": 10,
	&"boots": 10, &"necklace": 9, &"ring": 9,
}
## Every row of a slot rolls. [stat, bronze min, bronze max, silver..., gold...]
const _MAIN: Dictionary = {
	&"helmet": [[StatRegistry.PHYSICAL_DEF, 2, 3, 3, 4, 4, 5], [StatRegistry.MAGIC_DEF, 2, 3, 3, 4, 4, 5]],
	&"chest": [[StatRegistry.MAX_HP, 20, 24, 25, 29, 30, 34], [StatRegistry.PHYSICAL_DEF, 3, 4, 4, 5, 5, 6]],
	&"pants": [[StatRegistry.PHYSICAL_DEF, 2, 3, 3, 4, 4, 5], [StatRegistry.MAX_HP, 10, 12, 13, 15, 16, 18]],
	&"gloves": [[StatRegistry.PHYSICAL_DEF, 2, 3, 3, 4, 4, 5], [StatRegistry.MAGIC_DEF, 1, 2, 2, 3, 3, 4]],
	&"boots": [[StatRegistry.PHYSICAL_DEF, 2, 3, 3, 4, 4, 5], [StatRegistry.MAGIC_DEF, 1, 2, 2, 3, 3, 4]],
	&"necklace": [[StatRegistry.MAX_HP, 12, 15, 16, 19, 20, 23], [StatRegistry.MAGIC_DEF, 3, 4, 4, 5, 5, 6]],
	&"ring": [[StatRegistry.PHYSICAL_ATK, 3, 4, 4, 5, 5, 6], [StatRegistry.MAGIC_ATK, 3, 4, 4, 5, 5, 6]],
}
## [affix id, stat, minimum, maximum]
const _DEFENSE_AFFIXES: Array = [
	[&"guard", StatRegistry.PHYSICAL_DEF, 1, 2],
	[&"ward", StatRegistry.MAGIC_DEF, 1, 2],
	[&"stamina", StatRegistry.MAX_HP, 2, 4],
]
## Ring excludes guard/ward.
const _RING_AFFIXES: Array = [
	[&"stamina", StatRegistry.MAX_HP, 2, 4],
	[&"might", StatRegistry.PHYSICAL_ATK, 1, 3],
	[&"sorcery", StatRegistry.MAGIC_ATK, 1, 3],
]


static func template_id(slot: StringName) -> StringName:
	return StringName(ID_PREFIX + String(slot)) if SLOTS.has(slot) else &""


## Fresh typed templates in slot order. Fails closed as a whole.
static func compile(diag: ValidationResult) -> Array[V101ItemTemplate]:
	var rows: Array[V101ItemTemplate] = []
	if diag == null or not diag.is_valid():
		return rows
	for slot: StringName in SLOTS:
		var template := V101ItemTemplate.new()
		template.template_id = template_id(slot)
		template.slot_id = slot
		template.tier = TIER
		template.min_character_level = LEVEL
		template.min_class_rank = &"base"
		template.class_eligibility = V101ItemTemplate.CLASSES.duplicate()
		template.roll_schema_version = V101ItemTemplate.ROLL_SCHEMA_V2
		template.allowed_quality_ids = QUALITIES.duplicate()
		template.affix_pool_id = _RING_POOL if slot == &"ring" else _DEFENSE_POOL
		for index: int in QUALITIES.size():
			for main: Array in _MAIN[slot]:
				template.main_roll_rules.append(ItemRollRule.create(QUALITIES[index], &"",
					main[0], StatRegistry.FLAT, main[1 + index * 2], main[2 + index * 2]))
		for quality: StringName in _AFFIX_QUALITIES:
			for affix: Array in (_RING_AFFIXES if slot == &"ring" else _DEFENSE_AFFIXES):
				template.affix_rules.append(ItemRollRule.create(quality, affix[0], affix[1],
					StatRegistry.FLAT, affix[2], affix[3]))
		diag.merge(template.validate())
		if not diag.is_valid():
			return []
		rows.append(template)
	return rows


## The complete mixed slot table (weapon first), total 100.
static func slot_weights() -> Array[V101W2EquipmentRewards.SlotWeight]:
	var rows: Array[V101W2EquipmentRewards.SlotWeight] = [
		V101W2EquipmentRewards.SlotWeight.create(&"weapon", WEAPON_WEIGHT)]
	for slot: StringName in SLOTS:
		rows.append(V101W2EquipmentRewards.SlotWeight.create(slot, SLOT_WEIGHTS[slot]))
	return rows
