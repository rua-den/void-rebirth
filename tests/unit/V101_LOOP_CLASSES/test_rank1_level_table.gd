extends GutTest
## W3-02 (V101-D49): Rank I shares the XP curve with a level cap of 80; Base is unchanged.


func test_rank_1_extends_the_curve_to_level_80() -> void:
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), &"rank_1")
	assert_eq(table.max_level, 80)
	assert_true(table.validate().is_valid(), table.validate().summary())
	assert_eq(table.exp_to_next(30), 115500)
	assert_eq(table.exp_to_next(79), 688800)
	assert_eq(table.exp_to_next(80), -1)


func test_base_copy_and_source_table_stay_capped_at_30() -> void:
	var source := ExpFixtureData.w1_table()
	var base := ExpFixtureData.for_rank(source, &"base")
	var rank_1 := ExpFixtureData.for_rank(source, &"rank_1")
	assert_eq(base.max_level, 30)
	assert_eq(base.exp_to_next(29), source.exp_to_next(29))
	assert_eq(base.exp_to_next(30), -1)
	assert_eq(rank_1.exp_to_next(29), source.exp_to_next(29))
	assert_eq(source.max_level, 30)
	assert_eq(ExpFixtureData.w1_table().max_level, 30)
	assert_eq(ExpFixtureData.table().max_level, 30)
	assert_eq(ExpFixtureData.for_rank(rank_1, &"base").max_level, 30)


func test_copy_keeps_label_and_awards_and_is_detached() -> void:
	for area_id: StringName in [&"area_01", &"area_02", &"area_03", &"area_04", &"area_05", &"area_06", &"area_07", &"area_08"]:
		var source := ExpFixtureData.area_table(area_id)
		var copy := ExpFixtureData.for_rank(source, &"rank_1")
		assert_eq(copy.label, source.label, String(area_id))
		assert_eq(copy.base_exp, source.base_exp)
		assert_eq(copy.boss_exp, source.boss_exp)
		assert_eq(copy.exp_scale_pct_per_wave, source.exp_scale_pct_per_wave)
		var awards := source.base_exp.duplicate()
		var bosses := source.boss_exp.duplicate()
		copy.base_exp.clear()
		copy.boss_exp.clear()
		assert_eq(source.base_exp, awards)
		assert_eq(source.boss_exp, bosses)


func test_unknown_rank_missing_table_and_unbuilt_area_are_null() -> void:
	for rank_id: StringName in [&"", &"rank_4", &"warrior"]:
		assert_null(ExpFixtureData.for_rank(ExpFixtureData.w1_table(), rank_id))
	assert_null(ExpFixtureData.for_rank(null, &"rank_1"))
	assert_null(ExpFixtureData.area_table(&"area_09"))
