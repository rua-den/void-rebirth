extends RefCounted
## W3-13: pure projection of the `skill_build` read model (W3-11) into display data for the
## skill build screen. Names, branches, costs, gates and cooldowns come from V101SkillCatalog
## and SkillNodeDef; the reason of a locked command is the stable reason of a dry run on a
## restored SkillPointLedger; effect numbers come only from
## V101SkillCombatCatalog. The input is never mutated and no command is applied.
##
## Contract of `available`: every skill of the profession that has a live combat definition,
## learned ones included, and not filtered by level, branch points or unspent points. Those
## gates are added here from the ledger.

const Transaction = preload("res://game/application/skills/skill_loadout_transaction.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const Progression = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd")
const CooldownModel = preload("res://game/presentation/hud/skill_cooldown_model.gd")

const NOT_AVAILABLE_TEXT: String = "Not available yet"
const REFUND_NOTE: String = "Skill points can be refunded for gold in the menu"
const MAX_RANK_TEXT: String = "Max rank"
const INVALID_TEXT: String = "Skill data cannot be read"
const SMALL_WORDS: Array[String] = ["of", "for"]
const STAT_NAMES: Dictionary = {&"physical_def": "Physical DEF", &"magic_def": "Magic DEF",
	&"physical_atk": "Physical ATK", &"magic_atk": "Magic ATK"}


## Returns `{valid, profession, profession_label, level, points, revision, core, notice,
## gates: [{row, level, points}], branches: [{id, name, family_name, spent, skills}],
## loadout: [ordered skill IDs], slot_count, respec: {cost, gold, reason, short, ask}}`; an empty
## respec `reason` means it can run. `valid` is false for Base and unknown professions (no branches).
## A skill's `state` is `learned`, `learnable` or `locked`; its `note` is the short line of its
## node (V101-D117: the row label already says the level gate).
static func project(skill_build: Dictionary) -> Dictionary:
	var profession := StringName(String(skill_build.get("profession", "")))
	var tree := V101SkillCatalog.for_class(profession)
	var family := StringName(skill_build.get("weapon_family", ""))
	var out := {"valid": not tree.is_empty(), "profession": profession,
		"profession_label": Progression.profession_label(profession) if not tree.is_empty() else "No profession",
		"level": int(skill_build.get("level", 0)), "points": int(skill_build.get("points", 0)),
		"rank_label": Progression.rank_label(StringName(skill_build.get("rank_id", AttributeAllocation.RANK_1))),
		"revision": int(skill_build.get("revision", 0)), "core": "", "notice": "", "gates": [], "branches": [], "loadout": [],
		"weapon_family": family,
		"slot_count": SkillLoadoutRules.slot_count(StringName(skill_build.get("rank_id", AttributeAllocation.RANK_1))),
		"respec": {"cost": 0, "gold": 0, "reason": "", "short": "", "ask": ""}}
	if tree.is_empty():
		out["notice"] = "Skills unlock with a Rank I profession."
		return out
	var learned: Dictionary = {}
	var raw_learned: Dictionary = skill_build.get("learned", {})
	for key: Variant in raw_learned:
		learned[String(key)] = int(raw_learned[key])
	var loadout: Array = []
	for id: Variant in skill_build.get("loadout", []):
		loadout.append(String(id))
	var available: Dictionary = {}
	for id: Variant in skill_build.get("available", []):
		available[String(id)] = true
	out["respec"] = _respec(skill_build, tree, learned, out["slot_count"])
	var context := {"tree": tree, "profession": profession, "level": out["level"],
		"rank_id": StringName(skill_build.get("rank_id", AttributeAllocation.RANK_1)),
		"known_capstones": skill_build.get("known_capstones", []), "skill_books": int(skill_build.get("skill_books", 0)),
		"points": out["points"], "learned": learned, "available": available}
	var ledger := _ledger(context)
	out["gates"] = _gates(tree)
	context["gates"] = out["gates"]
	var by_branch: Dictionary = {}
	for node: SkillNodeDef in tree:
		if node.kind == SkillNodeDef.CORE:
			out["core"] = skill_name(node.skill_id)
			continue
		if not by_branch.has(node.branch_id):
			var branch := {"id": node.branch_id, "name": _words(String(node.branch_id)),
				"family_name": SkillFacts.family_name(node.synergy_family_id),
				"spent": -1 if ledger == null else ledger.spent_in_branch(node.branch_id), "skills": []}
			by_branch[node.branch_id] = branch
			out["branches"].append(branch)
		by_branch[node.branch_id]["skills"].append(
			_skill(node, context, ledger != null, by_branch[node.branch_id]["spent"]))
	out["loadout"] = loadout
	if available.is_empty():
		out["notice"] = "%s skills are not available yet. Your points are kept." % out["profession_label"]
	return out


