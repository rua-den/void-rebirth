extends GutTest
## W3-03 authored trees against SKILLS_AND_WEAPONS 5.2-5.6 (V101-D50). The literal tables
## here are the id freeze and the cost/cooldown oracle; they are not derived from the catalog.

const RESOURCES: Dictionary = {&"warrior": &"rage", &"archer": &"focus", &"wizard": &"mana",
	&"brawler": &"chi", &"assassin": &"energy"}

## class -> [core, then per branch: branch, family, R1, R2, R3, R4].
const IDS: Dictionary = {
	&"warrior": ["warrior_iron_will", [
		["vanguard", "sword", "warrior_war_cry", "warrior_iron_skin", "warrior_whirl", "warrior_maelstrom"],
		["berserker", "saber", "warrior_rending_slash", "warrior_bloodlust", "warrior_rampage", "warrior_endless_rampage"],
		["earthbreaker", "hammer", "warrior_earthsplitter", "warrior_tremor", "warrior_seismic_ring", "warrior_fault_line"]]],
	&"archer": ["archer_steady_aim", [
		["hunter", "slingshot", "archer_volley", "archer_quick_draw", "archer_trap", "archer_barbed_trap"],
		["ranger", "bow", "archer_piercing_shot", "archer_eagle_eye", "archer_rain_of_arrows", "archer_storm_of_arrows"],
		["arbalist", "crossbow", "archer_heavy_bolt", "archer_reload_drills", "archer_scatter_bolts", "archer_explosive_bolt"]]],
	&"wizard": ["wizard_arcane_mind", [
		["arcanist", "wand", "wizard_arcane_barrage", "wizard_mana_flow", "wizard_arcane_nova", "wizard_overcharge"],
		["elementalist", "rod", "wizard_fireball", "wizard_attunement", "wizard_frost_nova", "wizard_meteor"],
		["scholar", "spellbook", "wizard_glyph_of_binding", "wizard_studious", "wizard_tome_storm", "wizard_grand_grimoire"]]],
	&"brawler": ["brawler_iron_body", [
		["pugilist", "gloves", "brawler_rising_dragon", "brawler_momentum", "brawler_hundred_fists", "brawler_thousand_fists"],
		["iron_fist", "knuckle_dusters", "brawler_iron_rush", "brawler_second_wind", "brawler_meteor_fist", "brawler_iron_avalanche"],
		["beast", "claws", "brawler_rend", "brawler_predator", "brawler_feral_frenzy", "brawler_apex_frenzy"]]],
	&"assassin": ["assassin_shadow_instinct", [
		["shadow", "dagger", "assassin_shadowstep", "assassin_backstab", "assassin_mark_for_death", "assassin_death_mark"],
		["duelist", "curved_sword", "assassin_crescent_flurry", "assassin_duelists_pace", "assassin_blade_dance", "assassin_endless_dance"],
		["reaper", "dual_blades", "assassin_fan_of_knives", "assassin_reapers_edge", "assassin_death_lotus", "assassin_lotus_bloom"]]],
}

## active -> [resource points, cooldown ticks].
const ACTIVES: Dictionary = {
	"warrior_war_cry": [30, 900], "warrior_whirl": [40, 600], "warrior_rending_slash": [30, 480],
	"warrior_rampage": [50, 1200], "warrior_earthsplitter": [35, 600], "warrior_seismic_ring": [45, 720],
	"archer_volley": [18, 480], "archer_trap": [24, 720], "archer_piercing_shot": [35, 540],
	"archer_rain_of_arrows": [30, 900], "archer_heavy_bolt": [40, 600], "archer_scatter_bolts": [45, 720],
	"wizard_arcane_barrage": [35, 480], "wizard_arcane_nova": [55, 780], "wizard_fireball": [40, 540],
	"wizard_frost_nova": [45, 720], "wizard_glyph_of_binding": [40, 660], "wizard_tome_storm": [55, 840],
	"brawler_rising_dragon": [30, 480], "brawler_hundred_fists": [50, 720], "brawler_iron_rush": [30, 540],
	"brawler_meteor_fist": [50, 840], "brawler_rend": [30, 480], "brawler_feral_frenzy": [45, 1200],
	"assassin_shadowstep": [30, 420], "assassin_mark_for_death": [35, 720],
	"assassin_crescent_flurry": [35, 360], "assassin_blade_dance": [50, 780],
	"assassin_fan_of_knives": [35, 480], "assassin_death_lotus": [55, 840],
}

