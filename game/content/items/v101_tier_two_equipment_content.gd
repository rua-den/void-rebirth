class_name V101TierTwoEquipmentContent
extends RefCounted
## Shared frontier tier compiler (historical TierTwo class name). Area authors supply distinct stable prefixes,
## slot preferences, and any existing-stat budget redistribution.

const TIER: int = 2
const LEVEL: int = 30
const TIER_THREE: int = 3
const LEVEL_THREE: int = 55


static func floor_level(tier: int) -> int:
	match tier:
		1: return 1
		TIER: return LEVEL
		TIER_THREE: return LEVEL_THREE
	return -1


static func slot_weights(favored: Array[StringName]) -> Array[V101W2EquipmentRewards.SlotWeight]:
	var rows := V101W2WearableContent.slot_weights()
	for row: V101W2EquipmentRewards.SlotWeight in rows:
		if favored.has(row.slot_id):
			row.weight *= 2
	return rows


static func compile(stock: Dictionary, diag: ValidationResult, prefix: String,
		tier: int = TIER) -> Array[V101ItemTemplate]:
	var rows: Array[V101ItemTemplate] = []
	if diag == null or not diag.is_valid():
		return rows
	if tier not in [TIER, TIER_THREE]:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "frontier_equipment", "tier", "Only authored Tier II/III frontier pools are admitted.")
		return rows
	var ids: Array[StringName] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		ids.append(V101W2TrialWeaponDefinitions.schema2_template_id(family))
	for slot: StringName in V101W2WearableContent.SLOTS:
		ids.append(V101W2WearableContent.template_id(slot))
	for id: StringName in ids:
		var source: V101ItemTemplate = stock.get(id)
		if source == null:
			diag.add(ValidationResult.CODE_NULL_VALUE, String(id), "tier_two_equipment", "Stock template is required.")
			return []
		var item := source.duplicate_template()
		var wearable := item.slot_id != &"weapon"
		var key := item.slot_id if wearable else item.weapon_family_id
		if wearable and key == &"gloves":
			key = &"wear_gloves"
		item.template_id = StringName(prefix + String(key))
		item.tier = tier
		item.min_character_level = floor_level(tier)
		item.min_class_rank = &"rank_1"
		item.class_eligibility.erase(&"base")
		item.affix_pool_id = StringName(String(item.template_id) + "_affixes")
		for rules: Array in [item.main_roll_rules, item.affix_rules]:
			for rule: ItemRollRule in rules:
				rule.minimum = _scale_flat(rule.minimum, tier)
				rule.maximum = _scale_flat(rule.maximum, tier)
		diag.merge(item.validate())
		if not diag.is_valid():
			return []
		rows.append(item)
	return rows


## SKILLS_AND_WEAPONS 1.1 and 1.2: Tier II ×2.2, Tier III ×4.0, rounded half up.
@warning_ignore("integer_division")
static func _scale_flat(value: int, tier: int) -> int:
	return ((22 if tier == TIER else 40) * value + 5) / 10
