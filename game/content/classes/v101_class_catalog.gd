class_name V101ClassCatalog
extends RefCounted
## W3-02 (V101-D46, D48, D49): the five Rank I classes as data. TEMPORARY BALANCE.
## Values: SKILLS_AND_WEAPONS 5.1 (resources), 6 (growth), 5.2-5.6 (core passives).
## Class and family membership stays in V101ItemTemplate; nothing here copies it.
## No live path reads this catalog yet.

const FIXTURE_LABEL: StringName = &"fixture-v101-w3-classes"
## First level that uses class growth; Base growth covers every level before it.
const CLASS_GROWTH_FROM_LEVEL: int = 31
## Resource units are hundredths of a point (V101-D46).
const RESOURCE_CAPACITY_X100: int = 10000
const RESOURCE_REGEN_INTERVAL_TICKS: int = 30
## Every resource row carries exactly these keys; unused values are 0 or empty.
const RESOURCE_KEYS: Array[StringName] = [
	&"resource_id", &"capacity_x100", &"initial_x100", &"regen_x100", &"regen_interval_ticks",
	&"gain_hit_dealt_x100", &"gain_hit_taken_x100", &"gain_kill_x100", &"gain_combo_x100",
	&"combo_window_ticks", &"gain_behind_x100", &"loss_hit_taken_bps", &"gain_delivery_kind",
]

# growth_x2: twice the per-level [max_hp, physical_atk, magic_atk, physical_def, magic_def].
# core: [stat id, modifier kind, value] rows. resource: only the keys that differ from empty.
const _CLASSES: Dictionary = {
	&"warrior": {
		"growth_x2": [28, 6, 0, 2, 1],
		"core_id": &"warrior_iron_will",
		"core": [[&"max_hp", &"percent_bps", 500]],
		"resource": {&"resource_id": &"rage", &"initial_x100": 0, &"regen_x100": 100,
			&"gain_hit_dealt_x100": 600, &"gain_hit_taken_x100": 400},
	},
	&"archer": {
		"growth_x2": [20, 6, 2, 1, 1],
		"core_id": &"archer_steady_aim",
		"core": [[&"projectile_speed", &"flat", 300], [&"physical_atk", &"percent_bps", 300]],
		"resource": {&"resource_id": &"focus", &"initial_x100": 10000, &"regen_x100": 300,
			&"gain_hit_dealt_x100": 200, &"loss_hit_taken_bps": 5000,
			&"gain_delivery_kind": ActionDef.PROJECTILE},
	},
	&"wizard": {
		"growth_x2": [18, 2, 8, 1, 2],
		"core_id": &"wizard_arcane_mind",
		"core": [[&"magic_atk", &"percent_bps", 500]],
		"resource": {&"resource_id": &"mana", &"initial_x100": 10000, &"regen_x100": 400,
			&"gain_kill_x100": 1000},
	},
	&"brawler": {
		"growth_x2": [32, 4, 0, 2, 2],
		"core_id": &"brawler_iron_body",
		"core": [[&"max_hp", &"percent_bps", 600]],
		"resource": {&"resource_id": &"chi", &"initial_x100": 0, &"regen_x100": 100,
			&"gain_combo_x100": 800, &"combo_window_ticks": 60,
			&"gain_delivery_kind": ActionDef.MELEE},
	},
	&"assassin": {
		"growth_x2": [20, 6, 2, 1, 1],
		"core_id": &"assassin_shadow_instinct",
		"core": [],
		# +5% effective AGI: an attribute term, not a stat row. No live code reads it yet.
		"pending_core": [[&"agi", 500]],
		"resource": {&"resource_id": &"energy", &"initial_x100": 10000, &"regen_x100": 500,
			&"gain_behind_x100": 1500},
	},
}


static func class_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for class_id: StringName in V101ItemTemplate.CLASSES:
		if _CLASSES.has(class_id):
			ids.append(class_id)
	return ids


static func has_class(class_id: StringName) -> bool:
	return _CLASSES.has(class_id)


## The weapon families of a class, in V101ItemTemplate order. Empty for an unknown class.
static func families(class_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if not has_class(class_id):
		return result
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		if V101ItemTemplate.FAMILY_CLASSES[family] == class_id:
			result.append(family)
	return result


## Fresh row with every RESOURCE_KEYS entry. Empty for an unknown class.
static func resource_row(class_id: StringName) -> Dictionary:
	if not has_class(class_id):
		return {}
	var row: Dictionary = {}
	for key: StringName in RESOURCE_KEYS:
		row[key] = 0
	row[&"capacity_x100"] = RESOURCE_CAPACITY_X100
	row[&"regen_interval_ticks"] = RESOURCE_REGEN_INTERVAL_TICKS
	row[&"gain_delivery_kind"] = &""
	row.merge(_CLASSES[class_id]["resource"], true)
	return row


## Fresh stat profile: the Base profile and growth, then class growth from Lv.31 (V101-D48).
## Core passives are not part of it; see core_contributions(). Null for an unknown class.
static func profile(class_id: StringName) -> ClassStatProfile:
	if not has_class(class_id):
		return null
	var row: Array = _CLASSES[class_id]["growth_x2"]
	var growth_x2 := StatBlock.create(row[0], row[1], row[3])
	growth_x2.magic_atk = row[2]
	growth_x2.magic_def = row[4]
	var result := V101W1BattleContent.w2_base_profile().with_promoted_growth(
		growth_x2, CLASS_GROWTH_FROM_LEVEL)
	result.profile_id = class_id
	result.fixture_label = FIXTURE_LABEL
	return result


static func core_passive_id(class_id: StringName) -> StringName:
	return _CLASSES[class_id]["core_id"] if has_class(class_id) else &""


## Fresh typed rows of the free core passive, sourced by its id.
static func core_contributions(class_id: StringName) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	if not has_class(class_id):
		return rows
	for row: Array in _CLASSES[class_id]["core"]:
		rows.append(TypedStatContribution.create(core_passive_id(class_id), row[0], row[1], row[2]))
	return rows


## Core passive parts that are authored but not applied by any live code until that class's slice.
static func pending_core_terms(class_id: StringName) -> Array[EffectivePrimarySnapshot.PassiveTerm]:
	var terms: Array[EffectivePrimarySnapshot.PassiveTerm] = []
	if not has_class(class_id):
		return terms
	for row: Array in _CLASSES[class_id].get("pending_core", []):
		terms.append(EffectivePrimarySnapshot.PassiveTerm.create(row[0], row[1]))
	return terms