## One gate per tree row, the same for every branch: the lowest level of the row and its points.
static func _gates(tree: Array[SkillNodeDef]) -> Array:
	var rows: Dictionary = {}
	for node: SkillNodeDef in tree:
		if node.kind == SkillNodeDef.CORE:
			continue
		if not rows.has(node.row):
			rows[node.row] = {"row": node.row, "level": node.min_character_level, "points": node.min_branch_sp}
		rows[node.row]["level"] = mini(rows[node.row]["level"], node.min_character_level)
	var keys: Array = rows.keys()
	keys.sort()
	return keys.map(func(row: int) -> Dictionary: return rows[row])


## V101-D74: the reasons come in the transaction's order, nothing learned before gold.
static func _respec(skill_build: Dictionary, tree: Array[SkillNodeDef], learned: Dictionary,
		slot_count: int) -> Dictionary:
	var cost := int(skill_build.get("respec_cost", 0))
	var gold := int(skill_build.get("gold", 0))
	var reason := ""
	var short := "" # The same on the button.
	if learned.is_empty():
		reason = "Nothing learned to refund"
		short = "Nothing to refund"
	elif gold < cost:
		reason = "Needs %d gold, you have %d" % [cost, gold]
		short = "Refund needs %d gold" % cost
	var ask := "Refund %d learned skill%s (%d SP) and empty %s? Costs %d of your %d gold." % [
		learned.size(), "" if learned.size() == 1 else "s", SkillPointLedger.spent_for(tree, learned),
		"all %d slots" % slot_count if slot_count > 2 else "both slots", cost, gold]
	return {"cost": cost, "gold": gold, "reason": reason, "short": short, "ask": ask}


## Display name of a frozen catalog id: `warrior_war_cry` -> `War Cry`.
static func skill_name(skill_id: StringName) -> String:
	var text := String(skill_id)
	return _words(text.substr(text.find("_") + 1))


static func _words(identifier: String) -> String:
	var shown := PackedStringArray()
	for word: String in identifier.split("_", false):
		shown.append(word if SMALL_WORDS.has(word) and not shown.is_empty() else word.capitalize())
	return " ".join(shown)


## Points earned by level are the ledger's rule; the rest of `points + spent` came from
## cleared bonus areas, which the read model does not list, so that many are assumed. A
## total the rules cannot produce gives no ledger.
static func _ledger(context: Dictionary) -> SkillPointLedger:
	var tree: Array[SkillNodeDef] = context["tree"]
	var level: int = context["level"]
	var by_level := SkillPointLedger.earned_for(level, context["rank_id"], [])
	if by_level < 0:
		return null
	var areas: int = int(context["points"]) + SkillPointLedger.spent_for(tree, context["learned"]) - by_level
	if areas < 0 or areas > SkillPointLedger.BONUS_AREA_IDS.size():
		return null
	return SkillPointLedger.restore(tree, context["profession"], context["rank_id"], level,
		SkillPointLedger.BONUS_AREA_IDS.slice(0, areas), context["learned"], context["points"],
		ValidationResult.new(), context["known_capstones"])


