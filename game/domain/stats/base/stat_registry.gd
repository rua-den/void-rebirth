class_name StatRegistry
extends RefCounted
## C03 / W1 fixture vocabulary. Numeric caps are pilot engineering bounds, not balance.
## One explicit mapping; never use authored strings as arbitrary property paths.

const MAX_HP: StringName = &"max_hp"
const PHYSICAL_ATK: StringName = &"physical_atk"
const MAGIC_ATK: StringName = &"magic_atk"
const PHYSICAL_DEF: StringName = &"physical_def"
const MAGIC_DEF: StringName = &"magic_def"
const ATTACK_SPEED: StringName = &"attack_speed"
const CAST_SPEED: StringName = &"cast_speed"
const COOLDOWN_REDUCTION: StringName = &"cooldown_reduction"
const PROJECTILE_SPEED: StringName = &"projectile_speed"
const MOVE_SPEED: StringName = &"move_speed"
const FLAT: StringName = &"flat"
const PERCENT_BPS: StringName = &"percent_bps"

const INTEGER_IDS: Array[StringName] = [
	MAX_HP, PHYSICAL_ATK, MAGIC_ATK, PHYSICAL_DEF, MAGIC_DEF,
	ATTACK_SPEED, CAST_SPEED, COOLDOWN_REDUCTION, PROJECTILE_SPEED,
]
const BPS: int = 10000
const MAX_VALUE: int = 1000000
const MAX_FLAT: int = 1000000
const MAX_PERCENT_BPS: int = 10000
const MIN_SPEED_BPS: int = 5000
const MAX_SPEED_BPS: int = 20000
const MAX_CDR_BPS: int = 5000
const MAX_MOVE_SPEED: float = 1000.0
const CODE_UNKNOWN_STAT: StringName = &"unknown_stat_id"


static func is_known(stat_id: StringName) -> bool:
	return INTEGER_IDS.has(stat_id) or stat_id == MOVE_SPEED


static func allows_percent(stat_id: StringName) -> bool:
	return stat_id == MAX_HP or stat_id == PHYSICAL_ATK or stat_id == MAGIC_ATK \
		or stat_id == PHYSICAL_DEF or stat_id == MAGIC_DEF


static func min_integer(stat_id: StringName) -> int:
	if stat_id == MAX_HP:
		return 1
	if stat_id == ATTACK_SPEED or stat_id == CAST_SPEED or stat_id == PROJECTILE_SPEED:
		return MIN_SPEED_BPS
	return 0


static func max_integer(stat_id: StringName) -> int:
	if stat_id == ATTACK_SPEED or stat_id == CAST_SPEED or stat_id == PROJECTILE_SPEED:
		return MAX_SPEED_BPS
	if stat_id == COOLDOWN_REDUCTION:
		return MAX_CDR_BPS
	return MAX_VALUE
