extends GutTest
## W3-03 derived points (V101-D50), restore checks, and the 15 example builds of
## SKILLS_AND_WEAPONS 5.2-5.6 as oracle.

const BOSSES: Array = ["area_04", "area_05", "area_06", "area_07", "area_08"]
## SP the spec lists per skill -> rank reached (capstones list 3).
const RANK_FOR_SP: Dictionary = {1: 1, 2: 2, 4: 3, 6: 4, 9: 5}

## [name, class, {skill: SP}, banked SP, slotted actives]. Full branches list 9+9+9+3.
const BUILDS: Array = [
	["Whirlwind Vanguard", &"warrior", {"warrior_war_cry": 9, "warrior_iron_skin": 9, "warrior_whirl": 9,
		"warrior_maelstrom": 3, "warrior_rending_slash": 9, "warrior_bloodlust": 9, "warrior_rampage": 6,
		"warrior_earthsplitter": 1}, 0, ["warrior_whirl", "warrior_rampage"]],
	["Quake Breaker", &"warrior", {"warrior_earthsplitter": 9, "warrior_tremor": 9, "warrior_seismic_ring": 9,
		"warrior_fault_line": 3, "warrior_war_cry": 9, "warrior_iron_skin": 9, "warrior_whirl": 6}, 1,
		["warrior_earthsplitter", "warrior_seismic_ring"]],
	["Blood Saber", &"warrior", {"warrior_rending_slash": 9, "warrior_bloodlust": 9, "warrior_rampage": 9,
		"warrior_endless_rampage": 3, "warrior_war_cry": 9, "warrior_iron_skin": 9, "warrior_whirl": 6}, 1,
		["warrior_rending_slash", "warrior_rampage"]],
	["Volley Hunter", &"archer", {"archer_volley": 9, "archer_quick_draw": 9, "archer_trap": 9,
		"archer_barbed_trap": 3, "archer_piercing_shot": 9, "archer_eagle_eye": 9, "archer_rain_of_arrows": 6}, 1,
		["archer_volley", "archer_rain_of_arrows"]],
	["Siege Arbalist", &"archer", {"archer_heavy_bolt": 9, "archer_reload_drills": 9, "archer_scatter_bolts": 9,
		"archer_explosive_bolt": 3, "archer_piercing_shot": 9, "archer_eagle_eye": 9, "archer_rain_of_arrows": 6},
		1, ["archer_heavy_bolt", "archer_scatter_bolts"]],
	["Sniper", &"archer", {"archer_piercing_shot": 9, "archer_eagle_eye": 9, "archer_rain_of_arrows": 9,
		"archer_storm_of_arrows": 3, "archer_heavy_bolt": 9, "archer_reload_drills": 9, "archer_scatter_bolts": 6},
		1, ["archer_piercing_shot", "archer_heavy_bolt"]],
	["Pyromancer", &"wizard", {"wizard_fireball": 9, "wizard_attunement": 9, "wizard_frost_nova": 9,
		"wizard_meteor": 3, "wizard_arcane_barrage": 9, "wizard_mana_flow": 9, "wizard_arcane_nova": 6}, 1,
		["wizard_fireball", "wizard_frost_nova"]],
	["Arcane Storm", &"wizard", {"wizard_arcane_barrage": 9, "wizard_mana_flow": 9, "wizard_arcane_nova": 9,
		"wizard_overcharge": 3, "wizard_glyph_of_binding": 9, "wizard_studious": 9, "wizard_tome_storm": 6}, 1,
		["wizard_arcane_barrage", "wizard_arcane_nova"]],
	["Controller", &"wizard", {"wizard_glyph_of_binding": 9, "wizard_studious": 9, "wizard_tome_storm": 9,
		"wizard_grand_grimoire": 3, "wizard_fireball": 9, "wizard_attunement": 9, "wizard_frost_nova": 6}, 1,
		["wizard_glyph_of_binding", "wizard_frost_nova"]],
	["Combo Pugilist", &"brawler", {"brawler_rising_dragon": 9, "brawler_momentum": 9, "brawler_hundred_fists": 9,
		"brawler_thousand_fists": 3, "brawler_rend": 9, "brawler_predator": 9, "brawler_feral_frenzy": 6}, 1,
		["brawler_rising_dragon", "brawler_hundred_fists"]],
	["Juggernaut", &"brawler", {"brawler_iron_rush": 9, "brawler_second_wind": 9, "brawler_meteor_fist": 9,
		"brawler_iron_avalanche": 3, "brawler_rising_dragon": 9, "brawler_momentum": 9, "brawler_hundred_fists": 6},
		1, ["brawler_iron_rush", "brawler_meteor_fist"]],
	["Feral", &"brawler", {"brawler_rend": 9, "brawler_predator": 9, "brawler_feral_frenzy": 9,
		"brawler_apex_frenzy": 3, "brawler_iron_rush": 9, "brawler_second_wind": 9, "brawler_meteor_fist": 6}, 1,
		["brawler_rend", "brawler_feral_frenzy"]],
	["Shadow Executioner", &"assassin", {"assassin_shadowstep": 9, "assassin_backstab": 9,
		"assassin_mark_for_death": 9, "assassin_death_mark": 3, "assassin_fan_of_knives": 9,
		"assassin_reapers_edge": 9, "assassin_death_lotus": 6}, 1,
		["assassin_shadowstep", "assassin_mark_for_death"]],
	["Blade Dancer", &"assassin", {"assassin_crescent_flurry": 9, "assassin_duelists_pace": 9,
		"assassin_blade_dance": 9, "assassin_endless_dance": 3, "assassin_shadowstep": 9, "assassin_backstab": 9,
		"assassin_mark_for_death": 6}, 1, ["assassin_crescent_flurry", "assassin_blade_dance"]],
	["Lotus Reaper", &"assassin", {"assassin_fan_of_knives": 9, "assassin_reapers_edge": 9,
		"assassin_death_lotus": 9, "assassin_lotus_bloom": 3, "assassin_crescent_flurry": 9,
		"assassin_duelists_pace": 9, "assassin_blade_dance": 6}, 1,
		["assassin_fan_of_knives", "assassin_death_lotus"]],
]


