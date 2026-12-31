class_name V101ItemTemplate
extends RefCounted
## C04 equipment definition (read-only after catalog validation).
## V1 ItemTemplate remains legacy only. Catalogs supply authored equipment and rolls.

const SLOT_ORDER: Array[StringName] = [
	&"weapon", &"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring",
]
const ROLL_SCHEMA_V1: int = 1
const ROLL_SCHEMA_V2: int = 2
const W2_TEMPLATE_PREFIX: String = "w2_"
const W2_TRIAL_TEMPLATE_PREFIX: String = "w2_trial_"
const W2_TRIAL_SCHEMA2_TEMPLATE_PREFIX: String = "w2_trial_v2_"
const QUALITY_COUNTS: Dictionary = {&"bronze": 1, &"silver": 2}
const _W2_QUALITY_COUNTS: Dictionary = {&"bronze": 0, &"silver": 1, &"gold": 2}
const FAMILY_CLASSES: Dictionary = {
	&"sword": &"warrior", &"saber": &"warrior", &"hammer": &"warrior",
	&"slingshot": &"archer", &"bow": &"archer", &"crossbow": &"archer",
	&"wand": &"wizard", &"rod": &"wizard", &"spellbook": &"wizard",
	&"gloves": &"brawler", &"knuckle_dusters": &"brawler", &"claws": &"brawler",
	&"dagger": &"assassin", &"curved_sword": &"assassin", &"dual_blades": &"assassin",
}
## V101-D89/D100: minimum level and exact class rank of every tier above the first.
const _TIER_GATES: Dictionary = {2: [30, &"rank_1"], 3: [55, &"rank_1"],
	4: [80, &"rank_2"], 5: [150, &"rank_3"]}
const TRIAL_FAMILIES: Array[StringName] = [&"sword", &"slingshot", &"wand", &"gloves", &"dagger"]
const RANK_I_WEAPON_FAMILIES: Array[StringName] = [&"saber", &"hammer", &"claws", &"knuckle_dusters", &"crossbow", &"bow", &"dual_blades", &"rod", &"spellbook", &"curved_sword"]
const CLASSES: Array[StringName] = [&"base", &"warrior", &"archer", &"wizard", &"brawler", &"assassin"]

var template_id: StringName = &""
var category: StringName = &"equipment"
var slot_id: StringName = &""
var weapon_family_id: StringName = &""
var class_eligibility: Array[StringName] = []
var tier: int = 1
var min_character_level: int = 1
var min_class_rank: StringName = &"base"
## Every template ID binds one immutable roll schema. W2 templates use new IDs
## so a legacy catalog refuses them rather than attempting to reinterpret them.
var roll_schema_version: int = ROLL_SCHEMA_V1
var allowed_quality_ids: Array[StringName] = [&"bronze", &"silver"]
var main_roll_rules: Array[ItemRollRule] = []
var affix_pool_id: StringName = &""
## Resolved authored pool for this pilot. Catalog will own pool lookup when shared.
var affix_rules: Array[ItemRollRule] = []
var visual_key: StringName = &""
var icon_key: StringName = &""


static func weapon_families() -> Array[StringName]:
	var families := TRIAL_FAMILIES.duplicate()
	families.append_array(RANK_I_WEAPON_FAMILIES)
	return families


static func supports_weapon_family(family: StringName) -> bool:
	return TRIAL_FAMILIES.has(family) or RANK_I_WEAPON_FAMILIES.has(family)


static func is_weapon_family_eligible(family: StringName, class_id: StringName,
		rank_id: StringName) -> bool:
	if rank_id == &"base":
		return class_id == &"base" and TRIAL_FAMILIES.has(family)
	return RankRules.has(rank_id) and supports_weapon_family(family) and FAMILY_CLASSES[family] == class_id


static func valid_id(id: StringName) -> bool:
	var s := String(id)
	if s.is_empty():
		return false
	for index: int in s.length():
		var c := s.unicode_at(index)
		if c >= 97 and c <= 122:
			continue
		if index > 0 and ((c >= 48 and c <= 57) or c == 95):
			continue
		return false
	return true


