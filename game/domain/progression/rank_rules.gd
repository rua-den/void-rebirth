class_name RankRules
extends RefCounted
## V101-D89: the one rank table. Every rank check compares `order`, never a single rank id.
## Pure data: no character, save or runtime authority.

const BASE: StringName = &"base"
const RANK_1: StringName = &"rank_1"
const RANK_2: StringName = &"rank_2"
const RANK_3: StringName = &"rank_3"
const IDS: Array[StringName] = [BASE, RANK_1, RANK_2, RANK_3]

const BASE_CAP: int = 30
const RANK_1_CAP: int = 80
const RANK_2_CAP: int = 150
const RANK_3_CAP: int = 200 # temporary tuning
const MAX_LEVEL: int = RANK_3_CAP

const BASE_POINTS: int = 5
const RANK_1_POINTS: int = 7
const RANK_2_POINTS: int = 10
const RANK_3_POINTS: int = 10 # temporary tuning

## V101-D90 (temporary tuning): XP thresholds stop rising above this level, so every level
## from 80 to 199 costs the value of level 79. The one number to retune after a measurement.
const XP_CURVE_FLAT_LEVEL: int = 79

## `promote_level` is the level at which the rank is entered; it equals the previous cap.
const _ROWS: Dictionary = {
	BASE: {"order": 0, "promote_level": 1, "cap": BASE_CAP, "points": BASE_POINTS,
		"class_slots": 0, "gear_tier": 1},
	RANK_1: {"order": 1, "promote_level": BASE_CAP, "cap": RANK_1_CAP, "points": RANK_1_POINTS,
		"class_slots": 2, "gear_tier": 3},
	RANK_2: {"order": 2, "promote_level": RANK_1_CAP, "cap": RANK_2_CAP, "points": RANK_2_POINTS,
		"class_slots": 3, "gear_tier": 4},
	RANK_3: {"order": 3, "promote_level": RANK_2_CAP, "cap": RANK_3_CAP, "points": RANK_3_POINTS,
		"class_slots": 4, "gear_tier": 5},
}


static func has(rank_id: StringName) -> bool:
	return _ROWS.has(rank_id)


## -1 for an unknown rank.
static func order(rank_id: StringName) -> int:
	return _value(rank_id, "order", -1)


## An item or area is allowed when its rank order is not above the character's.
static func allows(character_rank: StringName, required_rank: StringName) -> bool:
	return has(required_rank) and order(character_rank) >= order(required_rank)


## Zero for an unknown rank, as are the other numbers below.
static func cap(rank_id: StringName) -> int:
	return _value(rank_id, "cap", 0)


static func promote_level(rank_id: StringName) -> int:
	return _value(rank_id, "promote_level", 0)


static func points_per_level(rank_id: StringName) -> int:
	return _value(rank_id, "points", 0)


static func class_slots(rank_id: StringName) -> int:
	return _value(rank_id, "class_slots", 0)


static func top_gear_tier(rank_id: StringName) -> int:
	return _value(rank_id, "gear_tier", 0)


## The next rank, or empty at the top and for an unknown rank.
static func next(rank_id: StringName) -> StringName:
	var index := order(rank_id)
	return IDS[index + 1] if index >= 0 and index + 1 < IDS.size() else &""


## Attribute points earned by a legal level of `rank_id`; -1 for an unplayable pair.
static func earned_attribute_points(level: int, rank_id: StringName) -> int:
	if not has(rank_id) or level < promote_level(rank_id) or level > cap(rank_id):
		return -1
	var total := 0
	for id: StringName in IDS:
		var from := promote_level(id)
		if id == rank_id:
			return total + (level - from) * points_per_level(id)
		total += (cap(id) - from) * points_per_level(id)
	return -1


static func _value(rank_id: StringName, key: String, fallback: int) -> int:
	return _ROWS[rank_id][key] if _ROWS.has(rank_id) else fallback
