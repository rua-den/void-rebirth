extends GutTest
## W3-13: the pure projection of the frozen `skill_build` read model. No scene.

const Model = preload("res://game/presentation/screens/skill_build/skill_build_model.gd")
const LIVE: Array = ["warrior_war_cry", "warrior_iron_skin", "warrior_whirl",
	"warrior_rending_slash", "warrior_earthsplitter", "warrior_seismic_ring", "warrior_rampage"]


static func build(profession: String, level: int, points: int, learned: Dictionary = {},
		loadout: Array = [], available: Array = LIVE, gold: int = 100000) -> Dictionary:
	return {"profession": profession, "level": level, "points": points, "learned": learned,
		"loadout": loadout, "available": available, "revision": 4,
		"respec_cost": 50 * level, "gold": gold}


func _skill(projection: Dictionary, id: String) -> Dictionary:
	for branch: Dictionary in projection["branches"]:
		for skill: Dictionary in branch["skills"]:
			if String(skill["id"]) == id:
				return skill
	return {}


func test_structure_names_costs_and_cooldowns_come_from_the_catalog() -> void:
	for class_id: StringName in V101SkillCatalog.class_ids():
		var shown := Model.project(build(String(class_id), 31, 1, {}, [], []))
		assert_true(shown["valid"])
		assert_eq(shown["branches"].size(), 3)
		var ids: Array = []
		for branch: Dictionary in shown["branches"]:
			assert_eq(branch["skills"].size(), 4)
			for skill: Dictionary in branch["skills"]:
				ids.append(skill["id"])
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			assert_eq(ids.has(node.skill_id), node.kind != SkillNodeDef.CORE, String(node.skill_id))
	var warrior := Model.project(build("warrior", 31, 1))
	assert_eq(warrior["core"], "Iron Will")
	assert_eq(warrior["branches"][0]["name"], "Vanguard")
	assert_eq(warrior["branches"][0]["family_name"], "Sword")
	assert_eq(_skill(warrior, "warrior_war_cry")["resource_line"], "Active · 30 Rage · 15s cooldown")
	assert_eq(Model.skill_name(&"wizard_glyph_of_binding"), "Glyph of Binding")


func test_learn_reasons_are_the_ledger_reasons() -> void:
	var fresh := Model.project(build("warrior", 31, 1))
	assert_true(_skill(fresh, "warrior_war_cry")["can_upgrade"])
	assert_eq(_skill(fresh, "warrior_war_cry")["status"], "Learn: 1 SP")
	assert_eq(_skill(fresh, "warrior_war_cry")["operation"], &"learn")
	assert_eq(_skill(fresh, "warrior_iron_skin")["reason"], "Needs Lv.40")
	assert_eq(_skill(fresh, "warrior_whirl")["reason"], "Needs Lv.50")
	var gated := Model.project(build("warrior", 40, 10))
	assert_eq(_skill(gated, "warrior_iron_skin")["reason"], "Needs 3 SP spent in this branch")
	var poor := Model.project(build("warrior", 31, 0, {"warrior_war_cry": 1}))
	assert_eq(_skill(poor, "warrior_war_cry")["reason"], "Needs 1 SP, you have 0")
	assert_eq(_skill(poor, "warrior_war_cry")["operation"], &"rank_up")
	assert_eq(_skill(poor, "warrior_rending_slash")["reason"], "Needs 1 SP, you have 0")
	var maxed := Model.project(build("warrior", 40, 1, {"warrior_war_cry": 5}, [], []))
	assert_eq(_skill(maxed, "warrior_war_cry")["reason"], "Max rank")


func test_a_skill_outside_available_is_not_available_capstones_too() -> void:
	var shown := Model.project(build("warrior", 80, 55))
	for id: String in ["warrior_bloodlust", "warrior_tremor",
			"warrior_maelstrom", "warrior_endless_rampage", "warrior_fault_line"]:
		assert_eq(_skill(shown, id)["reason"], "Not available yet", id)
		assert_false(_skill(shown, id)["can_upgrade"], id)


func test_points_from_cleared_bonus_areas_are_accepted() -> void:
	var shown := Model.project(build("warrior", 31, 3))
	assert_true(_skill(shown, "warrior_war_cry")["can_upgrade"])
	assert_eq(shown["branches"][0]["spent"], 0)
	var impossible := Model.project(build("warrior", 31, 20))
	assert_eq(_skill(impossible, "warrior_war_cry")["reason"], Model.INVALID_TEXT)
	assert_false(_skill(impossible, "warrior_war_cry")["can_slot"])


