extends RefCounted
## Which goal the chip shows, from the read model only (LOOP_SYSTEMS 3.2, EXT-68). Candidates are
## ordered by class, then estimated time, then a fixed order. The estimates are presentation-side
## ("~") and never feed a rule.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const ProfileItems = preload("res://game/domain/inventory/storage/v101_profile_items.gd")
const RankMenu = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd")

## A: waits on the player in the menu. B: within IMMINENT_SECONDS. C: this session. D: long.
enum Class { ACTIONABLE, IMMINENT, SESSION, LONG }

const IMMINENT_SECONDS: float = 120.0
const WINDOW_TICKS: int = 600
## No estimate from less observed time than this: one early kill is not a rate.
const MIN_SPAN_TICKS: int = 300
const RECOMPUTE_MSEC: int = 1000
const TICKS_PER_SECOND: float = 60.0
const _FIXED_ORDER: Array[String] = ["promotion", "claim", "chest", "area", "points",
	"pin", "bounty", "mastery", "level", "rank", "gate"]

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
	if String(facts.get("rank_id", AttributeAllocation.BASE)) != String(AttributeAllocation.BASE):
		var next_rank := _rank_goal(model, facts, speed)
		if not next_rank.is_empty():
			out.append(next_rank)
	elif _promotion_ready(model, facts):
		out.append(_goal("promotion", "promotion.rank1", Class.ACTIONABLE, 0.0,
			"RANK UP READY", "Choose your Rank I class", "skill_tree"))
	var claim: Dictionary = board.get("claimable_bounty", {})
	if not claim.is_empty():
		out.append(_goal("claim", "claim." + String(claim["id"]), Class.ACTIONABLE, 0.0,
			"BOUNTY READY", "Claim: " + String(claim["text"]), "chest"))
	var chests := int(board.get("unopened_chests", 0))
	if chests > 0:
		out.append(_chest_goal(model, chests))
	var area: Dictionary = facts.get("new_area", {})
	# Its first wave is still uncleared while the player already fights there.
	var inside := (String(model.get("app_state", "MENU")) != "MENU"
		and String(model.get("area_id", "")) == String(area.get("area_id", "")))
	if not area.is_empty() and not inside:
		out.append(_goal("area", "area_new." + String(area["area_id"]), Class.ACTIONABLE, 0.0,
			"NEW AREA", "Enter " + String(area["display_name"]), "play"))
	var points := int(facts.get("attribute_points", 0))
	if points > 0:
		out.append(_goal("points", "points.attributes", Class.ACTIONABLE, 0.0, "ATTRIBUTE POINTS",
			"%d point%s to spend" % [points, "" if points == 1 else "s"], "points"))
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
	var pin := String(facts.get("pin", ""))
	if not pin.is_empty():
		var label := pin.capitalize()
		if StringName(pin) in AreaCatalog.AREA_IDS:
			label = AreaCatalog.shared().find(StringName(pin)).display_name
		out.append(_goal("pin", "pin." + pin, Class.IMMINENT, 0.0, "PINNED", label, "play"))
	out.sort_custom(_before)
	return out


## What the chip draws. Menu actions cannot be taken in a fight, so there they are one badge and the
## main line is the next goal; in the menu they lead.
func view(model: Dictionary) -> Dictionary:
	var ordered := goals(model)
	if ordered.is_empty():
		return {}
	var fighting := String(model.get("app_state", "MENU")) != "MENU"
	var main: Dictionary = ordered[0]
	var badge := false
	if fighting and main["class"] == Class.ACTIONABLE:
		for goal: Dictionary in ordered:
			if goal["class"] != Class.ACTIONABLE:
				main = goal
				badge = true
				break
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
		board.get("best_bounty", {}).get("id"), board.get("unopened_chests"),
		model.get("goal_facts", {}).get("attribute_points"), model.get("goal_facts", {}).get("new_area"),
		model.get("area_id"),
		model.get("goal_facts", {}).get("pin"), model.get("goal_facts", {}).get("promotion_ready"), model.get("rank1_gate_met"),
		model.get("goal_facts", {}).get("rank_up"), model.get("rank_up", {}).get("ready"),
		model.get("profile_revision") if menu else null]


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


## In the menu the first-advancement status (verified saved primary) has the last word.
static func _promotion_ready(model: Dictionary, facts: Dictionary) -> bool:
	if String(model.get("app_state", "MENU")) == "MENU" and model.has("rank1_gate_met"):
		return bool(model["rank1_gate_met"]) and int(model.get("level", 1)) >= AttributeAllocation.BASE_CAP
	return bool(facts.get("promotion_ready", false))


