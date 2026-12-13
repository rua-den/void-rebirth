class_name LootRollResult
extends RefCounted
## Outcome of one loot roll. `error` is nonempty only for invalid input (no RNG draw consumed).

const SOURCE_STARTER: StringName = &"starter"
const SOURCE_NORMAL: StringName = &"normal"
const SOURCE_BOSS: StringName = &"boss"
const ERROR_NONE: StringName = &""
const ERROR_NO_RNG: StringName = &"no_rng"
const ERROR_UNKNOWN_ENEMY_TYPE: StringName = &"unknown_enemy_type"
const ERROR_INVALID_WAVE: StringName = &"invalid_wave"
const ERROR_INVALID_CONTENT: StringName = &"invalid_content"

var error: StringName = ERROR_NONE
var source: StringName = &""
var table_id: StringName = &""
## True when an item was chosen (always for starter/boss; drop-chance success for normal).
var dropped: bool = false
var template_id: StringName = &""
## 1..100 drop-chance draw, or 0 when no drop roll was made (starter/boss).
var drop_roll: int = 0
## 1..total weighted pick draw, or 0 when no pick was made.
var pick_roll: int = 0
var draws_consumed: int = 0


func is_ok() -> bool:
	return error == ERROR_NONE
