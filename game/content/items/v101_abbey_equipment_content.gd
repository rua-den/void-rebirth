class_name V101AbbeyEquipmentContent
extends RefCounted
## Area 05 stays Tier II; weights favor two existing MDEF-bearing slots.
## Tideward Helm trades 2 flat physical defense for 2 magic defense on every
## quality, preserving the Cinder total defense budget; Rosary keeps HP/MDEF.

const TIER: int = V101TierTwoEquipmentContent.TIER
const LEVEL: int = V101TierTwoEquipmentContent.LEVEL
const FAVORED_SLOTS: Array[StringName] = [&"helmet", &"necklace"]
const _PREFIX: String = "w2_abbey_t2_"
const _NAMES: Dictionary = {
	&"sword": "Tideward Sword", &"slingshot": "Tideward Slingshot",
	&"wand": "Tideward Wand", &"gloves": "Tideward Gloves",
	&"dagger": "Tideward Dagger", &"helmet": "Tideward Helm",
	&"chest": "Abbey Plate", &"pants": "Abbey Greaves",
	&"wear_gloves": "Tideward Gauntlets", &"boots": "Tideward Boots",
	&"necklace": "Drowned Rosary", &"ring": "Tideward Ring",
	&"saber": "Tideward Saber", &"hammer": "Tideward Hammer", &"claws": "Tideward Claws",
	&"knuckle_dusters": "Tideward Knuckle Dusters",
	&"crossbow": "Tideward Crossbow",
	&"dual_blades": "Tideward Dual Blades",
	&"curved_sword": "Tideward Curved Sword",
	&"spellbook": "Tideward Spellbook",
	&"rod": "Tideward Rod",
	&"bow": "Tideward Bow",
}


static func template_id(slot_or_family: StringName, wearable: bool = false) -> StringName:
	var key := &"wear_gloves" if wearable and slot_or_family == &"gloves" else slot_or_family
	return StringName(_PREFIX + String(key)) if _NAMES.has(key) else &""


static func display_name(id: StringName) -> String:
	var value := String(id)
	return _NAMES.get(StringName(value.trim_prefix(_PREFIX)), "") if value.begins_with(_PREFIX) else ""


static func slot_weights() -> Array[V101W2EquipmentRewards.SlotWeight]:
	return V101TierTwoEquipmentContent.slot_weights(FAVORED_SLOTS)


static func compile(stock: Dictionary, diag: ValidationResult) -> Array[V101ItemTemplate]:
	var rows := V101TierTwoEquipmentContent.compile(stock, diag, _PREFIX)
	for item: V101ItemTemplate in rows:
		if item.slot_id != &"helmet":
			continue
		for rule: ItemRollRule in item.main_roll_rules:
			if rule.stat_id == StatRegistry.PHYSICAL_DEF or rule.stat_id == StatRegistry.MAGIC_DEF:
				var delta := 2 if rule.stat_id == StatRegistry.MAGIC_DEF else -2
				rule.minimum += delta
				rule.maximum += delta
		diag.merge(item.validate())
		if not diag.is_valid():
			return []
	return rows