## capstone -> upgraded active.
const CAPSTONES: Dictionary = {
	"warrior_maelstrom": "warrior_whirl", "warrior_endless_rampage": "warrior_rampage",
	"warrior_fault_line": "warrior_earthsplitter", "archer_barbed_trap": "archer_trap",
	"archer_storm_of_arrows": "archer_rain_of_arrows", "archer_explosive_bolt": "archer_heavy_bolt",
	"wizard_overcharge": "wizard_arcane_barrage", "wizard_meteor": "wizard_fireball",
	"wizard_grand_grimoire": "wizard_glyph_of_binding", "brawler_thousand_fists": "brawler_hundred_fists",
	"brawler_iron_avalanche": "brawler_meteor_fist", "brawler_apex_frenzy": "brawler_feral_frenzy",
	"assassin_death_mark": "assassin_mark_for_death", "assassin_endless_dance": "assassin_blade_dance",
	"assassin_lotus_bloom": "assassin_death_lotus",
}


func _node(nodes: Array[SkillNodeDef], id: String) -> SkillNodeDef:
	for node: SkillNodeDef in nodes:
		if String(node.skill_id) == id:
			return node
	return null


func test_five_professions_with_frozen_ids_branches_and_rows() -> void:
	assert_eq(V101SkillCatalog.class_ids(), Array(IDS.keys(), TYPE_STRING_NAME, &"", null))
	var all: Dictionary = {}
	for class_id: StringName in IDS:
		var nodes := V101SkillCatalog.for_class(class_id)
		assert_eq(nodes.size(), 13, String(class_id))
		var core := _node(nodes, IDS[class_id][0])
		assert_eq(core.kind, SkillNodeDef.CORE)
		assert_eq([core.row, core.branch_id, core.learn_cost_sp], [0, &"", 0])
		for branch: Array in IDS[class_id][1]:
			for row: int in range(1, 5):
				var node := _node(nodes, branch[row + 1])
				assert_not_null(node, branch[row + 1])
				assert_eq([node.class_id, String(node.branch_id), String(node.synergy_family_id), node.row, node.kind],
					[class_id, branch[0], branch[1], row, [SkillNodeDef.ACTIVE, SkillNodeDef.PASSIVE,
						SkillNodeDef.ACTIVE, SkillNodeDef.CAPSTONE][row - 1]], branch[row + 1])
				var level: int = [31, 40, 50, 65][row - 1]
				if node.skill_id in [&"warrior_endless_rampage", &"brawler_apex_frenzy", &"archer_explosive_bolt", &"warrior_fault_line", &"brawler_iron_avalanche", &"warrior_maelstrom", &"archer_storm_of_arrows", &"wizard_meteor", &"wizard_overcharge", &"wizard_grand_grimoire", &"archer_barbed_trap",
						&"brawler_thousand_fists", &"assassin_lotus_bloom"]:
					level = 60
				assert_eq([node.min_character_level, node.min_branch_sp], [level, [0, 3, 6, 10][row - 1]])
		for node: SkillNodeDef in nodes:
			all[node.skill_id] = true
			assert_true(V101ItemTemplate.valid_id(node.skill_id))
		var kinds := {}
		for node: SkillNodeDef in nodes:
			kinds[node.kind] = int(kinds.get(node.kind, 0)) + 1
		assert_eq(kinds, {SkillNodeDef.CORE: 1, SkillNodeDef.ACTIVE: 6, SkillNodeDef.PASSIVE: 3,
			SkillNodeDef.CAPSTONE: 3})
	assert_eq(all.size(), 65, "Ids are unique across professions.")


func test_active_costs_are_hundredths_and_cooldowns_match() -> void:
	var seen := 0
	for class_id: StringName in RESOURCES:
		assert_eq(V101SkillCatalog.resource_id(class_id), RESOURCES[class_id])
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			if node.kind != SkillNodeDef.ACTIVE:
				assert_eq([node.resource_id, node.resource_cost, node.cooldown_ticks], [&"", 0, 0], String(node.skill_id))
				continue
			seen += 1
			var row: Array = ACTIVES[String(node.skill_id)]
			assert_eq([node.resource_id, node.resource_cost, node.cooldown_ticks],
				[RESOURCES[class_id], row[0] * 100, row[1]], String(node.skill_id))
	assert_eq(seen, ACTIVES.size())


