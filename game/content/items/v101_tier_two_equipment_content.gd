class_name V101TierTwoEquipmentContent
extends RefCounted
## Shared Tier II compiler. New area authors supply distinct stable prefixes,
## slot preferences, and any existing-stat budget redistribution.

const TIER: int = 2
const LEVEL: int = 30


static func slot_weights(favored: Array[StringName]) -> Array[V101W2EquipmentRewards.SlotWeight]:
	var rows := V101W2WearableContent.slot_weights()
	for row: V101W2EquipmentRewards.SlotWeight in rows:
		if favored.has(row.slot_id):
			row.weight *= 2
	return rows


static func compile(stock: Dictionary, diag: ValidationResult, prefix: String) -> Array[V101ItemTemplate]:
	var rows: Array[V101ItemTemplate] = []
	if diag == null or not diag.is_valid():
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
		item.tier = TIER
		item.min_character_level = LEVEL
		item.min_class_rank = &"rank_1"
		item.class_eligibility.erase(&"base")
		item.affix_pool_id = StringName(String(item.template_id) + "_affixes")
		for rules: Array in [item.main_roll_rules, item.affix_rules]:
			for rule: ItemRollRule in rules:
				rule.minimum = _scale_flat(rule.minimum)
				rule.maximum = _scale_flat(rule.maximum)
		diag.merge(item.validate())
		if not diag.is_valid():
			return []
		rows.append(item)
	return rows


## SKILLS_AND_WEAPONS 1.1 and 1.2 use a 2.2× multiplier, rounded half up.
@warning_ignore("integer_division")
static func _scale_flat(value: int) -> int:
	return (22 * value + 5) / 10
