extends RefCounted
## Read-only Rank I skill-tree preview projection (owner decision 2026-12-19, see
## docs/v1.0.1/W2_SKILL_TREE_PREVIEW.md). A pure function from the menu read model to display
## nodes. It never mutates its input, reads no store and invents no number: Rank I class
## actives/passives are locked silhouettes without any value; the only numbers shown come from
## V101WeaponMasteryRules and the player's own mastery bank.

const SkillLoadoutTransaction = preload("res://game/application/skills/skill_loadout_transaction.gd")
const Rules = preload("res://game/domain/progression/mastery/v101_weapon_mastery_rules.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")

const GATE_LEVEL: int = AttributeAllocation.BASE_CAP
const GATE_TEXT: String = "Level 30 + Foundation Boss clear (Area 03)"
const LOCK_LABEL: String = "Coming in Rank I"
const Build = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
## Rank I arsenal tiers, shown as locked previews with no numbers.
const ARSENAL_TIERS: Array[int] = [2, 3]

## Profession order and display data. Class ids and the family pairing mirror
## V101ItemTemplate.FAMILY_CLASSES / TRIAL_FAMILIES; directions are the SKILL_HANDOFF research tracks.
const PROFESSIONS: Array[Dictionary] = [
	{"id": &"warrior", "name": "Warrior", "family": &"sword", "direction": "Close range / cleave"},
	{"id": &"archer", "name": "Archer", "family": &"slingshot", "direction": "Ranged precision / spacing"},
	{"id": &"wizard", "name": "Wizard", "family": &"wand", "direction": "Magic / casting"},
	{"id": &"brawler", "name": "Brawler", "family": &"gloves", "direction": "Contact / combo"},
	{"id": &"assassin", "name": "Assassin", "family": &"dagger", "direction": "Mobility / burst"},
]

enum State { LOCKED, REACHED, IN_PROGRESS, UNKNOWN }


## Returns `{gate, equipped_family, selected, professions: Array[Dictionary]}`; every value is detached.
static func project(read_model: Dictionary) -> Dictionary:
	var level: int = int(read_model.get("level", 0))
	var rank_id: StringName = StringName(String(read_model.get("rank_id", "base")))
	var class_id: StringName = StringName(String(read_model.get("class_id", "")))
	var equipped: StringName = StringName(String(read_model.get("weapon_family", "")))
	var banks: Variant = read_model.get("mastery_by_family")
	var gate := _gate(level, read_model)
	var equipped_class: StringName = V101ItemTemplate.FAMILY_CLASSES.get(equipped, &"")
	var own_class: StringName = class_id if _is_profession(class_id) else equipped_class
	var out_rows: Array[Dictionary] = []
	for row: Dictionary in PROFESSIONS:
		var shown := row
		if row["id"] == equipped_class and equipped in V101ItemTemplate.RANK_I_WEAPON_FAMILIES:
			shown = row.duplicate()
			shown["family"] = equipped
		out_rows.append(_profession(shown, banks, level, rank_id, equipped, own_class, gate))
	var selected: StringName = own_class if own_class != &"" else PROFESSIONS[0]["id"]
	return {"gate": gate, "equipped_family": equipped, "selected": selected, "professions": out_rows}


static func _is_profession(id: StringName) -> bool:
	for row: Dictionary in PROFESSIONS:
		if row["id"] == id:
			return true
	return false


## Whether the profession has any skill that works today.
static func has_live_skills(profession: StringName) -> bool:
	return not SkillLoadoutTransaction.available(V101SkillCatalog.for_class(profession)).is_empty()


## What the gate still asks for, in short words; a saved boss clear is not asked for again.
static func gate_need(gate: Dictionary, boss: String) -> String:
	return "Lv.30" if gate["foundation"] == &"cleared" else "Lv.30 + " + boss


static func _gate(level: int, model: Dictionary) -> Dictionary:
	var level_met: bool = level >= GATE_LEVEL
	var promoted: bool = String(model.get("rank_id", "")) == String(AttributeAllocation.RANK_1)
	var foundation: StringName = &"unknown"
	match String(model.get("foundation_state", "")):
		"durable_clear": foundation = &"cleared"
		"pending_save": foundation = &"pending"
		"not_cleared": foundation = &"not_cleared"
		_:
			if promoted:
				foundation = &"cleared"  # a promoted character necessarily met the gate
	# `rank1_gate_met` comes from the real first-advancement status (verified durable primary);
	# the preview never decides the gate on its own.
	var authority: bool = bool(model.get("rank1_gate_met", promoted))
	var met: bool = level_met and foundation == &"cleared" and authority
	return {"required_level": GATE_LEVEL, "level": level, "level_met": level_met,
		"foundation": foundation, "met": met, "text": GATE_TEXT}


