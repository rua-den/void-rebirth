class_name AdvancementGate
extends RefCounted
## V101-D91/D92/D93: what a Rank II or III promotion needs. Pure. The caller captures facts from
## a clean saved character; `V101FirstAdvancement.stage_rank_up` refuses any missing requirement.
## Rank I keeps its own gate (V101-D54/D56).

const MISSING_RANK: StringName = &"rank"
const MISSING_LEVEL: StringName = &"level"
const MISSING_AREA_CLEAR: StringName = &"area_clear"
const MISSING_RIFT_FLOOR: StringName = &"rift_floor"
const MISSING_FRAGMENTS: StringName = &"class_fragments"
const MISSING_GEAR_SCORE: StringName = &"gear_score"

## The advancement area of Rank II; its durable boss clears are also the Class Fragments (D93).
const HERALD_AREA_ID: StringName = &"area_08"
const _REQUIREMENTS: Dictionary = {
	RankRules.RANK_2: {"level": RankRules.RANK_1_CAP, "area_clear": HERALD_AREA_ID,
		"rift_floor": 0, "class_fragments": 3, "gear_score": GearScore.G2},
	RankRules.RANK_3: {"level": RankRules.RANK_2_CAP, "area_clear": &"",
		"rift_floor": 20, "class_fragments": 10, "gear_score": GearScore.G3},
}


class Facts extends RefCounted:
	var character_id: StringName = &""
	var durable_revision: int = 0
	var rank_id: StringName = &""
	var level: int = 0
	var cleared_area_ids: Array[StringName] = []
	var class_fragments: int = 0
	var rift_best_floor: int = 0
	var gear_score: int = 0


## `row` is the saved character. Absent or malformed blocks count as nothing done.
static func capture(character_id: StringName, durable_revision: int, row: Dictionary,
		gear_score: int) -> Facts:
	var facts := Facts.new()
	facts.character_id = character_id
	facts.durable_revision = durable_revision
	facts.rank_id = StringName(row.get("rank_id", ""))
	facts.level = int(row.get("level", 0))
	facts.gear_score = gear_score
	var world: Variant = row.get("world_progress")
	var areas: Variant = world.get("areas") if world is Dictionary else null
	if areas is Dictionary:
		for id: Variant in areas:
			if areas[id] is Dictionary and bool(areas[id].get("cleared", false)):
				facts.cleared_area_ids.append(StringName(id))
		var herald: Variant = areas.get(String(HERALD_AREA_ID))
		if herald is Dictionary:
			facts.class_fragments = int(herald.get("boss_clears", 0))
	var rift: Variant = row.get("rift")
	if rift is Dictionary:
		facts.rift_best_floor = int(rift.get("best_floor", 0))
	return facts


## Detached thresholds for presentation; empty for a rank without this gate.
static func requirements(target: StringName) -> Dictionary:
	return _REQUIREMENTS.get(target, {}).duplicate()


## Every unmet requirement in display order; empty means the promotion is allowed.
static func missing(target: StringName, facts: Facts) -> Array[StringName]:
	var out: Array[StringName] = []
	if facts == null or not _REQUIREMENTS.has(target) or RankRules.next(facts.rank_id) != target:
		out.append(MISSING_RANK)
		return out
	var need: Dictionary = _REQUIREMENTS[target]
	if facts.level < need.level:
		out.append(MISSING_LEVEL)
	if need.area_clear != &"" and not facts.cleared_area_ids.has(need.area_clear):
		out.append(MISSING_AREA_CLEAR)
	if facts.rift_best_floor < need.rift_floor:
		out.append(MISSING_RIFT_FLOOR)
	if facts.class_fragments < need.class_fragments:
		out.append(MISSING_FRAGMENTS)
	if facts.gear_score < need.gear_score:
		out.append(MISSING_GEAR_SCORE)
	return out
