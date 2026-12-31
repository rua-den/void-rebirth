extends GutTest
## V101 C03 / W1 fixture. Synthetic numbers only; production behavior not wired here.

const EMPTY: Array[TypedStatContribution] = []


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 120.5
	return ClassStatProfile.create(&"fixture_base", &"v101_w1", base, StatBlock.new())


func _row(id: StringName, stat: StringName, kind: StringName, value: int) -> TypedStatContribution:
	return TypedStatContribution.create(id, stat, kind, value)


func _calc(rows: Array[TypedStatContribution] = EMPTY, level: int = 1) -> StatBlock:
	var diag := ValidationResult.new()
	var out := StatCalculator.calculate_v101(_profile(), level, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(out)
	return out


func test_physical_magic_are_independent_and_flat_precedes_percent() -> void:
	var rows: Array[TypedStatContribution] = [
		_row(&"item_1", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20),
		_row(&"passive", StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 1000),
		_row(&"item_2", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 20),
	]
	var out := _calc(rows)
	assert_eq(out.physical_atk, 132)
	assert_eq(out.magic_atk, 100)
	assert_eq(out.physical_def, 32)
	assert_eq(out.magic_def, 15)
	assert_eq(out.attack, out.physical_atk, "Legacy alias is the same storage.")
	rows.reverse()
	assert_true(out.equals(_calc(rows)), "Order-independent contributions.")


func test_speeds_do_not_modify_each_other_and_move_is_world_units() -> void:
	var rows: Array[TypedStatContribution] = [
		_row(&"item_1", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 500),
		_row(&"item_2", StatRegistry.CAST_SPEED, StatRegistry.FLAT, -2000),
		_row(&"item_3", StatRegistry.COOLDOWN_REDUCTION, StatRegistry.FLAT, 2000),
		_row(&"item_4", StatRegistry.MOVE_SPEED, StatRegistry.FLAT, 5),
	]
	var out := _calc(rows)
	assert_eq(out.attack_speed, 10500)
	assert_eq(out.cast_speed, 8000)
	assert_eq(out.cooldown_reduction, 2000)
	assert_eq(out.projectile_speed, 10000)
	assert_eq(out.move_speed, 125.5)


func test_signed_modifiers_clamp_computed_values_not_corrupt_inputs() -> void:
	var rows: Array[TypedStatContribution] = [
		_row(&"a", StatRegistry.MAX_HP, StatRegistry.FLAT, -999),
		_row(&"b", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, -101),
		_row(&"c", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, -9999),
		_row(&"d", StatRegistry.CAST_SPEED, StatRegistry.FLAT, 30000),
		_row(&"e", StatRegistry.COOLDOWN_REDUCTION, StatRegistry.FLAT, 10000),
	]
	var out := _calc(rows)
	assert_eq(out.max_hp, 1)
	assert_eq(out.physical_atk, 0)
	assert_eq(out.attack_speed, 5000)
	assert_eq(out.cast_speed, 20000)
	assert_eq(out.cooldown_reduction, 5000)


func test_reject_unknown_stat_kind_bounds_and_null_row() -> void:
	var cases: Array[TypedStatContribution] = [
		_row(&"a", &"crit_chance", StatRegistry.FLAT, 1),
		_row(&"a", StatRegistry.CAST_SPEED, StatRegistry.PERCENT_BPS, 5),
		_row(&"a", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 1000001),
		_row(&"a", StatRegistry.MAX_HP, StatRegistry.PERCENT_BPS, -10001),
		_row(&"a", StatRegistry.MAX_HP, &"multiply", 1),
		_row(&"", StatRegistry.MAX_HP, StatRegistry.FLAT, 1),
		null,
	]
	for row: TypedStatContribution in cases:
		var rows: Array[TypedStatContribution] = [row]
		var diag := ValidationResult.new()
		assert_null(StatCalculator.calculate_v101(_profile(), 1, rows, diag))
		assert_false(diag.is_valid())


func test_reject_invalid_profile_and_level_without_mutation() -> void:
	var profile := _profile()
	profile.base.attack_speed = 0
	var diag := ValidationResult.new()
	assert_null(StatCalculator.calculate_v101(profile, 1, EMPTY, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "base.attack_speed"))
	diag = ValidationResult.new()
	assert_null(StatCalculator.calculate_v101(_profile(), 201, EMPTY, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "level")) # bound: V101-D89
	profile = _profile()
	profile.base.move_speed = INF
	diag = ValidationResult.new()
	assert_null(StatCalculator.calculate_v101(profile, 1, EMPTY, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NOT_FINITE, "base.move_speed"))


func test_growth_detached_copy_and_legacy_alias() -> void:
	var profile := _profile()
	profile.growth.magic_atk = 3
	profile.growth.move_speed = 0.5
	var diag := ValidationResult.new()
	var out := StatCalculator.calculate_v101(profile, 3, EMPTY, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(out.magic_atk, 86)
	assert_eq(out.move_speed, 121.5)
	var copy := out.duplicate_block()
	assert_true(copy.equals(out))
	copy.physical_atk = 7
	copy.magic_atk = 1
	assert_eq(copy.attack, 7)
	assert_eq(out.attack, 100)
	assert_eq(out.magic_atk, 86)
	assert_eq(profile.base.magic_atk, 80)


func test_removing_passive_removes_exactly_its_contribution() -> void:
	var item := _row(&"item_1", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20)
	var passive := _row(&"fixture_sword_passive", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 5)
	var both: Array[TypedStatContribution] = [item, passive]
	var item_only: Array[TypedStatContribution] = [item]
	assert_eq(_calc(both).physical_atk, 125)
	assert_eq(_calc(item_only).physical_atk, 120)
	assert_eq(_calc().physical_atk, 100)