static func _skill(node: SkillNodeDef, context: Dictionary, valid: bool, branch_spent: int) -> Dictionary:
	var id := String(node.skill_id)
	# A rank outside 0..max_rank has no ledger (`valid` is false); keep it out of the tables.
	var rank: int = clampi(context["learned"].get(id, 0), 0, node.max_rank)
	var maxed := rank >= node.max_rank
	var cost := 0
	if not maxed:
		cost = node.learn_cost_sp if rank == 0 else node.rank_costs_sp[rank - 1]
	var operation: StringName = Transaction.LEARN if rank == 0 else Transaction.RANK_UP
	var reason := ""
	if not valid:
		reason = INVALID_TEXT
	elif maxed:
		reason = MAX_RANK_TEXT
	elif not context["available"].has(id):
		reason = NOT_AVAILABLE_TEXT
	else:
		var trial := _ledger(context)
		var spend := trial.learn(node.skill_id, context["skill_books"]) if rank == 0 else trial.rank_up(node.skill_id)
		if not spend.accepted:
			reason = _spend_text(spend.reason, node, cost, context["points"])
			if spend.reason == SkillPointLedger.NO_SKILL_BOOK:
				var known_count: int = context["known_capstones"].size()
				if known_count == 1:
					reason = "Defeat Weeping Stag for a Skill Book"
				elif known_count == 2:
					reason = "Defeat Herald of the Void for a Skill Book"
	var target := node.capstone_target_skill_id
	return {"id": node.skill_id, "name": skill_name(node.skill_id), "kind": node.kind, "row": node.row,
		"state": &"learned" if rank > 0 else (&"learnable" if reason.is_empty() else &"locked"),
		"note": "" if rank > 0 or reason.is_empty() else _note(node, cost, reason, context, branch_spent),
		"min_level": node.min_character_level, "min_branch_sp": node.min_branch_sp, "target_id": target,
		"target_met": target != &"" and int(context["learned"].get(String(target), 0)) > 0,
		"rank": rank, "max_rank": node.max_rank, "cost": cost, "operation": operation,
		"can_upgrade": reason.is_empty(), "reason": reason,
		"can_slot": valid and node.kind == SkillNodeDef.ACTIVE and rank > 0 and context["available"].has(id),
		"resource_line": _resource_line(node, context),
		"effect": effect_text(node.skill_id, rank, context["learned"]) if valid and context["available"].has(id) else "", "status": _status(node, rank, cost, reason)}


## The line under a locked node's name. Every unmet gate except the row's level shows here: the
## branch points as spent/needed and an unmet capstone's target. Only when all gates are met does
## it say what else is missing.
static func _note(node: SkillNodeDef, cost: int, reason: String, context: Dictionary,
		branch_spent: int) -> String:
	if reason == INVALID_TEXT or reason == NOT_AVAILABLE_TEXT:
		return reason
	var lines := PackedStringArray()
	if branch_spent < node.min_branch_sp:
		lines.append("%d/%d points" % [branch_spent, node.min_branch_sp])
	var target := node.capstone_target_skill_id
	if target != &"" and int(context["learned"].get(String(target), 0)) == 0:
		lines.append("Requires %s" % skill_name(target))
	if context["level"] < node.min_character_level:
		for gate: Dictionary in context["gates"]:
			if gate["row"] == node.row and gate["level"] < node.min_character_level:
				lines.append("Needs Lv.%d" % node.min_character_level)
	elif lines.is_empty():
		if reason.begins_with("Defeat "):
			return "Needs a Skill Book"
		if context["points"] < cost:
			return "Needs %d SP" % cost
		return reason
	return "\n".join(lines)


## One short line for the skill card.
static func _status(node: SkillNodeDef, rank: int, cost: int, reason: String) -> String:
	if not reason.is_empty():
		return reason
	return "%s: %d SP" % ["Learn" if rank == 0 else "Rank up", cost]


static func _spend_text(reason: StringName, node: SkillNodeDef, cost: int, points: int) -> String:
	match reason:
		SkillPointLedger.LEVEL_TOO_LOW: return "Needs Lv.%d" % node.min_character_level
		SkillPointLedger.BRANCH_SP_TOO_LOW: return "Needs %d SP spent in this branch" % node.min_branch_sp
		SkillPointLedger.TARGET_NOT_LEARNED: return "Learn %s first" % skill_name(node.capstone_target_skill_id)
		SkillPointLedger.NOT_ENOUGH_POINTS: return "Needs %d SP, you have %d" % [cost, points]
		SkillPointLedger.NO_SKILL_BOOK: return "Defeat Gearwright for a Skill Book"
		SkillPointLedger.MAX_RANK: return MAX_RANK_TEXT
	return NOT_AVAILABLE_TEXT