func _restore(class_id: StringName, level: int, areas: Array, learned: Dictionary, unspent: int,
		diag: ValidationResult, rank: StringName = &"rank_1", known: Array = []) -> SkillPointLedger:
	return SkillPointLedger.restore(V101SkillCatalog.for_class(class_id), class_id, rank, level, areas,
		learned, unspent, diag, known)


func test_points_are_level_beyond_30_plus_bonus_areas() -> void:
	assert_eq(SkillPointLedger.earned_for(30, &"rank_1", []), 0)
	assert_eq(SkillPointLedger.earned_for(31, &"rank_1", []), 1)
	assert_eq(SkillPointLedger.earned_for(80, &"rank_1", []), 50)
	assert_eq(SkillPointLedger.earned_for(80, &"rank_1", BOSSES), 55)
	assert_eq(SkillPointLedger.earned_for(30, &"rank_1", BOSSES), 5)
	assert_eq(SkillPointLedger.earned_for(31, &"rank_1",
		["area_01", "area_02", "area_03", "area_09", "area_04", &"area_04", "area_04", 5]), 2)
	assert_eq(SkillPointLedger.earned_for(30, &"base", BOSSES), 0)
	for bad: Array in [[81, &"rank_1"], [29, &"rank_1"], [31, &"base"], [0, &"base"], [40, &"rank_2"]]:
		assert_eq(SkillPointLedger.earned_for(bad[0], bad[1], []), -1, str(bad))


func test_every_example_build_is_reachable_at_80_and_totals_55() -> void:
	assert_eq(BUILDS.size(), 15)
	for build: Array in BUILDS:
		var label: String = build[0]
		var diag := ValidationResult.new()
		var ledger := _restore(build[1], 80, BOSSES, {}, 55, diag)
		assert_not_null(ledger, diag.summary())
		var listed: Dictionary = build[2]
		var total := 0
		# Spend branch by branch in row order, one full skill at a time.
		for node: SkillNodeDef in V101SkillCatalog.for_class(build[1]):
			var id := String(node.skill_id)
			if not listed.has(id):
				continue
			total += listed[id]
			var target: int = 1 if node.kind == SkillNodeDef.CAPSTONE else RANK_FOR_SP[listed[id]]
			assert_true(ledger.learn(node.skill_id, 1).accepted, "%s learns %s" % [label, id])
			for step: int in target - 1:
				assert_true(ledger.rank_up(node.skill_id).accepted, "%s ranks %s" % [label, id])
		assert_eq(total + build[3], 55, label)
		assert_eq([ledger.spent(), ledger.unspent()], [total, build[3]], label)
		var slots: Array = []
		for index: int in build[4].size():
			var placed := SkillLoadoutRules.set_slot(ledger, slots, index, StringName(build[4][index]))
			assert_true(placed.accepted, "%s slots %s: %s" % [label, build[4][index], placed.reason])
			slots = placed.slots
		assert_eq(slots, build[4], label)
		var reopened := _restore(build[1], 80, BOSSES, ledger.learned(), ledger.unspent(), diag)
		assert_not_null(reopened, "%s reopens: %s" % [label, diag.summary()])
		if reopened != null:
			assert_eq(reopened.learned(), ledger.learned(), label)
			assert_eq(reopened.known_capstones(), ledger.known_capstones(), label)


