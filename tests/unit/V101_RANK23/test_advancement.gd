extends GutTest
## V101-D91..D95: each gate requirement one short, and the Rank II/III transaction.

const HERO: StringName = &"char_1"
const REVISION: int = 7
const LEVEL_X100: int = 688800


func _row(rank: String, level: int) -> Dictionary:
	return {"rank_id": rank, "level": level, "rift": {"best_floor": 20},
		"world_progress": {"areas": {"area_08": {"next_wave": 30, "cleared": true, "boss_clears": 10}}}}


func _facts(rank: String, level: int) -> AdvancementGate.Facts:
	return AdvancementGate.capture(HERO, REVISION, _row(rank, level), GearScore.G3)


func test_facts_come_from_the_saved_row() -> void:
	var facts := _facts("rank_1", 80)
	assert_eq([facts.rank_id, facts.level, facts.class_fragments, facts.rift_best_floor, facts.gear_score],
		[&"rank_1", 80, 10, 20, GearScore.G3])
	assert_eq(facts.cleared_area_ids, [&"area_08"] as Array[StringName])
	var empty := AdvancementGate.capture(HERO, REVISION, {}, 0)
	assert_eq([empty.class_fragments, empty.rift_best_floor, empty.cleared_area_ids.size()], [0, 0, 0])


func test_rank_two_refuses_each_requirement_one_short() -> void:
	var facts := _facts("rank_1", 80)
	facts.class_fragments = 3
	facts.gear_score = GearScore.G2
	facts.rift_best_floor = 0
	assert_eq(AdvancementGate.missing(&"rank_2", facts), [] as Array[StringName])
	var short := {
		AdvancementGate.MISSING_LEVEL: func(f: AdvancementGate.Facts) -> void: f.level = 79,
		AdvancementGate.MISSING_AREA_CLEAR: func(f: AdvancementGate.Facts) -> void: f.cleared_area_ids = [],
		AdvancementGate.MISSING_FRAGMENTS: func(f: AdvancementGate.Facts) -> void: f.class_fragments = 2,
		AdvancementGate.MISSING_GEAR_SCORE: func(f: AdvancementGate.Facts) -> void: f.gear_score = GearScore.G2 - 1,
		AdvancementGate.MISSING_RANK: func(f: AdvancementGate.Facts) -> void: f.rank_id = &"base",
	}
	for code: StringName in short:
		var bad := _facts("rank_1", 80)
		bad.class_fragments = 3
		bad.gear_score = GearScore.G2
		short[code].call(bad)
		assert_eq(AdvancementGate.missing(&"rank_2", bad), [code] as Array[StringName], code)


func test_rank_three_refuses_each_requirement_one_short() -> void:
	assert_eq(AdvancementGate.missing(&"rank_3", _facts("rank_2", 150)), [] as Array[StringName])
	var short := {
		AdvancementGate.MISSING_LEVEL: func(f: AdvancementGate.Facts) -> void: f.level = 149,
		AdvancementGate.MISSING_RIFT_FLOOR: func(f: AdvancementGate.Facts) -> void: f.rift_best_floor = 19,
		AdvancementGate.MISSING_FRAGMENTS: func(f: AdvancementGate.Facts) -> void: f.class_fragments = 9,
		AdvancementGate.MISSING_GEAR_SCORE: func(f: AdvancementGate.Facts) -> void: f.gear_score = GearScore.G3 - 1,
		AdvancementGate.MISSING_RANK: func(f: AdvancementGate.Facts) -> void: f.rank_id = &"rank_1",
	}
	for code: StringName in short:
		var bad := _facts("rank_2", 150)
		short[code].call(bad)
		assert_eq(AdvancementGate.missing(&"rank_3", bad), [code] as Array[StringName], code)


func _character(rank: StringName, level: int, reserve: int,
		diag: ValidationResult) -> V101FirstAdvancement.CharacterInput:
	var earned := AttributeAllocation.earned_for(level, rank)
	var allocation := AttributeAllocation.restore(level, rank, earned,
		{&"str": earned - 5, &"agi": 0, &"vit": 0, &"int": 0}, 5, diag)
	var record := ProgressionRecord.new()
	record.level = level
	return V101FirstAdvancement.capture_character(HERO, REVISION, &"warrior", rank, record,
		allocation, reserve, diag)


func _table(rank: StringName) -> LevelingTable:
	return ExpFixtureData.for_rank(ExpFixtureData.w1_table(), rank)


func _advance(rank: StringName, level: int, reserve: int) -> V101FirstAdvancement.Plan:
	var diag := ValidationResult.new()
	var plan := V101FirstAdvancement.stage_rank_up(_character(rank, level, reserve, diag),
		_facts(String(rank), level), _table(RankRules.next(rank)), diag)
	assert_true(diag.is_valid(), diag.summary())
	return plan


func test_reserve_release_at_zero_one_and_over_five_levels() -> void:
	# [reserve, new level, released, exp carried]
	var cases := [[0, 80, 0, 0], [LEVEL_X100, 81, LEVEL_X100, 0],
		[LEVEL_X100 * 3 + 1, 83, LEVEL_X100 * 3 + 1, 1],
		[LEVEL_X100 * 7, 85, LEVEL_X100 * 5, 0]]
	for case: Array in cases:
		var plan := _advance(&"rank_1", 80, case[0])
		assert_eq([plan.rank_id, plan.class_id, plan.progression().level, plan.reserve_released_x100,
			plan.progression().exp_points], [&"rank_2", &"warrior", case[1], case[2], case[3]], str(case))
		assert_eq(plan.reserve_remaining_x100, case[0] - case[2])
		assert_eq(plan.levels_from_reserve, case[1] - 80)
		assert_eq(plan.refunded_points, 490)
		var ledger := plan.allocation()
		assert_eq([ledger.earned(), ledger.unspent()], [495 + (case[1] - 80) * 10, 495 + (case[1] - 80) * 10])


func test_rank_three_keeps_the_profession_and_refunds() -> void:
	var plan := _advance(&"rank_2", 150, LEVEL_X100 * 9)
	assert_eq([plan.rank_id, plan.class_id, plan.career_family_id, plan.progression().level,
		plan.allocation().unspent(), plan.reserve_remaining_x100],
		[&"rank_3", &"warrior", &"sword", 155, 1245, LEVEL_X100 * 4])


func test_a_refused_promotion_stages_nothing() -> void:
	var cases := {
		"gate": func(_i: Variant, f: AdvancementGate.Facts) -> void: f.class_fragments = 2,
		"other_hero": func(_i: Variant, f: AdvancementGate.Facts) -> void: f.character_id = &"char_2",
		"future_save": func(_i: Variant, f: AdvancementGate.Facts) -> void: f.durable_revision = REVISION + 1,
		"stale_level": func(_i: Variant, f: AdvancementGate.Facts) -> void: f.level = 81,
	}
	for name: String in cases:
		var diag := ValidationResult.new()
		var input := _character(&"rank_1", 80, 100, diag)
		var facts := _facts("rank_1", 80)
		cases[name].call(input, facts)
		assert_null(V101FirstAdvancement.stage_rank_up(input, facts, _table(&"rank_2"), diag), name)
		assert_false(diag.is_valid(), name)
	for bad: Array in [[&"rank_1", 79, &"rank_2"], [&"rank_1", 80, &"rank_1"], [&"rank_3", 200, &"rank_3"]]:
		var diag := ValidationResult.new()
		assert_null(V101FirstAdvancement.stage_rank_up(_character(bad[0], bad[1], 0, diag),
			_facts(String(bad[0]), bad[1]), _table(bad[2]), diag), str(bad))