func test_bonus_points_at_level_30_stop_at_five_areas() -> void:
	var none := Model.project(build("warrior", 30, 0))
	assert_eq(none["branches"][0]["spent"], 0)
	assert_eq(_skill(none, "warrior_war_cry")["reason"], "Needs Lv.31")
	var all_five := Model.project(build("warrior", 30, 5))
	assert_eq(_skill(all_five, "warrior_war_cry")["reason"], "Needs Lv.31")
	assert_eq(_skill(Model.project(build("warrior", 30, 6)), "warrior_war_cry")["reason"], Model.INVALID_TEXT)


func test_level_80_with_five_bonus_areas_is_55_points_with_skills_learned() -> void:
	var learned := {"warrior_war_cry": 5, "warrior_iron_skin": 5}  # 9 + 9 spent of 55
	var shown := Model.project(build("warrior", 80, 37, learned, ["warrior_war_cry"]))
	assert_eq(shown["branches"][0]["spent"], 18)
	assert_true(_skill(shown, "warrior_whirl")["can_upgrade"])
	assert_true(_skill(shown, "warrior_war_cry")["can_slot"])
	assert_eq(shown["loadout"], ["warrior_war_cry"])
	var over := Model.project(build("warrior", 80, 38, learned))
	assert_eq(_skill(over, "warrior_whirl")["reason"], Model.INVALID_TEXT)


func test_a_rank_outside_the_range_is_unreadable_data() -> void:
	for rank: int in [-1, 6, 99]:
		var shown := Model.project(build("warrior", 50, 20, {"warrior_whirl": rank}))
		for id: String in ["warrior_whirl", "warrior_war_cry", "warrior_maelstrom"]:
			assert_eq(_skill(shown, id)["reason"], Model.INVALID_TEXT, "%s %d" % [id, rank])
			assert_false(_skill(shown, id)["can_upgrade"])
			assert_false(_skill(shown, id)["can_slot"])
		assert_eq(shown["branches"][0]["spent"], -1)
		assert_eq(_skill(shown, "warrior_whirl")["effect"], "")
		assert_between(_skill(shown, "warrior_whirl")["rank"], 0, 5)


func test_an_unavailable_or_unlearned_skill_cannot_be_slotted() -> void:
	var shown := Model.project(build("warrior", 50, 20))
	for id: String in ["warrior_bloodlust", "warrior_tremor", "warrior_maelstrom", "warrior_war_cry"]:
		assert_false(_skill(shown, id)["can_slot"], id)


func test_an_empty_availability_projection_keeps_banked_points() -> void:
	for profession: String in ["archer", "wizard", "assassin"]:
		var shown := Model.project(build(profession, 45, 15, {}, [], []))
		assert_eq(shown["points"], 15)
		assert_string_contains(shown["notice"], "Your points are kept")
		for branch: Dictionary in shown["branches"]:
			for skill: Dictionary in branch["skills"]:
				assert_false(skill["can_upgrade"])
				assert_eq(skill["reason"], "Not available yet")
				assert_eq(skill["effect"], "", skill["id"])


func test_brawler_learns_live_skills_and_keeps_the_others_locked() -> void:
	var shown := Model.project(build("brawler", 45, 15, {}, [], ["brawler_rising_dragon"]))
	assert_eq(shown["notice"], "")
	assert_true(_skill(shown, "brawler_rising_dragon")["can_upgrade"])
	assert_string_contains(_skill(shown, "brawler_rising_dragon")["effect"], "110% Physical ATK")
	for id: String in ["brawler_momentum", "brawler_second_wind"]:
		assert_false(_skill(shown, id)["can_upgrade"], id)
		assert_eq(_skill(shown, id)["reason"], "Not available yet", id)
		assert_eq(_skill(shown, id)["effect"], "", id)


