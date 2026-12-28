extends "res://tests/unit/V101_LOOP_WARRIOR/warrior_case.gd"
## W3-09: the authored rows equal SKILLS_AND_WEAPONS 5.2, and the numbers they lead to.

const LIVE: Array[StringName] = [&"warrior_war_cry", &"warrior_iron_skin", &"warrior_whirl",
	&"warrior_rending_slash", &"warrior_earthsplitter", &"warrior_seismic_ring", &"warrior_rampage",
	&"warrior_bloodlust", &"warrior_tremor"]


func test_exact_live_skills_have_a_definition() -> void:
	var ids: Array = V101SkillCombatCatalog.DEFINITIONS.keys().filter(func(id: StringName) -> bool:
		return V101SkillCatalog.find(id).class_id == &"warrior")
	ids.sort()
	var expected := LIVE.duplicate()
	expected.sort()
	assert_eq(ids, Array(expected))
	for node: SkillNodeDef in V101SkillCatalog.for_class(&"warrior"):
		assert_eq(ClassSkillCompiler.has_live_definition(node.skill_id), LIVE.has(node.skill_id),
			String(node.skill_id))
	var live := [
		&"archer_volley", &"archer_piercing_shot", &"archer_heavy_bolt", &"archer_quick_draw",
		&"archer_reload_drills", &"archer_trap", &"archer_rain_of_arrows", &"archer_scatter_bolts", &"archer_eagle_eye",
		&"wizard_arcane_barrage", &"wizard_fireball", &"wizard_glyph_of_binding", &"wizard_mana_flow", &"wizard_studious", &"wizard_attunement",
		&"wizard_arcane_nova", &"wizard_frost_nova", &"wizard_tome_storm",
		&"assassin_crescent_flurry", &"assassin_fan_of_knives", &"assassin_duelists_pace",
		&"assassin_death_lotus", &"assassin_backstab", &"assassin_reapers_edge",
		&"assassin_shadowstep", &"assassin_mark_for_death", &"assassin_blade_dance"]
	for class_id: StringName in [&"archer", &"wizard", &"assassin"]:
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			assert_eq(ClassSkillCompiler.has_live_definition(node.skill_id), live.has(node.skill_id), String(node.skill_id))
	assert_false(ClassSkillCompiler.has_live_definition(&"nothing"))


func test_rows_match_the_authored_table() -> void:
	# [coefficients, impacts, end, max targets, statuses as [id, magnitude, duration]]
	var table: Dictionary = {
		&"warrior_whirl": [[7000, 7700, 8400, 9100, 9800], [10, 20, 30], 42, 8, []],
		&"warrior_rending_slash": [[16000, 17500, 19000, 20500, 22000], [14], 34, 6,
			[[StatusDef.ARMOR_BREAK, 1500, 300]]],
		&"warrior_earthsplitter": [[18000, 19500, 21000, 22500, 24000], [18], 40, 6,
			[[StatusDef.STUN, 0, 30]]],
		&"warrior_seismic_ring": [[22000, 24000, 26000, 28000, 30000], [24], 48, 10,
			[[StatusDef.SLOW, 3000, 120]]],
	}
	for id: StringName in table:
		var row := V101SkillCombatCatalog.definition(id)
		var statuses: Array = row["statuses"].map(func(status: Dictionary) -> Array:
			return [status["id"], status["magnitude_bps"], status["duration_ticks"]])
		assert_eq([row["coefficient_bps"], row["impacts"], row["end_tick"], row["max_targets"], statuses],
			table[id], String(id))
		assert_true(row["center_source"], String(id))
	var shapes: Dictionary = {
		&"warrior_whirl": {"kind": ImpactShape.Kind.CIRCLE, "radius": 90.0},
		&"warrior_rending_slash": {"kind": ImpactShape.Kind.CONE, "range_units": 70.0, "angle_degrees": 90.0},
		&"warrior_earthsplitter": {"kind": ImpactShape.Kind.LINE, "range_units": 160.0, "width": 30.0},
		&"warrior_seismic_ring": {"kind": ImpactShape.Kind.RING, "inner_radius": 40.0, "radius": 110.0},
	}
	for id: StringName in shapes:
		assert_eq(V101SkillCombatCatalog.definition(id)["shape"], shapes[id], String(id))


func test_war_cry_and_iron_skin_data() -> void:
	var cry := V101SkillCombatCatalog.definition(&"warrior_war_cry")
	assert_eq([cry["delivery"], cry["impacts"], cry["end_tick"]], [&"self", [4], 16])
	assert_eq(cry["statuses"], [{"id": StatusDef.HASTE,
		"magnitude_bps": [1200, 1400, 1600, 1800, 2000], "duration_ticks": 480}])
	assert_false(cry.has("coefficient_bps"), "A self-cast deals no damage.")
	assert_eq(V101SkillCombatCatalog.definition(&"warrior_iron_skin")["values"], [400, 500, 600, 700, 800])


func test_rows_never_repeat_cost_or_cooldown() -> void:
	for id: StringName in V101SkillCombatCatalog.DEFINITIONS:
		for key: String in ["resource_id", "resource_cost", "cost", "cooldown_ticks", "cooldown"]:
			assert_false(V101SkillCombatCatalog.definition(id).has(key), "%s %s" % [id, key])


func test_definitions_are_detached_copies() -> void:
	var row := V101SkillCombatCatalog.definition(&"warrior_whirl")
	row["coefficient_bps"][0] = 1
	row["shape"]["radius"] = 1.0
	assert_eq(V101SkillCombatCatalog.definition(&"warrior_whirl")["coefficient_bps"][0], 7000)
	assert_eq(V101SkillCombatCatalog.definition(&"warrior_whirl")["shape"]["radius"], 90.0)
	assert_eq(V101SkillCombatCatalog.definition(&"nothing"), {})


func test_the_attack_premise_of_the_damage_oracles() -> void:
	assert_eq(_warrior_stats(31).physical_atk, 132)
	assert_eq(DamageFormula.compute(132, 2, 16000), 209, "Rending Slash R1")
	assert_eq(DamageFormula.pre_defense(132, 8050), 106, "Whirl R1 with a Sword")


func test_armor_break_lowers_pdef_20_to_17() -> void:
	var slash := ClassSkillCompiler.compile(&"warrior", &"warrior_rending_slash", 1, &"sword").action
	var statuses := ActorStatuses.new()
	statuses.merge(slash.statuses[0], slash.statuses[0].magnitude_bps, 0)
	var rows: Array[TypedStatContribution] = [TypedStatContribution.create(&"fixture",
		StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 20 - _warrior_stats(31).physical_def)]
	assert_eq(_warrior_stats(31, rows).physical_def, 20)
	rows.append_array(statuses.stat_rows())
	assert_eq(_warrior_stats(31, rows).physical_def, 17)


func test_iron_skin_rank_5_at_level_80() -> void:
	var plain := _warrior_stats(80)
	assert_eq([plain.physical_def, plain.magic_def], [52, 26])
	var skin := ClassSkillCompiler.compile(&"warrior", &"warrior_iron_skin", 5, &"sword")
	var raised := _warrior_stats(80, skin.rows)
	assert_eq([raised.physical_def, raised.magic_def], [56, 28])
	assert_eq([raised.max_hp, raised.physical_atk], [plain.max_hp, plain.physical_atk])
