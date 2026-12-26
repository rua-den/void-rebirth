class_name V101SkillCatalog
extends RefCounted
## Authored Rank I trees (SKILLS_AND_WEAPONS 5.2-5.6, V101-D50). Ids are frozen once
## integrated. Resource costs are hundredths of a point (V101-D46). No combat values.
## Each branch: [branch, family, row 1 [active, cost, cooldown], row 2 passive,
## row 3 [active, cost, cooldown], row 4 [capstone, target, cooldown delta]].

const TREES: Dictionary = {
	&"warrior": {"resource_id": &"rage", "core": &"warrior_iron_will", "branches": [
		[&"vanguard", &"sword", [&"warrior_war_cry", 3000, 900], &"warrior_iron_skin",
			[&"warrior_whirl", 4000, 600], [&"warrior_maelstrom", &"warrior_whirl", 0]],
		[&"berserker", &"saber", [&"warrior_rending_slash", 3000, 480], &"warrior_bloodlust",
			[&"warrior_rampage", 5000, 1200], [&"warrior_endless_rampage", &"warrior_rampage", 0]],
		[&"earthbreaker", &"hammer", [&"warrior_earthsplitter", 3500, 600], &"warrior_tremor",
			[&"warrior_seismic_ring", 4500, 720], [&"warrior_fault_line", &"warrior_earthsplitter", 0]],
	]},
	&"archer": {"resource_id": &"focus", "core": &"archer_steady_aim", "branches": [
		[&"hunter", &"slingshot", [&"archer_volley", 1800, 480], &"archer_quick_draw",
			[&"archer_trap", 2400, 720], [&"archer_barbed_trap", &"archer_trap", 0]],
		[&"ranger", &"bow", [&"archer_piercing_shot", 3500, 540], &"archer_eagle_eye",
			[&"archer_rain_of_arrows", 3000, 900], [&"archer_storm_of_arrows", &"archer_rain_of_arrows", 0]],
		[&"arbalist", &"crossbow", [&"archer_heavy_bolt", 4000, 600], &"archer_reload_drills",
			[&"archer_scatter_bolts", 4500, 720], [&"archer_explosive_bolt", &"archer_heavy_bolt", 0]],
	]},
	&"wizard": {"resource_id": &"mana", "core": &"wizard_arcane_mind", "branches": [
		[&"arcanist", &"wand", [&"wizard_arcane_barrage", 3500, 480], &"wizard_mana_flow",
			[&"wizard_arcane_nova", 5500, 780], [&"wizard_overcharge", &"wizard_arcane_barrage", 0]],
		[&"elementalist", &"rod", [&"wizard_fireball", 4000, 540], &"wizard_attunement",
			[&"wizard_frost_nova", 4500, 720], [&"wizard_meteor", &"wizard_fireball", 120]],
		[&"scholar", &"spellbook", [&"wizard_glyph_of_binding", 4000, 660], &"wizard_studious",
			[&"wizard_tome_storm", 5500, 840], [&"wizard_grand_grimoire", &"wizard_glyph_of_binding", 0]],
	]},
	&"brawler": {"resource_id": &"chi", "core": &"brawler_iron_body", "branches": [
		[&"pugilist", &"gloves", [&"brawler_rising_dragon", 3000, 480], &"brawler_momentum",
			[&"brawler_hundred_fists", 5000, 720], [&"brawler_thousand_fists", &"brawler_hundred_fists", 0]],
		[&"iron_fist", &"knuckle_dusters", [&"brawler_iron_rush", 3000, 540], &"brawler_second_wind",
			[&"brawler_meteor_fist", 5000, 840], [&"brawler_iron_avalanche", &"brawler_meteor_fist", 0]],
		[&"beast", &"claws", [&"brawler_rend", 3000, 480], &"brawler_predator",
			[&"brawler_feral_frenzy", 4500, 1200], [&"brawler_apex_frenzy", &"brawler_feral_frenzy", 0]],
	]},
	&"assassin": {"resource_id": &"energy", "core": &"assassin_shadow_instinct", "branches": [
		[&"shadow", &"dagger", [&"assassin_shadowstep", 3000, 420], &"assassin_backstab",
			[&"assassin_mark_for_death", 3500, 720], [&"assassin_death_mark", &"assassin_mark_for_death", 0]],
		[&"duelist", &"curved_sword", [&"assassin_crescent_flurry", 3500, 360], &"assassin_duelists_pace",
			[&"assassin_blade_dance", 5000, 780], [&"assassin_endless_dance", &"assassin_blade_dance", 0]],
		[&"reaper", &"dual_blades", [&"assassin_fan_of_knives", 3500, 480], &"assassin_reapers_edge",
			[&"assassin_death_lotus", 5500, 840], [&"assassin_lotus_bloom", &"assassin_death_lotus", 0]],
	]},
}


static func class_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(TREES.keys())
	return ids


## Empty for Base and unknown classes.
static func resource_id(class_id: StringName) -> StringName:
	return TREES[class_id]["resource_id"] if TREES.has(class_id) else &""


## Fresh nodes of one profession, core first; empty for Base and unknown classes.
static func for_class(class_id: StringName) -> Array[SkillNodeDef]:
	var nodes: Array[SkillNodeDef] = []
	if not TREES.has(class_id):
		return nodes
	var tree: Dictionary = TREES[class_id]
	var resource: StringName = tree["resource_id"]
	nodes.append(SkillNodeDef.core(tree["core"], class_id))
	for row: Array in tree["branches"]:
		var branch: StringName = row[0]
		var family: StringName = row[1]
		nodes.append(SkillNodeDef.active(row[2][0], class_id, branch, 1, family, resource, row[2][1], row[2][2]))
		nodes.append(SkillNodeDef.passive(row[3], class_id, branch, 2, family))
		nodes.append(SkillNodeDef.active(row[4][0], class_id, branch, 3, family, resource, row[4][1], row[4][2]))
		var capstone := SkillNodeDef.capstone(row[5][0], class_id, branch, family, row[5][1], row[5][2])
		if V101SkillCombatCatalog.is_live_capstone(capstone):
			capstone.min_character_level = SkillNodeDef.LIVE_CAPSTONE_LEVEL
		nodes.append(capstone)
	return nodes


static func find(skill_id: StringName) -> SkillNodeDef:
	for class_id: StringName in class_ids():
		for node: SkillNodeDef in for_class(class_id):
			if node.skill_id == skill_id:
				return node
	return null


## The profile codec's trusted projection: skill id -> {class_id, active}. The core is
## never stored as learned, so it is not listed.
static func save_projection() -> Dictionary:
	var projection: Dictionary = {}
	for class_id: StringName in class_ids():
		for node: SkillNodeDef in for_class(class_id):
			if node.kind != SkillNodeDef.CORE:
				projection[String(node.skill_id)] = {"class_id": String(class_id),
					"active": node.kind == SkillNodeDef.ACTIVE}
	return projection