static func _resource_line(node: SkillNodeDef, context: Dictionary) -> String:
	match node.kind:
		SkillNodeDef.PASSIVE: return "Passive"
		SkillNodeDef.CAPSTONE:
			var label := "Capstone for %s" % skill_name(node.capstone_target_skill_id)
			if V101SkillCombatCatalog.upgrade_for_skill(node.capstone_target_skill_id).get("id") == node.skill_id:
				label += " · Already known" if String(node.skill_id) in context["known_capstones"] else " · Book %d/1" % context["skill_books"] if context["skill_books"] <= 1 else " · %d books available" % context["skill_books"]
			return label
	@warning_ignore("integer_division")
	var amount := node.resource_cost / 100
	return "Active · %d %s · %s cooldown" % [amount, _words(String(node.resource_id)),
		seconds(node.cooldown_ticks + int(V101SkillCombatCatalog.learned_upgrade(node.skill_id, context["learned"]).get("cooldown_delta_ticks", 0)))]


static func seconds(ticks: int) -> String:
	return "%ss" % String.num(float(ticks) / float(CooldownModel.TICKS_PER_SECOND), 1).trim_suffix(".0")


static func percent(bps: int) -> String:
	return "%s%%" % String.num(float(bps) / 100.0, 1).trim_suffix(".0")


## Effect at the current rank (rank 1 when not learned) and the value the next rank changes it
## to. Empty for a skill without a combat definition.
static func effect_text(skill_id: StringName, rank: int, learned: Dictionary = {}) -> String:
	var cap := V101SkillCatalog.find(skill_id)
	if cap != null and cap.kind == SkillNodeDef.CAPSTONE:
		var upgrade := V101SkillCombatCatalog.upgrade_for_skill(cap.capstone_target_skill_id)
		if upgrade.get("id") != skill_id:
			return ""
		if upgrade.get("haste_effect") == StatusDef.ENDLESS:
			return "Kills extend Rampage by 1s each, up to 4s"
		if upgrade.get("haste_effect") == StatusDef.APEX:
			return "Normal hits strike one extra foe in a 60° cone during Frenzy"
		if upgrade.has("refund_group"):
			return "Kill your marked target to halve remaining Mark for Death and Shadowstep cooldowns."
		if skill_id == &"assassin_endless_dance":
			return "Traverse up to %d distinct targets." % upgrade["impacts"].size()
		var parts := PackedStringArray(["%d hits" % upgrade["impacts"].size()])
		if upgrade.has("radius"):
			parts.append("%d radius" % int(upgrade["radius"]))
		if upgrade.has("coefficient_multiplier_bps"):
			parts.append("%s of base damage" % percent(upgrade["coefficient_multiplier_bps"]))
		if upgrade.has("splash_bps"):
			parts.append("%s splash to %d others within %d" % [percent(upgrade["splash_bps"]), upgrade["splash_limit"], int(upgrade["splash_radius"])])
		if upgrade.has("final_stun_ticks"):
			parts.append("Final stun %s" % seconds(upgrade["final_stun_ticks"]))
		if not _pulse_text(upgrade).is_empty():
			parts.append(_pulse_text(upgrade))
		if cap.cooldown_delta_ticks:
			parts.append("+%s cooldown" % seconds(cap.cooldown_delta_ticks))
		return ", ".join(parts)
	var row := V101SkillCombatCatalog.definition(skill_id)
	if row.is_empty():
		return ""
	var applied := V101SkillCombatCatalog.learned_upgrade(skill_id, learned)
	if not applied.is_empty():
		row["impacts"] = applied["impacts"]
		if applied.has("radius"):
			row["shape"]["radius"] = applied["radius"]
		if applied.has("coefficient_multiplier_bps"):
			for i: int in row["coefficient_bps"].size():
				@warning_ignore("integer_division")
				row["coefficient_bps"][i] = int(row["coefficient_bps"][i]) * int(applied["coefficient_multiplier_bps"]) / StatRegistry.BPS
	var shown := maxi(1, rank)
	var node := V101SkillCatalog.find(skill_id)
	var resource := _words(String(V101SkillCatalog.resource_id(node.class_id)))
	var text := "Rank %d: %s" % [shown, _effect_at(row, shown, resource)]
	if applied.has("final_stun_ticks"):
		text += ", final stun %s" % seconds(applied["final_stun_ticks"])
	if not _pulse_text(applied).is_empty():
		text += ", " + _pulse_text(applied)
	var ranks := _rank_count(row)
	if rank >= 1 and rank < ranks:
		text += "\nNext rank: %s" % _ranked_value(row, rank + 1)
	# V101-D65: actives only, on damage and on a self-cast's Haste. A family with no weapon
	# in the game yet is not promised.
	var family := node.synergy_family_id
	if row["type"] == V101SkillCombatCatalog.ACTION and row.get("delivery") != ActionDef.UTILITY and V101ItemTemplate.supports_weapon_family(family):
		if row.has("cast_range"):
			return text + "\n%s: +%s damage" % [SkillFacts.family_name(family),
				percent(V101SkillCombatCatalog.SYNERGY_BPS - StatRegistry.BPS)]
		text += "\n%s is %s stronger with %s%s equipped." % [
			"Damage" if row.has("coefficient_bps") else "Attack speed bonus",
			percent(V101SkillCombatCatalog.SYNERGY_BPS - StatRegistry.BPS),
			"" if family in V101W2WeaponVisuals.PAIRED_FAMILIES else "a ", SkillFacts.family_name(family)]
	return text