func test_loadout_retains_cast_order_and_only_live_learned_actives_are_selectable() -> void:
	var learned := {"warrior_war_cry": 3, "warrior_rending_slash": 1, "warrior_iron_skin": 1}
	var empty := Model.project(build("warrior", 50, 14, learned))
	assert_true(_skill(empty, "warrior_war_cry")["can_slot"])
	assert_false(_skill(empty, "warrior_iron_skin")["can_slot"])
	assert_false(_skill(empty, "warrior_whirl")["can_slot"])
	assert_eq(empty["loadout"], [])
	var order := [&"warrior_rending_slash", "warrior_war_cry"]
	var equipped := build("warrior", 50, 14, learned, order)
	equipped["weapon_family"] = "hammer"
	var shown := Model.project(equipped)
	assert_true(_skill(shown, "warrior_war_cry")["can_slot"])
	assert_true(_skill(shown, "warrior_rending_slash")["can_slot"])
	assert_eq(shown["loadout"], ["warrior_rending_slash", "warrior_war_cry"])
	assert_eq(shown["weapon_family"], &"hammer")
	shown["loadout"].clear()
	assert_eq(equipped["loadout"], order)


func test_effect_numbers_come_from_the_combat_catalog() -> void:
	assert_eq(Model.effect_text(&"warrior_war_cry", 0), 
		"Rank 1: +12% attack speed for 8s\nAttack speed bonus is 15% stronger with a Sword equipped.")
	assert_eq(Model.effect_text(&"warrior_iron_skin", 2),
		"Rank 2: +5% Physical DEF and Magic DEF\nNext rank: +6%")
	assert_eq(Model.effect_text(&"warrior_rending_slash", 5),
		"Rank 5: 220% Physical ATK, 90° cone, 70 range, up to 6 targets; Armor Break -15% Physical DEF for 5s"
		+ "\nDamage is 15% stronger with a Saber equipped.")
	assert_string_contains(Model.effect_text(&"warrior_tremor", 1), "every 6 landed")
	assert_eq(Model.effect_text(&"warrior_rampage", 1),
		"Rank 1: +25% attack speed for 6s; +3 Rage per normal hit while it lasts\nNext rank: +30% attack speed for 6s\nAttack speed bonus is 15% stronger with a Saber equipped.")
	assert_eq(Model.effect_text(&"brawler_feral_frenzy", 5),
		"Rank 5: +50% attack speed for 5s; +4 Chi per normal hit while it lasts\nAttack speed bonus is 15% stronger with Claws equipped.")
	assert_eq(Model.effect_text(&"brawler_rising_dragon", 1),
		"Rank 1: 110% Physical ATK x2 hits, 90° cone, 40 range, up to 1 target; Stun for 0.3s"
		+ "\nNext rank: 120% damage\nDamage is 15% stronger with Gloves equipped.")


func test_respec_says_what_it_refunds_and_why_it_cannot_run() -> void:
	var learned := {"warrior_war_cry": 2, "warrior_whirl": 1}
	var can: Dictionary = Model.project(build("warrior", 31, 0, learned, [], LIVE, 1550))["respec"]
	assert_eq([can["cost"], can["gold"], can["reason"]], [1550, 1550, ""])
	assert_eq(can["ask"], "Refund 2 learned skills (3 SP) and empty both slots? Costs 1550 of your 1550 gold.")
	assert_eq(Model.project(build("warrior", 31, 0, learned, [], LIVE, 1549))["respec"]["reason"],
		"Needs 1550 gold, you have 1549")
	assert_eq(Model.project(build("warrior", 31, 1, {}, [], LIVE, 0))["respec"]["reason"],
		"Nothing learned to refund")


func test_base_and_unknown_professions_are_an_empty_state() -> void:
	for profession: String in ["base", "", "nobody"]:
		var shown := Model.project(build(profession, 12, 0, {}, [], []))
		assert_false(shown["valid"])
		assert_eq(shown["branches"], [])
		assert_ne(shown["notice"], "")


func test_projection_never_mutates_the_read_model() -> void:
	var source := build("warrior", 50, 15, {"warrior_war_cry": 3, "warrior_iron_skin": 1},
		["warrior_war_cry"])
	var before := source.duplicate(true)
	Model.project(source)
	assert_eq(source, before)


func test_target_centred_zones_and_fixed_passives_describe_their_effects() -> void:
	var trap := Model.effect_text(&"archer_trap", 1)
	var radius: float = V101SkillCombatCatalog.definition(&"archer_trap")["shape"]["radius"]
	assert_string_contains(trap, "%d radius at target" % int(radius))
	assert_string_contains(trap, "cast range 280")
	assert_string_contains(trap, "25% Physical ATK on impact and per pulse; Every 1s for 5s")
	assert_string_contains(trap, "Slow 40%")
	assert_string_contains(Model.effect_text(&"wizard_fireball", 1), "15% Magic ATK")
	var pace := Model.effect_text(&"assassin_duelists_pace", 5)
	assert_string_contains(pace, "+7% Attack Speed")
	assert_string_contains(pace, "+5 Move Speed (all ranks)")