func test_capstones_name_their_active_and_only_meteor_changes_cooldown() -> void:
	for id: String in CAPSTONES:
		var node := V101SkillCatalog.find(StringName(id))
		assert_eq(String(node.capstone_target_skill_id), CAPSTONES[id], id)
		assert_eq(node.cooldown_delta_ticks, 120 if id == "wizard_meteor" else 0, id)


func test_authored_trees_validate_and_queries_are_detached() -> void:
	for class_id: StringName in RESOURCES:
		var result := SkillTreeRules.validate(V101SkillCatalog.for_class(class_id), class_id, RESOURCES[class_id])
		assert_true(result.is_valid(), result.summary())
	var changed := V101SkillCatalog.find(&"warrior_war_cry")
	changed.resource_cost = 1
	changed.rank_costs_sp[0] = 9
	assert_eq(V101SkillCatalog.find(&"warrior_war_cry").resource_cost, 3000)
	assert_eq(V101SkillCatalog.find(&"warrior_war_cry").rank_costs_sp, [1, 2, 2, 3] as Array[int])
	assert_eq(SkillNodeDef.RANK_COSTS_SP, [1, 2, 2, 3] as Array[int])
	assert_null(V101SkillCatalog.find(&"warrior_unknown"))
	assert_eq(V101SkillCatalog.for_class(&"base").size(), 0)
	assert_eq(V101SkillCatalog.resource_id(&"base"), &"")


func test_validation_rejects_each_broken_rule() -> void:
	var breakers: Dictionary = {
		"duplicate id": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").skill_id = &"warrior_war_cry",
		"foreign prefix": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_iron_skin").skill_id = &"archer_iron_skin",
		"foreign class": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_iron_skin").class_id = &"archer",
		"row kind": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_iron_skin").row = 1,
		"other branch target": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_maelstrom").capstone_target_skill_id = &"warrior_rampage",
		"passive target": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_maelstrom").capstone_target_skill_id = &"warrior_iron_skin",
		"no cooldown": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").cooldown_ticks = 0,
		"wrong resource": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").resource_id = &"mana",
		"passive cost": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_iron_skin").resource_cost = 100,
		"rank array": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").rank_costs_sp.pop_back(),
		"negative cost": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").rank_costs_sp[0] = -1,
		"free capstone book": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_maelstrom").books_required = 0,
		"gate": func(nodes: Array[SkillNodeDef]) -> void:
			_node(nodes, "warrior_whirl").min_branch_sp = 0,
		"family of another class": func(nodes: Array[SkillNodeDef]) -> void:
			for node: SkillNodeDef in nodes:
				if node.branch_id == &"vanguard":
					node.synergy_family_id = &"bow",
		"missing core": func(nodes: Array[SkillNodeDef]) -> void:
			nodes.remove_at(0),
		"missing node": func(nodes: Array[SkillNodeDef]) -> void:
			nodes.pop_back(),
	}
	for label: String in breakers:
		var nodes := V101SkillCatalog.for_class(&"warrior")
		breakers[label].call(nodes)
		assert_false(SkillTreeRules.validate(nodes, &"warrior", &"rage").is_valid(), label)


func test_save_projection_satisfies_the_existing_codec_rule() -> void:
	var projection := V101SkillCatalog.save_projection()
	assert_eq(projection.size(), 60)
	assert_false(projection.has("warrior_iron_will"))
	assert_eq(projection["warrior_war_cry"], {"class_id": "warrior", "active": true})
	assert_eq(projection["warrior_iron_skin"], {"class_id": "warrior", "active": false})
	# V101-D50/D51: the codec also needs reachable ranks and earned minus spent (10 - 5).
	var row := {"class_id": "warrior", "rank_id": "rank_1", "level": 40, "skill_points": 5,
		"world_progress": {}, "learned_skills": {"warrior_war_cry": 3, "warrior_iron_skin": 1},
		"skill_loadout": ["warrior_war_cry"]}
	assert_true(V101ProfileSaveCodec._validate_skills(row, &"warrior", &"rank_1", projection))
	assert_false(V101ProfileSaveCodec._validate_skills(row, &"archer", &"rank_1", projection))
