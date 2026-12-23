extends RefCounted
## Which goal the chip shows, from the read model only (LOOP_SYSTEMS 3.2, EXT-68). Candidates are
## ordered by class, then estimated time, then a fixed order. The estimates are presentation-side
## ("~") and never feed a rule.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")

## A: waits on the player in the menu. B: within IMMINENT_SECONDS. C: this session. D: long.
enum Class { ACTIONABLE, IMMINENT, SESSION, LONG }

const IMMINENT_SECONDS: float = 120.0
const WINDOW_TICKS: int = 600
## No estimate from less observed time than this: one early kill is not a rate.
const MIN_SPAN_TICKS: int = 300
const RECOMPUTE_MSEC: int = 1000
const TICKS_PER_SECOND: float = 60.0
const _FIXED_ORDER: Array[String] = ["claim", "bounty", "mastery", "level", "gate"]

var _samples: Dictionary = {} # metric -> Array of Vector2i-like [tick, value]
var _scope: Array = []
var _key: Array = []
var _view: Dictionary = {}
var _computed_msec: int = 0


## The chip's content, recomputed at most once a second unless the facts it stands on changed.
func current(model: Dictionary, now_msec: int) -> Dictionary:
	observe(model)
	var key := _view_key(model)
	if key != _key or now_msec - _computed_msec >= RECOMPUTE_MSEC or now_msec < _computed_msec:
		_key = key
		_computed_msec = now_msec
		_view = view(model)
	return _view


## Records what the rates are measured from. Only a running fight is sampled.
func observe(model: Dictionary) -> void:
	var scope := [model.get("selected_character_id"), model.get("app_state") == "MENU",
		model.get("generation"), model.get("attempt_id")]
	if scope != _scope:
		_scope = scope
		_samples.clear()
	if String(model.get("app_state", "")) != "RUNNING":
		return
	var tick := int(model.get("tick", 0))
	var facts: Dictionary = model.get("goal_facts", {})
	if facts.is_empty():
		return
	_sample("xp", tick, int(facts["xp_total_x100"]))
	var mastery: Dictionary = facts["mastery"]
	if not mastery.is_empty():
		_sample("mastery." + String(mastery["family"]), tick, int(mastery["points_x100"]))
	var best: Dictionary = model.get("loop_goals", {}).get("best_bounty", {})
	if not best.is_empty():
		_sample("bounty." + String(best["id"]), tick, int(best["progress"]))


## Seconds of wall time at the current speed until `remaining` is earned; INF without a rate.
func eta(metric: String, remaining: int, time_scale: int) -> float:
	var history: Array = _samples.get(metric, [])
	if history.size() < 2:
		return INF
	var first: Array = history.front()
	var last: Array = history.back()
	var span: int = last[0] - first[0]
	var gained: int = last[1] - first[1]
	if span < MIN_SPAN_TICKS or gained <= 0:
		return INF
	return float(remaining) * float(span) / float(gained) / TICKS_PER_SECOND / maxi(1, time_scale)