func test_restore_is_detached_and_conserves_points() -> void:
	var learned := {"warrior_war_cry": 2}
	var diag := ValidationResult.new()
	var ledger := _restore(&"warrior", 35, [], learned, 3, diag)
	assert_eq([ledger.earned(), ledger.spent(), ledger.unspent(), ledger.rank_of(&"warrior_war_cry")], [5, 2, 3, 2])
	learned["warrior_war_cry"] = 5
	ledger.learned()["warrior_whirl"] = 5
	assert_eq(ledger.learned(), {"warrior_war_cry": 2})
	for unspent: int in [2, 4, -1]:
		assert_null(_restore(&"warrior", 35, [], {"warrior_war_cry": 2}, unspent, ValidationResult.new()))
	assert_null(_restore(&"warrior", 31, [], {"warrior_war_cry": 2}, -1, ValidationResult.new()), "Overspent.")


func test_restore_rejects_states_the_operations_cannot_produce() -> void:
	# [label, class, level, learned]; unspent is made consistent where a cost exists.
	var cases: Array = [
		["unknown", &"warrior", 80, {"warrior_nothing": 1}],
		["other class", &"warrior", 80, {"archer_volley": 1}],
		["core stored", &"warrior", 80, {"warrior_iron_will": 1}],
		["rank zero", &"warrior", 80, {"warrior_war_cry": 0}],
		["rank six", &"warrior", 80, {"warrior_war_cry": 6}],
		["float rank", &"warrior", 80, {"warrior_war_cry": 1.0}],
		["level gate", &"warrior", 39, {"warrior_war_cry": 3, "warrior_iron_skin": 1}],
		["branch gate", &"warrior", 80, {"warrior_war_cry": 2, "warrior_iron_skin": 1}],
		["gate from another branch", &"warrior", 80, {"warrior_earthsplitter": 3, "warrior_iron_skin": 1}],
		["later row cannot open an earlier one", &"warrior", 80, {"warrior_iron_skin": 5, "warrior_whirl": 5}],
		["capstone without target", &"warrior", 80,
			{"warrior_war_cry": 5, "warrior_iron_skin": 1, "warrior_maelstrom": 1}],
	]
	var spent: Dictionary = {1: 1, 2: 2, 3: 4, 4: 6, 5: 9}
	for case: Array in cases:
		var total := 0
		for id: String in case[3]:
			total += 3 if id == "warrior_maelstrom" else int(spent.get(int(case[3][id]), 0))
		var diag := ValidationResult.new()
		assert_null(_restore(case[1], case[2], BOSSES, case[3], case[2] - 30 + 5 - total, diag), case[0])
		assert_false(diag.is_valid(), case[0])


func test_restore_checks_identity_rank_and_known_capstones() -> void:
	var diag := ValidationResult.new()
	var base := _restore(&"base", 30, [], {}, 0, diag, &"base")
	assert_eq([base.earned(), base.unspent()], [0, 0])
	assert_eq(base.learn(&"warrior_war_cry").reason, SkillPointLedger.UNKNOWN_SKILL)
	assert_null(_restore(&"base", 30, [], {"warrior_war_cry": 1}, 0, ValidationResult.new(), &"base"))
	assert_null(_restore(&"warrior", 30, [], {}, 0, ValidationResult.new(), &"base"))
	assert_null(_restore(&"base", 31, [], {}, 1, ValidationResult.new()))
	assert_null(_restore(&"necromancer", 31, [], {}, 1, ValidationResult.new()))
	for known: Array in [["warrior_whirl"], ["archer_barbed_trap"], [3]]:
		assert_null(_restore(&"warrior", 31, [], {}, 1, ValidationResult.new(), &"rank_1", known), str(known))
	var held := _restore(&"warrior", 31, [], {}, 1, diag, &"rank_1", ["warrior_maelstrom"])
	assert_eq(held.known_capstones(), ["warrior_maelstrom"] as Array[String])


func test_spent_for_sums_the_tree_and_ignores_everything_else() -> void:
	var tree := V101SkillCatalog.for_class(&"warrior")
	assert_eq(SkillPointLedger.spent_for(tree, {}), 0)
	assert_eq(SkillPointLedger.spent_for(tree,
		{"warrior_war_cry": 5, "warrior_whirl": 2, "warrior_maelstrom": 1}), 9 + 2 + 3)
	assert_eq(SkillPointLedger.spent_for(tree,
		{"archer_volley": 5, "warrior_nope": 1, "warrior_war_cry": 6, "warrior_whirl": 0}), 0)
	assert_eq(SkillPointLedger.spent_for([] as Array[SkillNodeDef], {"warrior_war_cry": 1}), 0)
