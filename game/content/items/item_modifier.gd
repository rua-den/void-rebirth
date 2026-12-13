class_name ItemModifier
extends Resource
## One authored stat modifier (D09): stat on max_hp/attack/defense, kind flat|pct, int value.

const STAT_MAX_HP: StringName = &"max_hp"
const STAT_ATTACK: StringName = &"attack"
const STAT_DEFENSE: StringName = &"defense"
const KIND_FLAT: StringName = &"flat"
const KIND_PCT: StringName = &"pct"
const KNOWN_STATS: Array[StringName] = [STAT_MAX_HP, STAT_ATTACK, STAT_DEFENSE]
const KNOWN_KINDS: Array[StringName] = [KIND_FLAT, KIND_PCT]

@export var stat: StringName = &""
@export var kind: StringName = &""
@export var value: int = 0


static func create(p_stat: StringName, p_kind: StringName, p_value: int) -> ItemModifier:
	var modifier := ItemModifier.new()
	modifier.stat = p_stat
	modifier.kind = p_kind
	modifier.value = p_value
	return modifier
