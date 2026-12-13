class_name FixtureCombatTables
extends RefCounted
## D08 body, attack and regeneration fixture rows (label fixture-v2-d08-candidate-2026-12-13). TEMPORARY BALANCE.
## Rows: id -> [move speed units/s, radius, attack range, attack_interval_ticks].
## Enemy enraged values and controller radii (patrol, leash, tolerance) belong to F04/F05/F06.

const _ROWS: Dictionary = {
	&"warrior": [150.0, 14.0, 40.0, 40],
	&"mage": [120.0, 14.0, 300.0, 75],
	&"grunt": [60.0, 12.0, 24.0, 60],
	&"swarmer": [95.0, 10.0, 20.0, 45],
	&"brute": [45.0, 18.0, 30.0, 90],
	&"hollow_warden": [50.0, 40.0, 50.0, 70],
}

const _ENRAGED_ROWS: Dictionary = {&"hollow_warden": [70.0, 50]}
const _PLAYER_REGEN_PER_60_TICKS: Dictionary = {&"warrior": 4, &"mage": 52}


static func has_row(profile_id: StringName) -> bool:
	return _ROWS.has(profile_id)


static func move_speed(profile_id: StringName) -> float:
	return (_ROWS[profile_id] as Array)[0]


static func radius(profile_id: StringName) -> float:
	return (_ROWS[profile_id] as Array)[1]


static func attack_range(profile_id: StringName) -> float:
	return (_ROWS[profile_id] as Array)[2]


static func attack_interval_ticks(profile_id: StringName) -> int:
	return (_ROWS[profile_id] as Array)[3]


static func player_regen_per_60_ticks(class_id: StringName) -> int:
	return _PLAYER_REGEN_PER_60_TICKS[class_id]


static func enraged_move_speed(profile_id: StringName) -> float:
	return (_ENRAGED_ROWS[profile_id] as Array)[0]


static func enraged_attack_interval_ticks(profile_id: StringName) -> int:
	return (_ENRAGED_ROWS[profile_id] as Array)[1]
