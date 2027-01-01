class_name V101RustEquipmentContent
extends RefCounted
## Area 06 has two explicit tier pools with unchanged quality/gate mechanics.
## Tiers III to V of the same pool also serve Areas 07 and 08 (V101-D100).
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


const TIERS: Array[int] = [2, 3, 4, 5]


static func _prefix(tier: int) -> String:
	return "w2_rust_t%d_" % tier if TIERS.has(tier) else ""


## 0 for an id outside this pool.
static func tier_of(id: StringName) -> int:
	for tier: int in TIERS:
		if String(id).begins_with(_prefix(tier)) and _KEY_LABELS.has(StringName(String(id).trim_prefix(_prefix(tier)))):
			return tier
	return 0


## The slot or family part of a pool id (wearable gloves are `wear_gloves`); empty outside it.
static func key_of(id: StringName) -> StringName:
	var tier := tier_of(id)
	return &"" if tier == 0 else StringName(String(id).trim_prefix(_prefix(tier)))


static func template_id(slot_or_family: StringName, wearable: bool = false, tier: int = 3) -> StringName:
	var key := &"wear_gloves" if wearable and slot_or_family == &"gloves" else slot_or_family
	var prefix := _prefix(tier)
	return StringName(prefix + String(key)) if not prefix.is_empty() and _KEY_LABELS.has(key) else &""


## Tier IV and V reuse the Tier III names, as they reuse its art (V101-D100).
static func display_name(id: StringName) -> String:
	var tier := tier_of(id)
	if tier == 0:
		return ""
	var key := key_of(id)
	if key == &"ring":
		return "Ironheart Ring" if tier == 2 else "Forgeheart Ring"
	return ("Gearforged " if tier == 2 else "Overforged ") + String(_KEY_LABELS[key])


static func slot_weights() -> Array[V101W2EquipmentRewards.SlotWeight]:
	return V101TierTwoEquipmentContent.slot_weights(FAVORED_SLOTS)


static func compile(stock: Dictionary, diag: ValidationResult, tier: int) -> Array[V101ItemTemplate]:
	var rows := V101TierTwoEquipmentContent.compile(stock, diag, _prefix(tier), tier)
	if rows.is_empty():
		return rows
	# One Tier I point at the tier's own scale: 2, 4, 6, 10.
	var transfer := V101TierTwoEquipmentContent.scale_flat(1, tier)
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
