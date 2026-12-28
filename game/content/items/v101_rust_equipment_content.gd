class_name V101RustEquipmentContent
extends RefCounted
## Area 06 has two explicit tier pools with unchanged quality/gate mechanics.
## Weapon and ring weights favor existing offense. Ring trades flat MATK for
## equal PATK within the same tier budget; all live weapon families can drop.

const FAVORED_SLOTS: Array[StringName] = [&"weapon", &"ring"]
const _KEY_LABELS: Dictionary = {
	&"sword": "Sword", &"slingshot": "Slingshot", &"wand": "Wand",
	&"gloves": "Gloves", &"dagger": "Dagger", &"helmet": "Helm",
	&"chest": "Plate", &"pants": "Greaves", &"wear_gloves": "Gauntlets",
	&"boots": "Boots", &"necklace": "Pendant", &"ring": "Ring",
	&"saber": "Saber", &"hammer": "Hammer", &"claws": "Claws",
	&"knuckle_dusters": "Knuckle Dusters",
	&"crossbow": "Crossbow",
	&"dual_blades": "Dual Blades",
	&"curved_sword": "Curved Sword",
	&"spellbook": "Spellbook",
	&"rod": "Rod",
	&"bow": "Bow",
}


static func _prefix(tier: int) -> String:
	return "w2_rust_t%d_" % tier if tier in [2, 3] else ""


static func template_id(slot_or_family: StringName, wearable: bool = false, tier: int = 3) -> StringName:
	var key := &"wear_gloves" if wearable and slot_or_family == &"gloves" else slot_or_family
	var prefix := _prefix(tier)
	return StringName(prefix + String(key)) if not prefix.is_empty() and _KEY_LABELS.has(key) else &""


static func display_name(id: StringName) -> String:
	for tier: int in [2, 3]:
		var value := String(id)
		if not value.begins_with(_prefix(tier)):
			continue
		var key := StringName(value.trim_prefix(_prefix(tier)))
		if not _KEY_LABELS.has(key):
			return ""
		if key == &"ring":
			return "Ironheart Ring" if tier == 2 else "Forgeheart Ring"
		return ("Gearforged " if tier == 2 else "Overforged ") + String(_KEY_LABELS[key])
	return ""


static func slot_weights() -> Array[V101W2EquipmentRewards.SlotWeight]:
	return V101TierTwoEquipmentContent.slot_weights(FAVORED_SLOTS)


static func compile(stock: Dictionary, diag: ValidationResult, tier: int) -> Array[V101ItemTemplate]:
	var rows := V101TierTwoEquipmentContent.compile(stock, diag, _prefix(tier), tier)
	var transfer := 2 if tier == 2 else 4
	for item: V101ItemTemplate in rows:
		if item.slot_id != &"ring":
			continue
		for rule: ItemRollRule in item.main_roll_rules:
			if rule.stat_id == StatRegistry.PHYSICAL_ATK or rule.stat_id == StatRegistry.MAGIC_ATK:
				var delta := transfer if rule.stat_id == StatRegistry.PHYSICAL_ATK else -transfer
				rule.minimum += delta
				rule.maximum += delta
		diag.merge(item.validate())
		if not diag.is_valid():
			return []
	return rows
