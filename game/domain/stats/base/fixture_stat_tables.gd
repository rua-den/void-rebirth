class_name FixtureStatTables
extends RefCounted
## D08 fixture data, label fixture-v2-d08-candidate-2026-12-13. TEMPORARY BALANCE, not production
## tuning. Numbers live here as data; the calculator and health rules never embed them.

const FIXTURE_LABEL: StringName = &"fixture-v2-d08-candidate-2026-12-13"

## Enemy wave scaling in percent points per wave above 1 (D08 "Wave scaling").
const ENEMY_HP_PCT_PER_WAVE: int = 4
const ENEMY_ATTACK_PCT_PER_WAVE: int = 3

const WARRIOR: StringName = &"warrior"
const MAGE: StringName = &"mage"
const GRUNT: StringName = &"grunt"
const SWARMER: StringName = &"swarmer"
const BRUTE: StringName = &"brute"
const HOLLOW_WARDEN: StringName = &"hollow_warden"

# Rows: profile id -> [base max_hp, base attack, base defense, +hp/level, +attack/level, +defense/level]
const _ROWS: Dictionary = {
	&"warrior": [220, 18, 2, 20, 3, 0],
	&"mage": [180, 34, 1, 15, 5, 0],
	&"grunt": [40, 8, 0, 0, 0, 0],
	&"swarmer": [20, 5, 0, 0, 0, 0],
	&"brute": [140, 20, 2, 0, 0, 0],
	&"hollow_warden": [2100, 38, 4, 0, 0, 0],
}


static func profile_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key: StringName in _ROWS.keys():
		ids.append(key)
	return ids


static func has_profile(profile_id: StringName) -> bool:
	return _ROWS.has(profile_id)


## Independent profile copy, or null for an unknown id.
static func profile(profile_id: StringName) -> ClassStatProfile:
	if not _ROWS.has(profile_id):
		return null
	var row: Array = _ROWS[profile_id]
	return ClassStatProfile.create(
		profile_id,
		FIXTURE_LABEL,
		StatBlock.create(row[0], row[1], row[2]),
		StatBlock.create(row[3], row[4], row[5])
	)


## P0-WP01 (EXT-06, CONTINUOUS_LOOP_PLAN 4.5) attribute coefficients. Integer per allocated point.
## Rows: attribute -> [[stat id, per point], ...]. Attack Speed is native bps (+40 = +0.40%).
## D28: AGI touches Attack Speed only, never Cast Speed, Cooldown Reduction or Projectile Speed.
const ATTRIBUTE_COEFFICIENTS: Dictionary = {
	&"str": [[&"physical_atk", 2]],
	&"agi": [[&"attack_speed", 40]],
	&"vit": [[&"max_hp", 12], [&"physical_def", 1]],
	&"int": [[&"magic_atk", 2], [&"magic_def", 1]],
}

## D14 family scaling: family -> [scaling attribute, ATK channel stat], +FAMILY_SCALING_PER_POINT each.
const FAMILY_SCALING_PER_POINT: int = 1
const FAMILY_SCALING: Dictionary = {
	&"sword": [&"str", &"physical_atk"],
	&"saber": [&"str", &"physical_atk"],
	&"hammer": [&"str", &"physical_atk"],
	&"claws": [&"agi", &"physical_atk"],
	&"knuckle_dusters": [&"str", &"physical_atk"],
	&"gloves": [&"str", &"physical_atk"],
	&"dagger": [&"agi", &"physical_atk"],
	&"dual_blades": [&"agi", &"physical_atk"],
	&"curved_sword": [&"agi", &"physical_atk"],
	&"slingshot": [&"agi", &"physical_atk"],
	&"bow": [&"agi", &"physical_atk"],
	&"crossbow": [&"str", &"physical_atk"],
	&"wand": [&"int", &"magic_atk"],
	&"spellbook": [&"int", &"magic_atk"],
	&"rod": [&"int", &"magic_atk"],
}

