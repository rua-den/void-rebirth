extends GutTest
## W3-02 (V101-D48): Base growth through Lv.30, class growth from Lv.31, half points on even levels.

const NONE: Array[TypedStatContribution] = []
# [max_hp, physical_atk, magic_atk, physical_def, magic_def], growth only (SKILLS_AND_WEAPONS 6).
const LV80: Dictionary = {
	&"warrior": [1152, 279, 109, 52, 26],
	&"archer": [952, 279, 159, 27, 26],
	&"wizard": [902, 179, 309, 27, 51],
	&"brawler": [1252, 229, 109, 52, 51],
	&"assassin": [952, 279, 159, 27, 26],
}


func _calc(profile: ClassStatProfile, level: int) -> StatBlock:
	var diag := ValidationResult.new()
	var out := StatCalculator.calculate_v101(profile, level, NONE, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func _five(stats: StatBlock) -> Array:
	return [stats.max_hp, stats.physical_atk, stats.magic_atk, stats.physical_def, stats.magic_def]


func _base() -> ClassStatProfile:
	return V101W1BattleContent.w2_base_profile()


func test_warrior_oracles_at_the_promotion_boundary() -> void:
	var warrior := V101ClassCatalog.profile(&"warrior")
	assert_eq(_five(_calc(warrior, 30)), [452, 129, 109, 2, 1])
	assert_eq(_five(_calc(warrior, 31)), [466, 132, 109, 3, 1])
	assert_eq(_five(_calc(warrior, 32)), [480, 135, 109, 4, 2])


func test_every_class_reaches_its_level_80_totals() -> void:
	for class_id: StringName in LV80:
		assert_eq(_five(_calc(V101ClassCatalog.profile(class_id), 80)), LV80[class_id], String(class_id))


func test_levels_1_to_30_equal_base_for_every_class() -> void:
	var base := _base()
	for class_id: StringName in V101ClassCatalog.class_ids():
		var profile := V101ClassCatalog.profile(class_id)
		for level: int in range(1, 31):
			assert_true(_calc(profile, level).equals(_calc(base, level)), "%s Lv.%d" % [class_id, level])


func test_half_points_land_on_even_levels_and_speeds_do_not_grow() -> void:
	var warrior := V101ClassCatalog.profile(&"warrior")
	var expected: Dictionary = {31: 1, 32: 2, 33: 2, 34: 3, 79: 25, 80: 26}
	for level: int in expected:
		assert_eq(_calc(warrior, level).magic_def, expected[level], "Lv.%d" % level)
	var low := _calc(warrior, 1)
	var high := _calc(warrior, 80)
	assert_eq(high.attack_speed, low.attack_speed)
	assert_eq(high.cast_speed, low.cast_speed)
	assert_eq(high.projectile_speed, low.projectile_speed)
	assert_eq(high.cooldown_reduction, low.cooldown_reduction)
	assert_eq(high.move_speed, low.move_speed)


func test_unpromoted_profiles_keep_the_base_row_above_30() -> void:
	var base := _base()
	assert_null(base.promoted_growth_x2)
	assert_eq(base.promoted_from_level, 0)
	assert_eq(_five(_calc(base, 80)), [220 + 8 * 79, 100 + 79, 80 + 79, 2, 1])


func test_copies_keep_promotion_and_stay_detached() -> void:
	var warrior := V101ClassCatalog.profile(&"warrior")
	var copy := warrior.duplicate_profile()
	var regrown := warrior.with_growth(V1Roster.base_growth())
	for other: ClassStatProfile in [copy, regrown]:
		assert_eq(other.promoted_from_level, 31)
		assert_eq(_five(_calc(other, 80)), LV80[&"warrior"])
		other.promoted_growth_x2.max_hp = 0
	assert_eq(warrior.promoted_growth_x2.max_hp, 28)


func test_level_up_of_a_live_combat_state_uses_class_growth() -> void:
	var diag := ValidationResult.new()
	var state := ActorCombatState.create_v101(ActorRef.create(1, 1),
		V101ClassCatalog.profile(&"warrior"), 30, NONE, diag)
	assert_not_null(state, diag.summary())
	if state == null:
		return
	state.change_stat_inputs_v101(31, NONE)
	assert_eq(state.level(), 31)
	assert_eq(state.max_hp(), 466)


func test_legacy_entry_point_applies_the_same_growth() -> void:
	var diag := ValidationResult.new()
	var rows: Array[StatContribution] = []
	var out := StatCalculator.calculate(V101ClassCatalog.profile(&"warrior"), 80, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq([out.max_hp, out.attack, out.defense], [1152, 279, 52])


func test_half_configured_or_invalid_promotion_is_rejected() -> void:
	var missing_block := _base()
	missing_block.promoted_from_level = 31
	var missing_level := _base()
	missing_level.promoted_growth_x2 = StatBlock.create(2, 0, 0)
	var negative := _base().with_promoted_growth(StatBlock.create(2, -1, 0), 31)
	var negative_magic_block := StatBlock.new()
	negative_magic_block.magic_atk = -2
	var moving_block := StatBlock.new()
	moving_block.move_speed = 1.0
	var bad: Array[ClassStatProfile] = [
		missing_block, missing_level, negative,
		_base().with_promoted_growth(negative_magic_block, 31),
		_base().with_promoted_growth(moving_block, 31),
		_base().with_promoted_growth(StatBlock.create(2, 0, 0), 1),
	]
	for index: int in bad.size():
		var diag := ValidationResult.new()
		assert_null(StatCalculator.calculate_v101(bad[index], 40, NONE, diag), "case %d" % index)
		assert_false(diag.is_valid(), "case %d" % index)
