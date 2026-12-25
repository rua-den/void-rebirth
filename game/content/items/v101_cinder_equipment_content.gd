class_name V101CinderEquipmentContent
extends RefCounted
## Area 04's Tier II equipment reuses the five enabled weapon families and
## the existing wearable slots. Chest and pants get twice their stock weight.

const TIER: int = 2
const LEVEL: int = 30
const FAVORED_SLOTS: Array[StringName] = [&"chest", &"pants"]
const _PREFIX: String = "w2_cinder_t2_"
const _NAMES: Dictionary = {
	&"sword": "Cinderforged Sword", &"slingshot": "Cinderforged Slingshot",
	&"wand": "Cinderforged Wand", &"gloves": "Cinderforged Gloves",
	&"dagger": "Cinderforged Dagger", &"helmet": "Ashguard Helm",
	&"chest": "Cinderforged Plate", &"pants": "Ashguard Greaves",
	&"wear_gloves": "Ashguard Gauntlets", &"boots": "Ashguard Boots",
	&"necklace": "Ember Pendant", &"ring": "Coal Band",
}


static func template_id(slot_or_family: StringName, wearable: bool = false) -> StringName:
	var key := &"wear_gloves" if wearable and slot_or_family == &"gloves" else slot_or_family
	return StringName(_PREFIX + String(key)) if _NAMES.has(key) else &""


static func display_name(id: StringName) -> String:
	var value := String(id)
	return _NAMES.get(StringName(value.trim_prefix(_PREFIX)), "") if value.begins_with(_PREFIX) else ""


static func slot_weights() -> Array[V101W2EquipmentRewards.SlotWeight]:
	var rows := V101W2WearableContent.slot_weights()
	for row: V101W2EquipmentRewards.SlotWeight in rows:
		if FAVORED_SLOTS.has(row.slot_id):
			row.weight *= 2
	return rows


static func compile(stock: Dictionary, diag: ValidationResult) -> Array[V101ItemTemplate]:
	var rows: Array[V101ItemTemplate] = []
	var ids: Array[StringName] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		ids.append(V101W2TrialWeaponDefinitions.schema2_template_id(family))
	for slot: StringName in V101W2WearableContent.SLOTS:
		ids.append(V101W2WearableContent.template_id(slot))
	for id: StringName in ids:
		var source: V101ItemTemplate = stock.get(id)
		if source == null:
			diag.add(ValidationResult.CODE_NULL_VALUE, String(id), "cinder_equipment", "Stock template is required.")
			return []
		var item := source.duplicate_template()
		var wearable := item.slot_id != &"weapon"
		item.template_id = template_id(item.slot_id if wearable else item.weapon_family_id, wearable)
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