static func _profession(row: Dictionary, banks: Variant, level: int, rank_id: StringName,
		equipped: StringName, own_class: StringName, gate: Dictionary) -> Dictionary:
	var family: StringName = row["family"]
	var mastery := _mastery(banks, family, level, rank_id)
	var nodes: Array[Dictionary] = []
	nodes.append({"id": &"root", "kind": &"root", "state": State.REACHED, "title": String(row["name"]),
		"sub": SkillFacts.family_name(family), "icon": Registry.weapon_id(family), "tip": String(row["direction"]),
		"number": "", "lane": &"root", "row": 0})
	# Show the two actives, core passive and branch passive of the displayed weapon.
	var counts := {&"active": 0, &"passive": 0}
	for skill: SkillNodeDef in V101SkillCatalog.for_class(row["id"]):
		if skill.kind != SkillNodeDef.CORE and (skill.synergy_family_id != family or skill.kind == SkillNodeDef.CAPSTONE):
			continue
		var lane: StringName = &"active" if skill.kind == SkillNodeDef.ACTIVE else &"passive"
		var index: int = counts[lane]
		counts[lane] = index + 1
		var tip := _core_tip(row["id"]) if skill.kind == SkillNodeDef.CORE else Build.effect_text(skill.skill_id, 1)
		if skill.kind == SkillNodeDef.CORE:
			tip += "\nLv %d" % skill.min_character_level
		else:
			tip += "\nLv %d · %d branch SP" % [skill.min_character_level, skill.min_branch_sp]
		var entry := _locked(StringName("%s_%d" % [lane, index]), lane, Build.skill_name(skill.skill_id),
			"skill_%s_%s" % [family, lane], tip, index)
		entry["skill_id"] = skill.skill_id
		nodes.append(entry)
	nodes.append(_milestone(&"mastery_atk", 0, Rules.ATTACK_MILESTONE_LEVEL, mastery, family,
		"+%s Physical and Magic ATK" % _percent(Rules.ATTACK_MILESTONE_BPS),
		"stat_magic_atk" if V101ItemTemplate.FAMILY_CLASSES.get(family) == &"wizard" else "stat_physical_atk"))
	nodes.append(_milestone(&"mastery_splash", 1, Rules.SPLASH_MILESTONE_LEVEL, mastery, family,
		"Normal attacks splash to nearby enemies (%s damage)" % _percent(Rules.SPLASH_PRE_DEF_BPS), "skill_%s_normal" % family))
	var edges: Array[Array] = [[&"root", &"active_0"], [&"active_0", &"active_1"], [&"root", &"passive_0"],
		[&"passive_0", &"passive_1"], [&"root", &"mastery_atk"], [&"mastery_atk", &"mastery_splash"]]
	return {"id": row["id"], "name": row["name"], "family": family, "family_name": SkillFacts.family_name(family),
		"direction": row["direction"], "equipped": family == equipped, "own_class": row["id"] == own_class,
		"gate_met": gate["met"], "mastery": mastery, "nodes": nodes, "edges": edges,
		"arsenal": _arsenal(row["id"])}


## The profession's three weapon families and their higher-tier looks, all locked.
static func _arsenal(class_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		if V101ItemTemplate.FAMILY_CLASSES[family] != class_id:
			continue
		var tiers: Array[Dictionary] = []
		for tier: int in ARSENAL_TIERS:
			tiers.append({"id": StringName("arm_%s_%d" % [family, tier]), "tier": tier, "state": State.LOCKED,
				"title": "%s · Tier %s" % [String(family).capitalize(), "I".repeat(tier)]})
		out.append({"family": family, "family_name": String(family).capitalize(), "tiers": tiers})
	return out


static func _locked(id: StringName, kind: StringName, title: String, icon: String, tip: String,
		row: int) -> Dictionary:
	return {"id": id, "kind": kind, "state": State.LOCKED, "title": title, "sub": LOCK_LABEL,
		"icon": icon, "tip": tip + "\nUnlocks: " + GATE_TEXT, "number": "", "lane": kind, "row": row}


static func _milestone(id: StringName, row: int, at_level: int, mastery: Dictionary, family: StringName,
		effect: String, icon: String) -> Dictionary:
	var state: State = State.UNKNOWN
	if bool(mastery["known"]):
		state = State.REACHED if int(mastery["level"]) >= at_level else State.IN_PROGRESS
	return {"id": id, "kind": &"mastery", "state": state, "title": "Mastery Lv.%d" % at_level,
		"sub": SkillFacts.family_name(family), "icon": icon, "tip": effect, "number": str(at_level), "lane": &"mastery", "row": row}


## Mastery of one family from the profile bank (points_x100). Unknown when the read model carries no bank.
static func _mastery(banks: Variant, family: StringName, level: int, rank_id: StringName) -> Dictionary:
	var out := {"known": false, "level": 0, "progress_pct": 0, "next_level": 0}
	if not banks is Dictionary:
		return out
	var bank_dict: Dictionary = banks
	var bank: int = int(bank_dict.get(String(family), bank_dict.get(family, 0)))
	var effective: int = Rules.effective_level(bank, level, rank_id)
	if effective < 0:
		return out
	out["known"] = true
	out["level"] = effective
	if effective < level:
		var floor_x100: int = Rules.threshold_x100(effective)
		var span: int = Rules.threshold_x100(effective + 1) - floor_x100
		out["next_level"] = effective + 1
		out["progress_pct"] = clampi(int(100.0 * float(bank - floor_x100) / float(maxi(1, span))), 0, 99)
	return out


static func _percent(bps: int) -> String:
	@warning_ignore("integer_division")
	return "%d%%" % (bps / 100)


static func _core_tip(profession: StringName) -> String:
	var lines := PackedStringArray(["Free at Rank I"])
	for contribution in V101ClassCatalog.core_contributions(profession):
		var amount := Build._stat_value([contribution.stat_id, contribution.modifier_kind], contribution.value)
		var label := String(contribution.stat_id).capitalize().replace("Hp", "HP").replace("Atk", "ATK")
		lines.append("%s %s" % [amount, label])
	for term in V101ClassCatalog.primary_core_terms(profession):
		var attribute := "Agility" if term.attribute_id == &"agi" else String(term.attribute_id).capitalize()
		lines.append("+%s %s" % [Build.percent(term.percent_bps), attribute])
	return "\n".join(lines)