static func _rank_count(row: Dictionary) -> int:
	if row.has("charge_bps"):
		return row["charge_bps"].size()
	if row.has("values"):
		return (row["values"] as Array).size()
	if row.has("coefficient_bps"):
		return (row["coefficient_bps"] as Array).size()
	for status: Dictionary in row.get("statuses", []):
		if status["magnitude_bps"] is Array:
			return (status["magnitude_bps"] as Array).size()
	return 1


## The one number that grows with rank: passive value, damage coefficient or Haste.
static func _ranked_value(row: Dictionary, rank: int) -> String:
	if row.has("charge_bps"):
		return "+%s to the first hit of your next normal" % percent(row["charge_bps"][rank - 1])
	if row.has("stun_ticks"):
		return "Stun for %s every %d landed normal attacks" % [seconds(row["stun_ticks"][rank - 1]), row["values"][rank - 1]]
	if row.has("timed_regen"):
		return "+%s timed %s regeneration" % [percent(row["values"][rank - 1]), String(row["timed_regen"]).capitalize()]
	if row.has("condition"):
		return _condition_text(row, rank)
	if row.has("values"):
		return _stat_value(row["stats"][0], row["values"][rank - 1])
	if row.has("coefficient_bps"):
		var next := "%s damage" % percent(row["coefficient_bps"][rank - 1])
		if row.has("zone"):
			var zone: Dictionary = row["zone"]
			var effects := PackedStringArray()
			if row["coefficient_bps"][rank - 1] != row["coefficient_bps"][rank - 2]:
				effects.append(next)
			for status: Dictionary in zone["statuses"]:
				if status["magnitude_bps"] is Array:
					effects.append(_short_status(status, rank))
			return "; ".join(effects) if not effects.is_empty() else next
		return next
	return _status_text(row["statuses"][0], rank)


## Speed and cooldown stats are stored in basis points even for additive contributions.
static func _stat_value(stat: Array, value: int) -> String:
	var in_bps: bool = stat[1] == StatRegistry.PERCENT_BPS or stat[0] in [
		StatRegistry.ATTACK_SPEED, StatRegistry.CAST_SPEED, StatRegistry.COOLDOWN_REDUCTION,
		StatRegistry.PROJECTILE_SPEED]
	return "+%s" % (percent(value) if in_bps else str(value))


