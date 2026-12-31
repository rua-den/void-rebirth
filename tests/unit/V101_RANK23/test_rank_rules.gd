extends GutTest
## V101-D88/D89/D90/D96/D97: one rank table, the flat XP curve and the skill-point curve.


func test_the_table_has_the_four_d89_rows() -> void:
	var rows: Array = []
	for id: StringName in RankRules.IDS:
		rows.append([id, RankRules.order(id), RankRules.promote_level(id), RankRules.cap(id),
			RankRules.points_per_level(id), RankRules.class_slots(id), RankRules.top_gear_tier(id)])
	assert_eq(rows, [[&"base", 0, 1, 30, 5, 0, 1], [&"rank_1", 1, 30, 80, 7, 2, 3],
		[&"rank_2", 2, 80, 150, 10, 3, 4], [&"rank_3", 3, 150, 200, 10, 4, 5]])
	assert_eq([RankRules.order(&"mage"), RankRules.cap(&"mage"), RankRules.next(&"rank_3")], [-1, 0, &""])
	assert_eq(RankRules.next(&"base"), &"rank_1")


func test_allowed_means_the_required_order_is_not_above_the_characters() -> void:
	assert_true(RankRules.allows(&"rank_2", &"rank_1"))
	assert_true(RankRules.allows(&"rank_1", &"rank_1"))
	assert_false(RankRules.allows(&"rank_1", &"rank_2"))
	assert_false(RankRules.allows(&"rank_2", &"mage"))
	assert_false(RankRules.allows(&"mage", &"base"))


func test_attribute_entitlement_at_every_boundary() -> void:
	var cases := [[1, &"base", 0], [30, &"base", 145], [30, &"rank_1", 145], [80, &"rank_1", 495],
		[80, &"rank_2", 495], [81, &"rank_2", 505], [150, &"rank_2", 1195], [150, &"rank_3", 1195],
		[200, &"rank_3", 1695]]
	for case: Array in cases:
		assert_eq(AttributeAllocation.earned_for(case[0], case[1]), case[2], str(case))
	for bad: Array in [[31, &"base"], [81, &"rank_1"], [79, &"rank_2"], [151, &"rank_2"],
			[149, &"rank_3"], [201, &"rank_3"], [80, &"mage"]]:
		assert_eq(AttributeAllocation.earned_for(bad[0], bad[1]), -1, str(bad))
	assert_eq(AttributeAllocation.MAX_EARNED, 1695)


func test_the_curve_is_unchanged_to_79_and_flat_to_199() -> void:
	var points := ExpFixtureData.for_rank(ExpFixtureData.table(), &"rank_3")
	assert_eq([points.max_level, points.exp_to_next(1), points.exp_to_next(78)], [200, 24, 6723])
	for level: int in [79, 80, 149, 199]:
		assert_eq(points.exp_to_next(level), 6888, str(level))
	assert_eq(points.exp_to_next(200), -1)
	var total := 0
	for level: int in range(80, 150):
		total += points.exp_to_next(level)
	assert_eq(total, 482160)
	var x100 := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_2")
	assert_eq([x100.max_level, x100.exp_to_next(80), x100.exp_to_next(149)], [150, 688800, 688800])
	assert_true(x100.validate().is_valid())
	assert_true(points.validate().is_valid())


func test_skill_points_follow_d96() -> void:
	var areas: Array = SkillPointLedger.BONUS_AREA_IDS.duplicate()
	var cases := [[30, &"rank_1", 0], [80, &"rank_1", 50], [80, &"rank_2", 50], [81, &"rank_2", 50],
		[82, &"rank_2", 51], [150, &"rank_2", 85], [150, &"rank_3", 85], [200, &"rank_3", 85]]
	for case: Array in cases:
		assert_eq(SkillPointLedger.earned_for(case[0], case[1], []), case[2], str(case))
		assert_eq(SkillPointLedger.earned_for(case[0], case[1], areas), case[2] + 5, str(case))


func test_class_slots_follow_the_rank() -> void:
	var ids: Array[StringName] = [&"a", &"b", &"c", &"d", &"e"]
	var cases := {&"base": 0, &"rank_1": 2, &"rank_2": 3, &"rank_3": 4}
	for rank: StringName in cases:
		var slots: int = cases[rank]
		assert_eq(SkillLoadoutRules.slot_count(rank), slots)
		if slots > 0:
			assert_not_null(ClassActionState.create(rank, ids.slice(0, slots), &"rage", 100, 0, 0, 60), rank)
		assert_null(ClassActionState.create(rank, ids.slice(0, slots + 1), &"rage", 100, 0, 0, 60), rank)
	assert_null(ClassActionState.create(&"base", [], &"rage", 100, 0, 0, 60))


func test_mastery_stays_capped_at_80_above_level_80() -> void:
	var bank := V101WeaponMasteryRules.threshold_x100(80) * 2
	for case: Array in [[150, &"rank_2"], [200, &"rank_3"]]:
		assert_eq(V101WeaponMasteryRules.effective_level(bank, case[0], case[1]), 80)
		var diag := ValidationResult.new()
		var scope := V101WeaponMasteryRules.Scope.create(&"char_1", 1, case[1], case[0], &"sword")
		var passives := V101WeaponMasteryRules.equipped_passives(scope, {&"saber": bank}, &"saber", diag)
		assert_true(diag.is_valid())
		# Saber eligibility above Rank I arrives with the item data (slice 1B).
		assert_not_null(passives)
