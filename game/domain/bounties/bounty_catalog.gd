class_name BountyCatalog
extends RefCounted
## EXT-69 templates and the EXT-70 reward formula (LOOP_SYSTEMS 4.2, 4.4). Pure. Templates that
## cannot be drawn are left out, never drawn dead: elite_hunter (elites exist since P1-WP08, its
## bounty has not been added), class_rhythm (Rank I combat), refiner (P3) and riftwalker (P4).

## `minutes` is the reward time T.
const TEMPLATES: Dictionary = {
	"hunt_archetype": {"minutes": 6, "weight": 10}, "hunt_area": {"minutes": 7, "weight": 10},
	"boss_slayer": {"minutes": 6, "weight": 15}, "unbroken": {"minutes": 5, "weight": 10},
	"swift_cycle": {"minutes": 5, "weight": 10}, "farm_cycles": {"minutes": 6, "weight": 10},
	"refiner": {"minutes": 4, "weight": 10},
	"salvager": {"minutes": 4, "weight": 10}, "mastery_drill": {"minutes": 7, "weight": 10},
	"experience": {"minutes": 6, "weight": 10}, "prospector": {"minutes": 6, "weight": 10},
	"armory_trial": {"minutes": 8, "weight": 10}, "skill_finisher": {"minutes": 6, "weight": 10},
	"splash_master": {"minutes": 6, "weight": 10}, "multi_kill": {"minutes": 7, "weight": 10},
	"frontier": {"minutes": 8, "weight": 15}, "newcomer": {"minutes": 5, "weight": 10}}
## B10/B11 without a persisted farm rate (none exists in v4): 50 XP (points_x100) times the area's
## XP multiplier (V101-D58) and 30 gold times M(area) (V101-D43). A saved card keeps the target it
## was drawn with.
const DEFAULT_XP_X100: int = 50 * ProgressionRecord.POINTS_X100_SCALE
const DEFAULT_GOLD: int = 30
const SWIFT_SECONDS: int = 50
const ARMORY_KILLS: int = 20
const ARMORY_FAMILIES: int = 3
const MULTI_KILL_TICKS: int = 30
const MULTI_KILL_SIZE: int = 3
## B12 is favoured below this level.
const NEWCOMER_LEVEL: int = 15


static func reward(template: String, band: int) -> Dictionary:
	var minutes: int = TEMPLATES[template]["minutes"]
	var mult: int = MilestoneCatalog.AREA_MULT_BPS[band - 1]
	@warning_ignore("integer_division")
	return {"gold": (minutes * 25 * mult + 5000) / 10000, "cogs": (minutes * 5 * mult + 5000) / 10000}


## `value` times `bps`, rounded half up.
static func scaled(value: int, bps: int) -> int:
	@warning_ignore("integer_division")
	return (value * bps + 5000) / 10000


static func weight(template: String, level: int) -> int:
	if template == "armory_trial" and level < NEWCOMER_LEVEL:
		return 20
	return TEMPLATES[template]["weight"]


## Target and parameters of `template` in `area` for this character, or empty when it is not
## available. `area`: {id, band, xp_mult_bps, cleared, next_wave, final_wave, roster, newest, highest}.
## `facts`: {level, rank_id (absent = Base), held_family, mastery: {family: points_x100}}.
static func offer(template: String, area: Dictionary, facts: Dictionary,
		rng: RandomNumberGenerator) -> Dictionary:
	var band: int = area["band"]
	var cleared: bool = area["cleared"]
	@warning_ignore("integer_division")
	var half_band := band / 2
	match template:
		"hunt_archetype":
			var roster: Array = area["roster"]
			return _offer(30 + 10 * band, {"archetype": roster[rng.randi_range(0, roster.size() - 1)]})
		"hunt_area":
			return _offer(100 + 25 * band)
		"boss_slayer":
			return _offer(1) if cleared else {}
		"unbroken":
			return _offer(5)
		"swift_cycle":
			return _offer(1, {"seconds": SWIFT_SECONDS}) if cleared else {}
		"farm_cycles":
			return _offer(5) if cleared else {}
		"refiner":
			return _offer(2) if facts.get("refinable", false) else {}
		"salvager":
			return _offer(3 + half_band)
		"mastery_drill":
			return _drill(facts)
		"experience":
			return _offer(scaled(DEFAULT_XP_X100, int(area["xp_mult_bps"])))
		"prospector":
			return _offer(scaled(DEFAULT_GOLD, MilestoneCatalog.AREA_MULT_BPS[band - 1]))
		"armory_trial":
			if _is_ranked(facts):
				return {} # One career family: three families cannot be reached.
			return _offer(ARMORY_KILLS * ARMORY_FAMILIES)
		"skill_finisher":
			return _offer(20 + 5 * band)
		"splash_master":
			var needed := V101WeaponMasteryRules.threshold_x100(V101WeaponMasteryRules.SPLASH_MILESTONE_LEVEL)
			for family: String in facts["mastery"]:
				# A Rank I splash comes from its career weapon only; older banks are frozen.
				if _is_ranked(facts) and family != String(facts.get("held_family", "")):
					continue
				if int(facts["mastery"][family]) >= needed \
						and int(facts["level"]) >= V101WeaponMasteryRules.SPLASH_MILESTONE_LEVEL:
					return _offer(10)
			return {}
		"multi_kill":
			return _offer(5)
		"frontier":
			var from: int = area["next_wave"]
			var goal := mini(int(area["final_wave"]), from + 5)
			return _offer(goal - from, {"wave": goal, "from": from}) if not cleared and goal > from else {}
		"newcomer":
			var newest: String = area["newest"]
			return _offer(25, {"archetype": newest}) if area["highest"] and band >= 2 and newest != "" else {}
	return {}


static func _drill(facts: Dictionary) -> Dictionary:
	var family: String = facts["held_family"]
	if family.is_empty():
		return {}
	var level := V101WeaponMasteryRules.effective_level(int(facts["mastery"].get(family, 0)),
		int(facts["level"]), StringName(facts.get("rank_id", AttributeAllocation.BASE)))
	var next := V101WeaponMasteryRules.threshold_x100(level + 1)
	if level < 0 or next < 0:
		return {}
	@warning_ignore("integer_division")
	var half := (next - V101WeaponMasteryRules.threshold_x100(level)) / 2
	return _offer(maxi(1, half), {"family": family})


## Rank I and above (V101-D89).
static func _is_ranked(facts: Dictionary) -> bool:
	return RankRules.order(StringName(facts.get("rank_id", ""))) >= 1


static func _offer(target: int, params: Dictionary = {}) -> Dictionary:
	return {"target": target, "params": params}