## Every candidate, best first.
func goals(model: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var facts: Dictionary = model.get("goal_facts", {})
	if facts.is_empty():
		return out
	var board: Dictionary = model.get("loop_goals", {})
	var speed := int(model.get("time_scale", 1))
	var claim: Dictionary = board.get("claimable_bounty", {})
	if not claim.is_empty():
		out.append(_goal("claim", "claim." + String(claim["id"]), Class.ACTIONABLE, 0.0,
			"BOUNTY READY", "Claim: " + String(claim["text"]), "chest"))
	var best: Dictionary = board.get("best_bounty", {})
	if not best.is_empty():
		var id := "bounty." + String(best["id"])
		out.append(_goal("bounty", id, Class.SESSION,
			eta(id, int(best["target"]) - int(best["progress"]), speed),
			"BOUNTY  %d / %d" % [int(best["progress"]), int(best["target"])], String(best["text"]), "chest"))
	var mastery: Dictionary = facts["mastery"]
	if not mastery.is_empty():
		var family := StringName(mastery["family"])
		var left: int = int(mastery["target_x100"]) - int(mastery["points_x100"])
		out.append(_goal("mastery", "mastery.%s.%d" % [family, int(mastery["milestone"])], Class.SESSION,
			eta("mastery." + String(family), left, speed),
			"%s MASTERY %d" % [SkillFacts.family_name(family).to_upper(), int(mastery["milestone"])],
			"%s mastery XP to go" % _points(left), Registry.weapon_id(family)))
	var level: Dictionary = facts["level"]
	if not level.is_empty():
		out.append(_goal("level", "level.%d" % int(level["level"]), Class.LONG,
			eta("xp", int(level["remaining_x100"]), speed),
			"LEVEL %d" % int(level["level"]), "%s XP to go" % _points(int(level["remaining_x100"])), "exp"))
	var gate: Dictionary = facts["area_gate"]
	if not gate.is_empty():
		out.append(_gate_goal(gate, speed))
	out.sort_custom(_before)
	return out


## What the chip draws. In a fight a claimable bounty cannot be acted on, so it is a badge and the
## main line is the next goal; in the menu it leads.
func view(model: Dictionary) -> Dictionary:
	var ordered := goals(model)
	if ordered.is_empty():
		return {}
	var fighting := String(model.get("app_state", "MENU")) != "MENU"
	var main: Dictionary = ordered[0]
	var badge := false
	if fighting and main["kind"] == "claim" and ordered.size() > 1:
		main = ordered[1]
		badge = true
	var lines := PackedStringArray()
	for goal: Dictionary in ordered.slice(0, 3):
		lines.append("%s  ·  %s" % [goal["title"], goal["detail"]])
	var shown := main.duplicate()
	shown["badge"] = badge
	shown["tooltip"] = "\n".join(lines)
	return shown


func _view_key(model: Dictionary) -> Array:
	var board: Dictionary = model.get("loop_goals", {})
	var menu := String(model.get("app_state", "MENU")) == "MENU"
	# The revision moves on every kill, so only the menu (which has no timer) follows it.
	return [menu, model.get("selected_character_id"), model.get("level"), model.get("weapon_family"),
		model.has("goal_facts"), board.get("claimable_bounty", {}).get("id"),
		board.get("best_bounty", {}).get("id"), model.get("profile_revision") if menu else null]


func _sample(metric: String, tick: int, value: int) -> void:
	var history: Array = _samples.get_or_add(metric, [])
	if not history.is_empty() and (value < history.back()[1] or tick < history.back()[0]):
		history.clear() # A reset counter (a broken streak) starts its rate again.
	if not history.is_empty() and history.back()[0] == tick:
		history.back()[1] = value
	else:
		history.append([tick, value])
	# Keep one sample at or before the window start as its baseline.
	while history.size() > 2 and history[1][0] <= tick - WINDOW_TICKS:
		history.pop_front()


func _gate_goal(gate: Dictionary, speed: int) -> Dictionary:
	var boss := String(gate["boss_name"])
	var levels := int(gate["levels_left"])
	var parts := PackedStringArray()
	if not boss.is_empty():
		parts.append("Defeat " + boss)
	if levels > 0:
		parts.append("Reach Lv.%d  (%d level%s)" % [int(gate["min_level"]), levels, "" if levels == 1 else "s"])
	# A boss still standing has no estimate.
	var seconds := eta("xp", int(gate["xp_left_x100"]), speed) if boss.is_empty() else INF
	return _goal("gate", "gate." + String(gate["area_id"]), Class.LONG, seconds,
		"OPEN " + String(gate["display_name"]).to_upper(), "  ·  ".join(parts), "lock")


static func _goal(kind: String, id: String, group: Class, seconds: float, title: String,
		detail: String, icon: String) -> Dictionary:
	if group != Class.ACTIONABLE and seconds <= IMMINENT_SECONDS:
		group = Class.IMMINENT
	return {"kind": kind, "id": id, "class": group, "eta": seconds, "title": title,
		"detail": detail, "icon": icon, "eta_text": _eta_text(kind, seconds)}


static func _before(left: Dictionary, right: Dictionary) -> bool:
	if left["class"] != right["class"]:
		return left["class"] < right["class"]
	if left["eta"] != right["eta"]:
		return left["eta"] < right["eta"]
	return _FIXED_ORDER.find(left["kind"]) < _FIXED_ORDER.find(right["kind"])


static func _eta_text(kind: String, seconds: float) -> String:
	if kind == "claim" or is_inf(seconds):
		return ""
	if seconds < 60.0:
		return "~%d s" % maxi(1, ceili(seconds))
	return "~%d min" % ceili(seconds / 60.0)


static func _points(points_x100: int) -> String:
	return Widgets.progression_points(points_x100, ProgressionRecord.POINTS_X100_SCALE)
