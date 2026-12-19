class_name AutoSkillPolicy
extends RefCounted
## One shared, data-driven rule for the always-on weapon-active auto-cast (P0-WP02). It only
## chooses a target (or holds); the host still submits through the scheduler, which validates.
## Per-family behavior is data in RULES, never a per-skill engine.
##
## Modes
##  ANY          cast on the current target when in range, else the nearest in-range hostile.
##  DURABLE      Slingshot: the target's HP must exceed one normal hit (the whole normal's
##               pre-DEF total, before any impact split, then the target's DEF). With none in range, hold, but after `hold_cap_ticks`
##               continuous holding cast on the highest-HP in-range hostile (never hold forever).
##               A boss is always eligible.
##  BOSS_FIRST   Wand: a boss in range first, else as ANY.

const ANY: StringName = &"any"
const DURABLE: StringName = &"durable"
const BOSS_FIRST: StringName = &"boss_first"

const HOLD_CAP_TICKS: int = 30  # 0.5 s at 60 ticks/s; owner intent is that the skill fires when ready
const BOSS_IDS: Array[StringName] = [WaveFixture.BOSS_PROFILE]

const RULES: Dictionary = {
	&"slingshot": {"mode": DURABLE, "hold_cap_ticks": HOLD_CAP_TICKS},
	&"dagger": {"mode": ANY, "hold_cap_ticks": HOLD_CAP_TICKS},  # fast fights: cast when ready
	&"wand": {"mode": BOSS_FIRST, "hold_cap_ticks": HOLD_CAP_TICKS},
}


static func rule_for(family: StringName) -> Dictionary:
	return RULES.get(family, {"mode": ANY, "hold_cap_ticks": HOLD_CAP_TICKS})


static func is_boss(definition_id: StringName) -> bool:
	return BOSS_IDS.has(definition_id)


## `rows` are in-range living hostiles in ascending actor id:
## {ref: ActorRef, hp: int, dist: float, boss: bool, hit: int} where `hit` is the normal's damage
## against that victim. `held_ticks` is how long the policy has been holding (0 when not).
## Returns {target: ActorRef or null, hold: bool}.
static func choose(rule: Dictionary, current: ActorRef, rows: Array[Dictionary], held_ticks: int) -> Dictionary:
	if rows.is_empty():
		return {"target": null, "hold": false}
	var mode: StringName = rule.get("mode", ANY)
	if mode == BOSS_FIRST or mode == DURABLE:
		var boss := _nearest(rows, func(row: Dictionary) -> bool: return bool(row.boss))
		if boss != null:
			return {"target": boss, "hold": false}
	if mode == DURABLE:
		var durable_rows: Array[Dictionary] = []
		for row: Dictionary in rows:
			if int(row.hp) > int(row.hit):
				durable_rows.append(row)
		if durable_rows.is_empty():
			if held_ticks >= int(rule.get("hold_cap_ticks", HOLD_CAP_TICKS)):
				var best: Dictionary = rows[0]
				for row: Dictionary in rows:
					if int(row.hp) > int(best.hp):
						best = row
				return {"target": best.ref, "hold": false}
			return {"target": null, "hold": true}
		rows = durable_rows
	for row: Dictionary in rows:
		if current != null and (row.ref as ActorRef).equals(current):
			return {"target": row.ref, "hold": false}
	return {"target": _nearest(rows, func(_row: Dictionary) -> bool: return true), "hold": false}


static func _nearest(rows: Array[Dictionary], accept: Callable) -> ActorRef:
	var best: Dictionary = {}
	for row: Dictionary in rows:
		if not bool(accept.call(row)):
			continue
		if best.is_empty() or float(row.dist) < float(best.dist):
			best = row
	return null if best.is_empty() else best.ref
