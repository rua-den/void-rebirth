class_name GearDisplay
extends RefCounted
## Pure display mapping from an item template id to how it looks on the player rig. Shared with the
## inventory screen (V10): name, description and icon key never alter stats or the catalog.
## Slots: weapon / armor / trinket. Unknown or empty ids resolve to the slot's default class look.

const SLOT_WEAPON: StringName = &"weapon"
const SLOT_ARMOR: StringName = &"armor"
const SLOT_TRINKET: StringName = &"trinket"
const SLOTS: Array[StringName] = [SLOT_WEAPON, SLOT_ARMOR, SLOT_TRINKET]
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")


## Immutable-by-convention descriptor of one gear look.
class Entry extends RefCounted:
	var template_id: StringName = &""
	var slot: StringName = &""
	# The committed typed weapon row can additionally attest to its family.
	var weapon_family: StringName = &""
	## 0 = default class look, 1..3 = catalog tier.
	var tier: int = 0
	var known: bool = false
	var display_name: String = ""
	var description: String = ""
	var warrior_form: String = ""
	var mage_form: String = ""
	## Committed rarity of a typed row, for frame tint only; never selects art.
	var quality: StringName = &""
	## Stable key for an icon (inventory V10 draws or loads by this key).
	var icon_key: StringName = &""
	var primary: Color = Color.WHITE
	var secondary: Color = Color.WHITE
	var accent: Color = Color.WHITE

	func form_for(class_id: StringName) -> String:
		return mage_form if class_id == &"mage" else warrior_form

	func is_default() -> bool:
		return tier == 0


static func known_ids() -> Array[StringName]:
	return [
		&"rusted_blade", &"iron_falchion", &"warden_edge",
		&"patched_hide", &"ironbound_mail", &"hollow_plate",
		&"bone_charm", &"ember_sigil", &"void_shard",
	]


static func is_known(template_id: StringName) -> bool:
	return known_ids().has(template_id)


## Descriptor for a template id; unknown ids yield the default look of `slot_hint` (known=false).
static func describe(template_id: StringName, slot_hint: StringName = &"") -> Entry:
	# W2 wearables are known only under their own slot.
	if slot_hint != &"" and Wearables.slot_of(template_id) == slot_hint:
		var worn := _entry(template_id, slot_hint, Wearables.tier_of(template_id), Wearables.display_name(template_id),
			"", "", "", &"gear_none", Color.WHITE, Color.WHITE, Color.WHITE)
		return worn
	match template_id:
		&"rusted_blade":
			return _entry(template_id, SLOT_WEAPON, 1, "Rusted Blade",
				"A pitted blade held together by habit. Mages carry it as a notched, rust-banded staff.",
				"notched rusted sword", "rust-banded gnarled staff", &"weapon_rusted",
				Color("8a8f98"), Color("a8582c"), Color("c98a4b"))
		&"iron_falchion":
			return _entry(template_id, SLOT_WEAPON, 2, "Iron Falchion",
				"A curved, well-kept falchion with a brass knuckle guard. Mages carry it as an iron-forked staff.",
				"curved iron falchion", "iron-forked crystal staff", &"weapon_falchion",
				Color("c3ccd8"), Color("b8863c"), Color("e6c27c"))
		&"warden_edge":
			return _entry(template_id, SLOT_WEAPON, 3, "Warden Edge",
				"A long void-forged edge that hums near hollow things. Mages carry it as a floating-orb staff.",
				"void-edged greatblade", "void orb staff", &"weapon_warden",
				Color("3a3358"), Color("8a5cf0"), Color("c8a8ff"))
		&"patched_hide":
			return _entry(template_id, SLOT_ARMOR, 1, "Patched Hide",
				"Stitched leather, more patch than hide. Light, and better than nothing.",
				"stitched leather kit", "patched cloth robe", &"armor_hide",
				Color("6e4d36"), Color("4a3324"), Color("b88a5a"))
		&"ironbound_mail":
			return _entry(template_id, SLOT_ARMOR, 2, "Ironbound Mail",
				"Riveted iron plates over mail, with pauldrons and greaves.",
				"riveted iron plate", "iron-studded robe", &"armor_mail",
				Color("8b99ad"), Color("4a5568"), Color("d8e0e8"))
		&"hollow_plate":
			return _entry(template_id, SLOT_ARMOR, 3, "Hollow Plate",
				"Dark plate with void light in its seams, taken from the hollow dead.",
				"void-seamed black plate", "void-threaded mantle robe", &"armor_hollow",
				Color("2c2646"), Color("181428"), Color("8a5cf0"))
		&"bone_charm":
			return _entry(template_id, SLOT_TRINKET, 1, "Bone Charm",
				"A small bone totem on a cord at the belt.",
				"belt bone charm", "belt bone charm", &"trinket_bone",
				Color("e4dcc8"), Color("a79c84"), Color("f3ecd9"))
		&"ember_sigil":
			return _entry(template_id, SLOT_TRINKET, 2, "Ember Sigil",
				"A glowing ember sigil pinned over the heart.",
				"chest ember sigil", "chest ember sigil", &"trinket_ember",
				Color("ff9a3c"), Color("c2541c"), Color("ffd27a"))
		&"void_shard":
			return _entry(template_id, SLOT_TRINKET, 3, "Void Shard",
				"A shard of the void that hovers at the shoulder.",
				"floating void shard", "floating void shard", &"trinket_void",
				Color("8a5cf0"), Color("4a2c96"), Color("d2b8ff"))
	var fallback: Entry = default_for(slot_hint)
	fallback.template_id = template_id
	return fallback