func test_gearwright_book_preview_and_known_capstone_after_refund() -> void:
	var learned := {"warrior_war_cry": 5, "warrior_iron_skin": 1, "warrior_whirl": 1}
	var spent := SkillPointLedger.spent_for(V101SkillCatalog.for_class(&"warrior"), learned)
	var input := build("warrior", 60, 33 - spent, learned, [], LIVE + ["warrior_maelstrom"])
	var card := _skill(Model.project(input), "warrior_maelstrom")
	assert_eq(card["reason"], "Defeat Gearwright for a Skill Book")
	assert_string_contains(card["effect"], "110 radius")
	input["skill_books"] = 1
	card = _skill(Model.project(input), "warrior_maelstrom")
	assert_true(card["can_upgrade"])
	assert_eq(card["cost"], 3)
	assert_string_contains(card["resource_line"], "Book 1/1")
	input["skill_books"] = 0
	input["known_capstones"] = ["warrior_maelstrom"]
	card = _skill(Model.project(input), "warrior_maelstrom")
	assert_true(card["can_upgrade"])
	assert_string_contains(card["resource_line"], "Already known")


func test_current_active_shows_the_learned_upgrade_without_mutating_base() -> void:
	var before := Model.effect_text(&"warrior_whirl", 1)
	assert_string_contains(before, "x3 hits")
	var active := Model.effect_text(&"warrior_whirl", 1, {"warrior_maelstrom": 1})
	assert_string_contains(active, "x5 hits")
	assert_string_contains(active, "110 range")
	assert_eq(Model.effect_text(&"warrior_whirl", 1), before)
	assert_string_contains(Model.effect_text(&"brawler_hundred_fists", 1, {"brawler_thousand_fists": 1}), "final stun 0.3s")


func test_conditions_and_scatter_explain_how_to_trigger_them() -> void:
	var hints := {&"warrior_bloodlust": "per 10% missing HP", &"archer_eagle_eye": "150 units",
		&"wizard_attunement": "Slow or Burn", &"brawler_predator": "50% HP or less",
		&"assassin_backstab": "from behind", &"assassin_reapers_edge": "30% HP or less"}
	for id: StringName in hints:
		var lines := Model.effect_text(id, 1).split("\n")
		assert_eq(lines.size(), 2, String(id))
		for line: String in lines:
			assert_string_contains(line, hints[id])
		assert_false(Model.effect_text(id, 5).contains("Next rank"))
	assert_string_contains(Model.effect_text(&"archer_scatter_bolts", 1), "60° cone, 220 range, up to 7 targets")


func test_trap_progression_applies_to_impact_and_pulses() -> void:
	var maxed := Model.effect_text(&"archer_trap", 5)
	assert_string_contains(maxed, "45% Physical ATK on impact and per pulse")
	assert_string_contains(maxed, "96 radius at target")
	assert_string_contains(Model.effect_text(&"archer_trap", 1), "30% damage")


func test_gates_states_and_connector_targets_come_from_the_catalog() -> void:
	var shown := Model.project(build("warrior", 40, 9, {"warrior_war_cry": 3}))
	assert_eq(shown["gates"], [{"row": 1, "level": 31, "points": 0}, {"row": 2, "level": 40, "points": 3},
		{"row": 3, "level": 50, "points": 6}, {"row": 4, "level": 60, "points": 10}])
	assert_eq([_skill(shown, "warrior_war_cry")["state"], _skill(shown, "warrior_iron_skin")["state"],
		_skill(shown, "warrior_whirl")["state"]], [&"learned", &"learnable", &"locked"])
	var targets: Dictionary = {}
	for branch: Dictionary in shown["branches"]:
		for skill: Dictionary in branch["skills"]:
			if skill["target_id"] != &"":
				targets[String(skill["id"])] = String(skill["target_id"])
	assert_eq(targets, {"warrior_maelstrom": "warrior_whirl", "warrior_endless_rampage": "warrior_rampage",
		"warrior_fault_line": "warrior_earthsplitter"})
	assert_eq(Model.project(build("base", 12, 0, {}, [], []))["gates"], [])
