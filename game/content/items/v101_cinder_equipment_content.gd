class_name V101CinderEquipmentContent
extends RefCounted
## Area 04's Tier II equipment shares the frontier weapon and wearable pools.
## Chest and pants get twice their stock weight.

const TIER: int = V101TierTwoEquipmentContent.TIER
const LEVEL: int = V101TierTwoEquipmentContent.LEVEL
const FAVORED_SLOTS: Array[StringName] = [&"chest", &"pants"]
const _PREFIX: String = "w2_cinder_t2_"
const _NAMES: Dictionary = {
	&"sword": "Cinderforged Sword", &"slingshot": "Cinderforged Slingshot",
	&"wand": "Cinderforged Wand", &"gloves": "Cinderforged Gloves",
	&"dagger": "Cinderforged Dagger", &"helmet": "Ashguard Helm",
	&"chest": "Cinderforged Plate", &"pants": "Ashguard Greaves",
	&"wear_gloves": "Ashguard Gauntlets", &"boots": "Ashguard Boots",
	&"necklace": "Ember Pendant", &"ring": "Coal Band",
	&"saber": "Cinderforged Saber", &"hammer": "Cinderforged Hammer", &"claws": "Cinderforged Claws",
	&"knuckle_dusters": "Cinderforged Knuckle Dusters",
	&"crossbow": "Cinderforged Crossbow",
	&"dual_blades": "Cinderforged Dual Blades",
	&"curved_sword": "Cinderforged Curved Sword",
	&"spellbook": "Cinderforged Spellbook",
	&"rod": "Cinderforged Rod",
	&"bow": "Cinderforged Bow",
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
	return V101TierTwoEquipmentContent.compile(stock, diag, _PREFIX)
