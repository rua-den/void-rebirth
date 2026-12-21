extends GutTest
## P0-WP01: Base growth +8 HP, +1 PATK, +1 MATK per level; Lv.1 is the W2 baseline exactly.


func _calc(profile: ClassStatProfile, level: int) -> StatBlock:
	var diag := ValidationResult.new()
	var rows: Array[TypedStatContribution] = []
	var out := StatCalculator.calculate_v101(profile, level, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func test_level_one_equals_the_w2_baseline() -> void:
	var baseline := V101W1BattleContent.base_profile()
	var grown := baseline.with_growth(V1Roster.base_growth())
	var a := _calc(baseline, 1)
	var b := _calc(grown, 1)
	for id: StringName in StatRegistry.INTEGER_IDS:
		assert_eq(b.get_integer(id), a.get_integer(id), String(id))
	assert_eq(b.move_speed, a.move_speed)


func test_each_level_adds_the_base_row() -> void:
	var baseline := V101W1BattleContent.base_profile()
	var grown := baseline.with_growth(V1Roster.base_growth())
	var lv1 := _calc(grown, 1)
	for level: int in [2, 10, 30, 80]:
		var out := _calc(grown, level)
		var steps := level - 1
		assert_eq(out.max_hp, lv1.max_hp + 8 * steps)
		assert_eq(out.physical_atk, lv1.physical_atk + steps)
		assert_eq(out.magic_atk, lv1.magic_atk + steps)
		assert_eq(out.physical_def, lv1.physical_def)
		assert_eq(out.magic_def, lv1.magic_def)
		assert_eq(out.attack_speed, lv1.attack_speed)


func test_growth_is_detached_and_base_profile_unchanged() -> void:
	var baseline := V101W1BattleContent.base_profile()
	var grown := baseline.with_growth(V1Roster.base_growth())
	assert_eq(baseline.growth.max_hp, 0, "The W2 base profile keeps zero growth.")
	grown.growth.max_hp = 999
	assert_eq(V1Roster.base_growth().max_hp, 8)
