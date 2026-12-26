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
	var sources: Dictionary[StringName, StringName] = {}
	var starter_by_class: Dictionary[StringName, StringName] = {}
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var id := V101W2TrialWeaponDefinitions.schema2_template_id(family)
		sources[family] = id
		starter_by_class[V101ItemTemplate.FAMILY_CLASSES[family]] = id
	for slot: StringName in V101W2WearableContent.SLOTS:
		sources[&"wear_gloves" if slot == &"gloves" else slot] = V101W2WearableContent.template_id(slot)
	for family: StringName in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
		sources[family] = starter_by_class[V101ItemTemplate.FAMILY_CLASSES[family]]
	for key: StringName in sources:
		var id: StringName = sources[key]
		var source: V101ItemTemplate = stock.get(id)
		if source == null:
			diag.add(ValidationResult.CODE_NULL_VALUE, String(id), "tier_two_equipment", "Stock template is required.")
			return []
		var item := source.duplicate_template()
		item.template_id = StringName(prefix + String(key))
		item.tier = tier
		item.min_character_level = floor_level(tier)
		item.min_class_rank = &"rank_1"
		item.class_eligibility.erase(&"base")
		if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(key):
			item.weapon_family_id = key
			item.visual_key = StringName("weapon_%s_t%d_%s" % [V101ItemTemplate.FAMILY_CLASSES[key], tier, key])
			item.icon_key = item.visual_key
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
