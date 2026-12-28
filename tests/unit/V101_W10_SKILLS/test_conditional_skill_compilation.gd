extends GutTest

const CASES: Dictionary = {
	&"warrior_bloodlust": [&"saber", [100, 125, 150, 175, 200],
		ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED, 1000, 0.0, []],
	&"archer_eagle_eye": [&"bow", [600, 700, 800, 900, 1000],
		ConditionalSkillEffect.Kind.TARGET_MIN_DISTANCE, 0, 150.0, []],
	&"wizard_attunement": [&"rod", [600, 700, 800, 900, 1000],
		ConditionalSkillEffect.Kind.TARGET_ANY_STATUS, 0, 0.0, [StatusDef.SLOW, StatusDef.BURN]],
	&"brawler_predator": [&"claws", [500, 600, 700, 800, 1000],
		ConditionalSkillEffect.Kind.TARGET_MAX_HP, 5000, 0.0, []],
	&"assassin_backstab": [&"dagger", [1000, 1200, 1400, 1600, 2000],
		ConditionalSkillEffect.Kind.TARGET_REAR, 0, 0.0, []],
	&"assassin_reapers_edge": [&"dual_blades", [600, 700, 800, 900, 1000],
		ConditionalSkillEffect.Kind.TARGET_MAX_HP, 3000, 0.0, []],
}


func test_all_ranks_compile_once_with_original_source_and_no_synergy() -> void:
	for id: StringName in CASES:
		var node := V101SkillCatalog.find(id)
		var expected: Array = CASES[id]
		assert_eq([node.row, node.kind, node.min_character_level, node.min_branch_sp],
			[2, SkillNodeDef.PASSIVE, 40, 3], String(id))
		for family: StringName in [&"", expected[0]]:
			for rank: int in range(1, 6):
				var built := ClassSkillCompiler.compile(node.class_id, id, rank, family)
				assert_true(built.accepted, String(id))
				assert_null(built.action)
				assert_eq(built.rows.size(), 0)
				assert_eq(built.conditions.size(), 1)
				if built.conditions.size() != 1:
					continue
				var effect := built.conditions[0]
				assert_eq([effect.source_id, effect.value_bps, effect.kind, effect.threshold_bps,
					effect.distance_units, Array(effect.status_ids)],
					[id, expected[1][rank - 1], expected[2], expected[3], expected[4], expected[5]], String(id))


func test_malformed_conditions_are_rejected_without_a_partial_result() -> void:
	var id := &"wizard_attunement"
	var node := V101SkillCatalog.find(id)
	for change: Array in [["kind", 999], ["kind", "target_any_status"],
			["status_ids", "slow"], ["status_ids", []], ["status_ids", ["slow"]],
			["status_ids", [StatusDef.SLOW, StatusDef.SLOW]], ["status_ids", [&"unknown"]],
			["threshold_bps", 1000], ["distance_units", 1.0]]:
		var row := V101SkillCombatCatalog.definition(id)
		row["condition"][change[0]] = change[1]
		_assert_invalid(node, row)
	var row := V101SkillCombatCatalog.definition(id)
	row["values"][0] = -1
	_assert_invalid(node, row)
	row["values"][0] = 600
	row["stats"] = [[StatRegistry.CAST_SPEED, StatRegistry.FLAT]]
	_assert_invalid(node, row)


func _assert_invalid(node: SkillNodeDef, row: Dictionary) -> void:
	var built := ClassSkillCompiler.compile_definition(node, row, node.class_id, 1, &"")
	assert_eq(built.reason, ClassSkillCompiler.INVALID_DEFINITION, str(row))
	assert_eq(built.conditions.size(), 0)


func test_catalog_and_compiled_status_sets_are_detached() -> void:
	var id := &"wizard_attunement"
	var row := V101SkillCombatCatalog.definition(id)
	row["condition"]["status_ids"].clear()
	var first := ClassSkillCompiler.compile(&"wizard", id, 1, &"wand")
	first.conditions[0].status_ids.clear()
	var later := ClassSkillCompiler.compile(&"wizard", id, 1, &"wand")
	assert_eq(Array(later.conditions[0].status_ids), [StatusDef.SLOW, StatusDef.BURN])
