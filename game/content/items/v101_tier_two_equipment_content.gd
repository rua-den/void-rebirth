class_name V101TierTwoEquipmentContent
extends RefCounted
## Shared frontier tier compiler (historical TierTwo class name). Area authors supply distinct stable prefixes,
## slot preferences, and any existing-stat budget redistribution.

const TIER: int = 2
const LEVEL: int = 30
const TIER_THREE: int = 3
const LEVEL_THREE: int = 55
## V101-D100: Tier IV needs Rank II, Tier V Rank III.
const TIER_FOUR: int = 4
const LEVEL_FOUR: int = RankRules.RANK_1_CAP
const TIER_FIVE: int = 5
const LEVEL_FIVE: int = RankRules.RANK_2_CAP
## Flat rolls in tenths of Tier I: SKILLS_AND_WEAPONS 1.1 and 1.2, then V101-D100.
const _FLAT_TENTHS: Dictionary = {TIER: 22, TIER_THREE: 40, TIER_FOUR: 64, TIER_FIVE: 96}


static func floor_level(tier: int) -> int:
	match tier:
		1: return 1
		TIER: return LEVEL
		TIER_THREE: return LEVEL_THREE
		TIER_FOUR: return LEVEL_FOUR
		TIER_FIVE: return LEVEL_FIVE
	return -1


static func floor_rank(tier: int) -> StringName:
	match tier:
		1: return RankRules.BASE
		TIER, TIER_THREE: return RankRules.RANK_1
		TIER_FOUR: return RankRules.RANK_2
		TIER_FIVE: return RankRules.RANK_3
	return &""


## Tier IV and V have no art of their own: they wear Tier III's (V101-D100).
static func art_tier(tier: int) -> int:
	return mini(tier, TIER_THREE)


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
	if not _FLAT_TENTHS.has(tier):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "frontier_equipment", "tier", "Only authored Tier II to V frontier pools are admitted.")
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
		item.min_class_rank = floor_rank(tier)
		item.class_eligibility.erase(&"base")
		if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(key):
			item.weapon_family_id = key
			item.visual_key = StringName("weapon_%s_t%d_%s" % [V101ItemTemplate.FAMILY_CLASSES[key], art_tier(tier), key])
			item.icon_key = item.visual_key
		item.affix_pool_id = StringName(String(item.template_id) + "_affixes")
		for rules: Array in [item.main_roll_rules, item.affix_rules]:
			for rule: ItemRollRule in rules:
				rule.minimum = scale_flat(rule.minimum, tier)
				rule.maximum = scale_flat(rule.maximum, tier)
		diag.merge(item.validate())
		if not diag.is_valid():
			return []
		rows.append(item)
	return rows


## Tier II ×2.2, III ×4.0, IV ×6.4, V ×9.6, rounded half up.
@warning_ignore("integer_division")
static func scale_flat(value: int, tier: int) -> int:
	return (int(_FLAT_TENTHS[tier]) * value + 5) / 10