static func default_for(slot: StringName) -> Entry:
	match slot:
		SLOT_WEAPON:
			return _default(slot, "Plain Weapon", "plain short sword", "plain wooden staff", &"weapon_plain",
				Color("a9b2bf"), Color("6a5438"), Color("d8e0e8"))
		SLOT_ARMOR:
			return _default(slot, "Plain Clothes", "cloth tunic", "cloth robe", &"armor_plain",
				Color("3a4150"), Color("272c38"), Color("6e7b90"))
		SLOT_TRINKET:
			return _default(slot, "No Trinket", "", "", &"trinket_none",
				Color.TRANSPARENT, Color.TRANSPARENT, Color.TRANSPARENT)
	return _default(slot, "Plain", "", "", &"gear_none", Color.WHITE, Color.WHITE, Color.WHITE)


## Resolves the facade read-model `equipment` dictionary (slot -> {template_id, ...}) to an Entry for
## every slot. Missing, malformed or unknown entries fall back to the slot default.
## An exactly matching W2 wearable row adds its own slot entry; nothing else does.
static func from_equipment(equipment: Dictionary) -> Dictionary[StringName, Entry]:
	var result: Dictionary[StringName, Entry] = {}
	for slot: StringName in SLOTS:
		result[slot] = default_for(slot)
	for key: Variant in equipment:
		var slot: StringName = StringName(str(key))
		if Wearables.SLOTS.has(slot):
			if Wearables.matches_row(equipment[key], slot):
				result[slot] = describe(StringName(str(equipment[key]["template_id"])), slot)
			continue
		if not SLOTS.has(slot):
			continue
		var row: Variant = equipment[key]
		if not row is Dictionary:
			continue
		var id: StringName = StringName(str((row as Dictionary).get("template_id", "")))
		var entry: Entry = describe(id, slot)
		if entry.known and entry.slot != slot:
			entry = default_for(slot)
		# A higher-tier weapon look binds only when the row's tier agrees with it.
		var tiered := TierArt.weapon(id)
		var row_tier: Variant = row.get("tier")
		if not tiered.is_empty() and not ((row_tier is int or row_tier is float) and row_tier == tiered["tier"]):
			entry = default_for(slot)
		var family: Variant = row.get("weapon_family")
		if slot == SLOT_WEAPON and entry.slot == SLOT_WEAPON and row.get("slot_id") == "weapon" \
				and (family is String or family is StringName):
			entry.weapon_family = StringName(family)
		result[slot] = entry
	return result


static func _entry(id: StringName, slot: StringName, tier: int, display_name: String, description: String,
		warrior_form: String, mage_form: String, icon_key: StringName, primary: Color, secondary: Color,
		accent: Color) -> Entry:
	var entry := Entry.new()
	entry.template_id = id
	entry.slot = slot
	entry.tier = tier
	entry.known = true
	entry.display_name = display_name
	entry.description = description
	entry.warrior_form = warrior_form
	entry.mage_form = mage_form
	entry.icon_key = icon_key
	entry.primary = primary
	entry.secondary = secondary
	entry.accent = accent
	return entry


static func _default(slot: StringName, display_name: String, warrior_form: String, mage_form: String,
		icon_key: StringName, primary: Color, secondary: Color, accent: Color) -> Entry:
	var entry: Entry = _entry(&"", slot, 0, display_name, "Default class look.", warrior_form, mage_form,
		icon_key, primary, secondary, accent)
	entry.known = false
	return entry