static func _pulse_text(upgrade: Dictionary) -> String:
	var parts := PackedStringArray()
	if upgrade.has("echo_bps"):
		parts.append("Second strike deals %s damage without reapplying armor break" % percent(upgrade["echo_bps"]))
	if upgrade.has("after_zone"):
		var zone: Dictionary = upgrade["after_zone"]
		parts.append("%s damage every %s for %s, %s" % [percent(zone["coefficient_bps"][0]),
			seconds(zone["interval"]), seconds(zone["duration"]), _status_text(zone["statuses"][0], 1)])
	for key: String in ["pulse_statuses", "first_pulse_statuses"]:
		for effect: Dictionary in upgrade.get(key, []):
			var magnitude := "" if effect["magnitude_bps"] == 0 else percent(effect["magnitude_bps"]) + " "
			parts.append("%s%s for %s on %s" % [magnitude, _words(String(effect["id"])),
				seconds(effect["duration_ticks"]), "first pulse" if key == "first_pulse_statuses" else "each pulse"])
	return ", ".join(parts)


static func _condition_text(row: Dictionary, rank: int) -> String:
	var rule: Dictionary = row["condition"]
	var bonus := percent(row["values"][rank - 1])
	match rule["kind"]:
		ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED:
			return "+%s attack speed per %s missing HP" % [bonus, percent(rule["threshold_bps"])]
		ConditionalSkillEffect.Kind.TARGET_MIN_DISTANCE:
			return "+%s direct damage from %d units or farther" % [bonus, int(rule["distance_units"])]
		ConditionalSkillEffect.Kind.TARGET_ANY_STATUS:
			var names := PackedStringArray()
			for status: StringName in rule["status_ids"]:
				names.append(_words(String(status)))
			return "+%s direct damage against targets with %s" % [bonus, " or ".join(names)]
		ConditionalSkillEffect.Kind.NORMAL_CHAIN_SPEED:
			return "+%s attack speed per consecutive normal within 1s, up to 5 stacks" % bonus
		ConditionalSkillEffect.Kind.LOW_HP_RECOVERY:
			return "Recover %s max HP after damage below %s HP, once per 30s" % [bonus, percent(rule["threshold_bps"])]
		ConditionalSkillEffect.Kind.TARGET_REAR:
			return "+%s direct damage from behind" % bonus
		ConditionalSkillEffect.Kind.TARGET_MAX_HP:
			return "+%s direct damage against targets at %s HP or less" % [bonus, percent(rule["threshold_bps"])]
	return ""


static func _effect_at(row: Dictionary, rank: int, resource: String) -> String:
	if row.has("charge_bps"):
		return "Blink behind a target within %d. %s within %s." % [row["cast_range"], _ranked_value(row, rank), seconds(row["charge_ticks"])]
	if row.get("delivery") == ActionDef.UTILITY:
		return "Mark one target within %d. %s" % [row["cast_range"], _status_text(row["statuses"][0], rank)]
	if row.has("traverse_targets"):
		return "%s physical ATK to up to %d distinct targets, %d range per leg" % [
			percent(row["coefficient_bps"][rank - 1]), row["impacts"].size(), row["cast_range"]]
	if row.has("stun_ticks"):
		return "Stun for %s every %d landed normal attacks" % [seconds(row["stun_ticks"][rank - 1]), row["values"][rank - 1]]
	if row.has("timed_regen"):
		return "+%s timed %s regeneration" % [percent(row["values"][rank - 1]), String(row["timed_regen"]).capitalize()]
	if row.has("condition"):
		return _condition_text(row, rank)
	if row["type"] == V101SkillCombatCatalog.PASSIVE:
		var grouped: Dictionary = {}
		var fixed := PackedStringArray()
		for stat: Array in row["stats"]:
			var label: String = STAT_NAMES.get(stat[0], _words(String(stat[0])))
			if stat.size() == 3:
				fixed.append("%s %s (all ranks)" % [_stat_value(stat, stat[2]), label])
			else:
				var value := _stat_value(stat, row["values"][rank - 1])
				if not grouped.has(value):
					grouped[value] = PackedStringArray()
				grouped[value].append(label)
		var bonuses := PackedStringArray()
		for value: String in grouped:
			bonuses.append("%s %s" % [value, " and ".join(grouped[value])])
		bonuses.append_array(fixed)
		return "; ".join(bonuses)
	if row.has("zone"):
		return _zone_effect(row, rank)
	var parts := PackedStringArray()
	if row.has("coefficient_bps"):
		var hits: int = (row["impacts"] as Array).size()
		var targets: int = row.get("max_targets", 1)
		var geometry := ("lunge, %d contact range" % int(row["contact_range"]) if row.has("lunge_ticks")
			else _shape_text(row["shape"], row["center_source"]))
		if row.has("cast_range"):
			geometry += ", cast range %d" % int(row["cast_range"])
		parts.append("%s %s ATK%s, %s, up to %d target%s" % [percent(row["coefficient_bps"][rank - 1]),
			_words(String(row["channel"])), " x%d hits" % hits if hits > 1 else "",
			geometry, targets, "" if targets == 1 else "s"])
	for status: Dictionary in row.get("statuses", []):
		parts.append(_status_text(status, rank))
		# V101-D73: the extra resource lasts as long as its Haste and does not grow with rank.
		if status.has("normal_gain_x100"):
			@warning_ignore("integer_division")
			var gain: int = int(status["normal_gain_x100"]) / 100
			parts.append("+%d %s per normal hit while it lasts" % [gain, resource])
	return "; ".join(parts)