## Rank II or III (V101-D91/D92): ready to promote, or the first two things still missing. As
## for Rank I, the menu's status of the verified save has the last word on "ready".
func _rank_goal(model: Dictionary, facts: Dictionary, speed: int) -> Dictionary:
	var rank: Dictionary = facts.get("rank_up", {})
	if rank.is_empty():
		return {}
	var target := String(rank["target_rank"])
	var label: String = RankMenu.rank_label(StringName(target))
	var ready := bool(rank["ready"])
	if String(model.get("app_state", "MENU")) == "MENU" and model.has("rank_up"):
		ready = bool(model["rank_up"]["ready"])
	if ready:
		return _goal("promotion", "promotion." + target, Class.ACTIONABLE, 0.0,
			"RANK UP READY", "Promote to " + label, "skill_tree")
	var missing: Array = rank["missing"]
	if missing.is_empty():
		return {}
	var parts := PackedStringArray()
	for entry: Dictionary in missing.slice(0, 2):
		parts.append(_requirement_text(entry))
	# Only the level can be estimated from the XP rate.
	var level_only: bool = missing.size() == 1 and String(missing[0]["id"]) == String(AdvancementGate.MISSING_LEVEL)
	return _goal("rank", "rank." + target, Class.LONG,
		eta("xp", int(rank["xp_left_x100"]), speed) if level_only else INF,
		label.to_upper(), "  ·  ".join(parts), "lock")


static func _requirement_text(entry: Dictionary) -> String:
	var have := int(entry["have"])
	var need := int(entry["need"])
	match StringName(String(entry["id"])):
		AdvancementGate.MISSING_LEVEL:
			return "Reach Lv.%d  (%d level%s)" % [need, need - have, "" if need - have == 1 else "s"]
		AdvancementGate.MISSING_AREA_CLEAR:
			return "Defeat " + String(entry["boss_name"])
		AdvancementGate.MISSING_RIFT_FLOOR:
			return "Void Rift floor %d / %d" % [have, need]
		AdvancementGate.MISSING_FRAGMENTS:
			return "Class Fragments %d / %d" % [have, need]
		_:
			return "Gear Score %d / %d" % [have, need]


static func _chest_goal(model: Dictionary, chests: int) -> Dictionary:
	var detail := "Open it on the Bounty Board" if chests == 1 else "Open them on the Bounty Board"
	if String(model.get("app_state", "MENU")) == "MENU" \
			and model.get("inventory", []).size() >= ProfileItems.PACK_CAPACITY:
		detail = "Pack full: free a slot first"
	return _goal("chest", "chest.waiting", Class.ACTIONABLE, 0.0,
		"CHEST WAITING" if chests == 1 else "%d CHESTS WAITING" % chests, detail, "chest")


func _gate_goal(gate: Dictionary, speed: int) -> Dictionary:
	var boss := String(gate["boss_name"])
	var levels := int(gate["levels_left"])
	var parts := PackedStringArray()
	if not boss.is_empty():
		parts.append("Defeat " + boss)
	if levels > 0:
		parts.append("Reach Lv.%d  (%d level%s)" % [int(gate["min_level"]), levels, "" if levels == 1 else "s"])
	var rank_left := bool(gate.get("rank_left", false))
	if rank_left:
		parts.append("Reach Rank I")
	# A boss clear or a promotion cannot be estimated from the XP rate.
	var seconds := eta("xp", int(gate["xp_left_x100"]), speed) if boss.is_empty() and not rank_left else INF
	return _goal("gate", "gate." + String(gate["area_id"]), Class.LONG, seconds,
		"OPEN " + String(gate["display_name"]).to_upper(), "  ·  ".join(parts), "lock")


static func _goal(kind: String, id: String, group: Class, seconds: float, title: String,
		detail: String, icon: String) -> Dictionary:
	if group != Class.ACTIONABLE and seconds <= IMMINENT_SECONDS:
		group = Class.IMMINENT
	return {"kind": kind, "id": id, "class": group, "eta": seconds, "title": title,
		"detail": detail, "icon": icon, "eta_text": "" if group == Class.ACTIONABLE else _eta_text(seconds)}


static func _before(left: Dictionary, right: Dictionary) -> bool:
	if left["class"] != right["class"]:
		return left["class"] < right["class"]
	if left["eta"] != right["eta"]:
		return left["eta"] < right["eta"]
	return _FIXED_ORDER.find(left["kind"]) < _FIXED_ORDER.find(right["kind"])


static func _eta_text(seconds: float) -> String:
	if is_inf(seconds):
		return ""
	if seconds < 60.0:
		return "~%d s" % maxi(1, ceili(seconds))
	return "~%d min" % ceili(seconds / 60.0)


static func _points(points_x100: int) -> String:
	return Widgets.progression_points(points_x100, ProgressionRecord.POINTS_X100_SCALE)