## Exact persisted secondary count, or -1 for a quality outside this schema.
## Gold source eligibility belongs to the reward producer, not this contract.
func required_affix_count(quality: StringName) -> int:
	match roll_schema_version:
		ROLL_SCHEMA_V1:
			return QUALITY_COUNTS.get(quality, -1)
		ROLL_SCHEMA_V2:
			return _W2_QUALITY_COUNTS.get(quality, -1)
	return -1


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source := String(template_id)
	if (roll_schema_version != ROLL_SCHEMA_V1 and (roll_schema_version != ROLL_SCHEMA_V2
			or not source.begins_with(W2_TEMPLATE_PREFIX))):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "roll_schema_version",
			"Unsupported schema or schema 2 template without a distinct W2 ID.")
	# Retain A01 fixture IDs, but never let either trial namespace mean a second schema.
	if source.begins_with(W2_TRIAL_TEMPLATE_PREFIX):
		var trial_schema := ROLL_SCHEMA_V2 if source.begins_with(W2_TRIAL_SCHEMA2_TEMPLATE_PREFIX) else ROLL_SCHEMA_V1
		if roll_schema_version != trial_schema:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "roll_schema_version",
				"Trial template ID is reserved for another roll schema.")
	if not valid_id(template_id) or not valid_id(affix_pool_id):
		result.add(ValidationResult.CODE_EMPTY_ID, source, "ids", "Stable template/pool IDs required.")
	if category != &"equipment" or not SLOT_ORDER.has(slot_id):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "slot_id", "W1 equipment slot required.")
	if (slot_id == &"weapon" and not FAMILY_CLASSES.has(weapon_family_id)) \
			or (slot_id != &"weapon" and weapon_family_id != &""):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "weapon_family_id", "Weapon family/slot mismatch.")
	if (tier != 1 and not _TIER_GATES.has(tier)) or min_character_level < 1 \
			or min_character_level > RankRules.MAX_LEVEL or not RankRules.has(min_class_rank) \
			or (_TIER_GATES.has(tier) and (roll_schema_version != ROLL_SCHEMA_V2
				or min_character_level < _TIER_GATES[tier][0] or min_class_rank != _TIER_GATES[tier][1])):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "eligibility", "Invalid tier, rank or level requirement.")
	var classes_seen: Dictionary = {}
	for id: StringName in class_eligibility:
		if not CLASSES.has(id) or classes_seen.has(id):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "class_eligibility", "Unknown or repeated class.")
		classes_seen[id] = true
	if class_eligibility.is_empty():
		result.add(ValidationResult.CODE_EMPTY_ID, source, "class_eligibility", "Explicit eligible classes required.")
	if allowed_quality_ids.is_empty():
		result.add(ValidationResult.CODE_EMPTY_ID, source, "allowed_quality_ids", "Quality required.")
	var qualities_seen: Dictionary = {}
	for quality: StringName in allowed_quality_ids:
		var required_affixes := required_affix_count(quality)
		if required_affixes < 0 or qualities_seen.has(quality):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "allowed_quality_ids", "Unknown or repeated quality.")
			continue
		qualities_seen[quality] = true
		var main_count := _validate_rules(main_roll_rules, quality, false, result)
		var affix_count := _validate_rules(affix_rules, quality, true, result)
		if main_count < 1 or affix_count < required_affixes:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, String(quality), "Insufficient main/affix rules.")
	for rows: Array in [main_roll_rules, affix_rules]:
		for rule: ItemRollRule in rows:
			if rule == null or not allowed_quality_ids.has(rule.quality_id):
				result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "roll_rules", "Null rule or unsupported quality.")
	return result


func _validate_rules(rules: Array[ItemRollRule], quality: StringName, affix: bool,
		result: ValidationResult) -> int:
	var seen: Dictionary = {}
	var count: int = 0
	for rule: ItemRollRule in rules:
		if rule == null or rule.quality_id != quality:
			continue
		count += 1
		result.merge(rule.validate(template_id, "roll_rules"))
		var key: String = String(rule.affix_id) if affix else "%s:%s" % [rule.stat_id, rule.kind]
		if (affix and not valid_id(rule.affix_id)) or (not affix and rule.affix_id != &"") or seen.has(key):
			result.add(ValidationResult.CODE_DUPLICATE_ID, String(template_id), "roll_rules", "Invalid or repeated roll identity.")
		seen[key] = true
	return count


## Character rank/class consistency is checked here as defense in depth. Profile owns identity.
func is_eligible(class_id: StringName, rank_id: StringName, level: int) -> bool:
	if not validate().is_valid() or not class_eligibility.has(class_id) or level < min_character_level:
		return false
	if rank_id == &"base":
		if class_id != &"base" or level > 30 or min_class_rank != &"base":
			return false
		return slot_id != &"weapon" or is_weapon_family_eligible(weapon_family_id, class_id, rank_id)
	if class_id == &"base" or level < RankRules.promote_level(rank_id) or level > RankRules.cap(rank_id) \
			or not RankRules.allows(rank_id, min_class_rank):
		return false
	return slot_id != &"weapon" or is_weapon_family_eligible(weapon_family_id, class_id, rank_id)

## Called once when importing a validated authored catalog into an owner.
## No reference to the caller's arrays or roll-rule objects is retained.
func duplicate_template() -> V101ItemTemplate:
	var copy := V101ItemTemplate.new()
	copy.template_id = template_id
	copy.category = category
	copy.slot_id = slot_id
	copy.weapon_family_id = weapon_family_id
	copy.class_eligibility = class_eligibility.duplicate()
	copy.tier = tier
	copy.min_character_level = min_character_level
	copy.min_class_rank = min_class_rank
	copy.roll_schema_version = roll_schema_version
	copy.allowed_quality_ids = allowed_quality_ids.duplicate()
	copy.affix_pool_id = affix_pool_id
	copy.visual_key = visual_key
	copy.icon_key = icon_key
	for rule: ItemRollRule in main_roll_rules:
		copy.main_roll_rules.append(ItemRollRule.create(rule.quality_id, rule.affix_id,
			rule.stat_id, rule.kind, rule.minimum, rule.maximum))
	for rule: ItemRollRule in affix_rules:
		copy.affix_rules.append(ItemRollRule.create(rule.quality_id, rule.affix_id,
			rule.stat_id, rule.kind, rule.minimum, rule.maximum))
	return copy