static func _zone_effect(row: Dictionary, rank: int) -> String:
	var zone: Dictionary = row["zone"]
	var channel := _words(String(row["channel"]))
	var impact: int = row["coefficient_bps"][rank - 1]
	var pulse: int = zone["coefficient_bps"][rank - 1]
	var damage := "%s %s ATK" % [percent(impact), channel]
	if pulse != impact:
		damage += " on impact, %s %s ATK per pulse" % [percent(pulse), channel]
	else:
		damage += " on impact and per pulse"
	var parts := PackedStringArray([damage, "Every %s for %s" % [seconds(zone["interval"]), seconds(zone["duration"])],
		"%s, cast range %d, max %d targets" % [
			_shape_text(row["shape"], false), int(row["cast_range"]), row["max_targets"]]])
	var release_statuses: Array = row["statuses"]
	if zone["statuses"] == release_statuses:
		for status: Dictionary in release_statuses:
			parts.append(_short_status(status, rank) + " per hit")
	else:
		for status: Dictionary in release_statuses:
			parts.append("Impact: " + _short_status(status, rank))
		for status: Dictionary in zone["statuses"]:
			parts.append("Pulse: " + _short_status(status, rank))
	return "; ".join(parts)


static func _short_status(status: Dictionary, rank: int) -> String:
	if status["id"] != StatusDef.SLOW:
		return _status_text(status, rank)
	var magnitude: Variant = status["magnitude_bps"]
	var bps: int = magnitude[rank - 1] if magnitude is Array else magnitude
	var duration := String.num(float(status["duration_ticks"]) / float(CooldownModel.TICKS_PER_SECOND), 2)
	return "Slow %s for %ss" % [percent(bps), duration]


static func _shape_text(shape: Dictionary, center_source: bool) -> String:
	match int(shape["kind"]):
		ImpactShape.Kind.CIRCLE:
			return "%d range around you" % int(shape["radius"]) if center_source else "%d radius at target" % int(shape["radius"])
		ImpactShape.Kind.CONE: return "%d° cone, %d range" % [int(shape["angle_degrees"]), int(shape["range_units"])]
		ImpactShape.Kind.LINE: return "line %d long" % int(shape["range_units"])
		ImpactShape.Kind.RING: return "ring %d to %d around you" % [int(shape["inner_radius"]), int(shape["radius"])]
	return ""


static func _status_text(status: Dictionary, rank: int) -> String:
	var magnitude: Variant = status["magnitude_bps"]
	var bps: int = magnitude[rank - 1] if magnitude is Array else magnitude
	var time := seconds(status["duration_ticks"])
	match status["id"]:
		StatusDef.HASTE: return "+%s attack speed for %s" % [percent(bps), time]
		StatusDef.ARMOR_BREAK: return "Armor Break -%s Physical DEF for %s" % [percent(bps), time]
		StatusDef.STUN: return "Stun for %s" % time
		StatusDef.SLOW: return "Slow -%s move speed for %s" % [percent(bps), time]
		StatusDef.BURN: return "Burn for %s (%s Magic ATK every %s)" % [time, percent(bps), seconds(StatusDef.BURN_PULSE_TICKS)]
	return "%s for %s" % [_words(String(status["id"])), time]
