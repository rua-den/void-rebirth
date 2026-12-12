extends GutTest
## F02-AC03/AC04: final-stat entry point with D08 fixture data (fixture-v1-delegated, not balance).

const NO_CONTRIBUTIONS: Array[StatContribution] = []


func _calc(id: StringName, level: int, items: Array[StatContribution] = NO_CONTRIBUTIONS) -> StatBlock:
	var diag := ValidationResult.new()
	var stats: StatBlock = StatCalculator.calculate(FixtureStatTables.profile(id), level, items, diag)
	assert_true(diag.is_valid(), diag.summary())
	return stats


func _item(id: StringName, flat: StatBlock, pct: StatBlock) -> StatContribution:
	return StatContribution.create(id, flat, pct)


func test_fixture_tables_are_labelled_and_valid() -> void:
	assert_eq(FixtureStatTables.FIXTURE_LABEL, &"fixture-v1-delegated-2026-12-13")
	assert_eq(FixtureStatTables.profile_ids().size(), 6)
	for id: StringName in FixtureStatTables.profile_ids():
		var profile: ClassStatProfile = FixtureStatTables.profile(id)
		assert_eq(profile.fixture_label, FixtureStatTables.FIXTURE_LABEL)
		assert_true(profile.validate().is_valid(), String(id))
	assert_null(FixtureStatTables.profile(&"nope"))


func test_class_base_and_growth_exact_values() -> void:
	var w1: StatBlock = _calc(&"warrior", 1)
	assert_true(w1.equals(StatBlock.create(220, 18, 2)), "Warrior L1")
	assert_true(_calc(&"warrior", 5).equals(StatBlock.create(300, 30, 2)), "Warrior L5")
	assert_true(_calc(&"warrior", 30).equals(StatBlock.create(800, 105, 2)), "Warrior L30")
	assert_true(_calc(&"mage", 1).equals(StatBlock.create(180, 34, 1)), "Mage L1")
	assert_true(_calc(&"mage", 10).equals(StatBlock.create(315, 79, 1)), "Mage L10")


func test_flat_then_additive_percent_with_floor() -> void:
	var blade: StatContribution = _item(&"rusted_blade", StatBlock.create(0, 5, 0), StatBlock.new())
	var hide: StatContribution = _item(&"patched_hide", StatBlock.create(30, 0, 1), StatBlock.new())
	var charm: StatContribution = _item(&"bone_charm", StatBlock.new(), StatBlock.create(5, 0, 0))
	var items: Array[StatContribution] = [blade, hide, charm]
	# hp (220+30)*105/100 = 262 (262.5 floored); attack 18+5; defense 2+1.
	assert_true(_calc(&"warrior", 1, items).equals(StatBlock.create(262, 23, 3)))
	var edge: StatContribution = _item(&"warden_edge", StatBlock.create(0, 22, 0), StatBlock.create(0, 10, 0))
	var edge_only: Array[StatContribution] = [edge]
	assert_eq(_calc(&"warrior", 1, edge_only).attack, 44, "(18+22)*110/100")
	var a: StatContribution = _item(&"a", StatBlock.new(), StatBlock.create(0, 12, 0))
	var b: StatContribution = _item(&"b", StatBlock.new(), StatBlock.create(0, 8, 0))
	var two_pct: Array[StatContribution] = [a, b]
	assert_eq(_calc(&"mage", 1, two_pct).attack, 40, "percent is additive: 34*120/100 = 40.8 floored")


func test_contribution_order_does_not_change_result() -> void:
	var one: StatContribution = _item(&"one", StatBlock.create(7, 3, 0), StatBlock.create(5, 5, 0))
	var two: StatContribution = _item(&"two", StatBlock.create(11, 0, 2), StatBlock.create(3, 0, 0))
	var forward: Array[StatContribution] = [one, two]
	var backward: Array[StatContribution] = [two, one]
	assert_true(_calc(&"warrior", 3, forward).equals(_calc(&"warrior", 3, backward)))


func test_clamps_apply_to_final_values() -> void:
	var diag := ValidationResult.new()
	var zero_profile: ClassStatProfile = ClassStatProfile.create(
		&"floor_case", &"test", StatBlock.create(1, 0, 0), StatBlock.new()
	)
	var stats: StatBlock = StatCalculator.calculate(zero_profile, 1, NO_CONTRIBUTIONS, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_true(stats.equals(StatBlock.create(1, 1, 0)), "attack clamps to 1, defense may be 0")


func test_invalid_inputs_rejected_with_diagnostics() -> void:
	var profile: ClassStatProfile = FixtureStatTables.profile(&"warrior")
	var diag := ValidationResult.new()
	assert_null(StatCalculator.calculate(profile, 0, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "level"))
	diag = ValidationResult.new()
	var negative: Array[StatContribution] = [
		_item(&"bad", StatBlock.create(-1, 0, 0), StatBlock.create(0, -5, 0))
	]
	assert_null(StatCalculator.calculate(profile, 1, negative, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NEGATIVE, "contributions[0].flat.max_hp"))
	assert_true(diag.has_issue(ValidationResult.CODE_NEGATIVE, "contributions[0].pct.attack"))
	diag = ValidationResult.new()
	assert_null(StatCalculator.calculate(null, 1, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_code(ValidationResult.CODE_NULL_VALUE))
	diag = ValidationResult.new()
	var with_null: Array[StatContribution] = [null]
	assert_null(StatCalculator.calculate(profile, 1, with_null, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_NULL_VALUE, "contributions[0]"))
	diag = ValidationResult.new()
	var broken: ClassStatProfile = ClassStatProfile.create(&"", &"t", StatBlock.create(0, 1, 0), StatBlock.new())
	assert_null(StatCalculator.calculate(broken, 1, NO_CONTRIBUTIONS, diag))
	assert_true(diag.has_issue(ValidationResult.CODE_EMPTY_ID, "profile_id"))
	assert_true(diag.has_issue(ValidationResult.CODE_NOT_POSITIVE, "base.max_hp"))


func test_enemy_wave_scaling_exact_values() -> void:
	var hp_rate: int = FixtureStatTables.ENEMY_HP_PCT_PER_WAVE
	var atk_rate: int = FixtureStatTables.ENEMY_ATTACK_PCT_PER_WAVE
	var cases: Array[Dictionary] = [
		{"id": &"grunt", "wave": 1, "want": StatBlock.create(40, 8, 0)},
		{"id": &"grunt", "wave": 10, "want": StatBlock.create(54, 10, 0)},
		{"id": &"grunt", "wave": 20, "want": StatBlock.create(70, 12, 0)},
		{"id": &"swarmer", "wave": 4, "want": StatBlock.create(22, 5, 0)},
		{"id": &"brute", "wave": 29, "want": StatBlock.create(296, 36, 2)},
	]
	for case: Dictionary in cases:
		var base: StatBlock = FixtureStatTables.profile(case["id"]).base
		var diag := ValidationResult.new()
		var scaled: StatBlock = StatCalculator.scale_for_wave(base, case["wave"], hp_rate, atk_rate, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_true(scaled.equals(case["want"]), "%s wave %d" % [case["id"], case["wave"]])
	var bad := ValidationResult.new()
	assert_null(StatCalculator.scale_for_wave(FixtureStatTables.profile(&"grunt").base, 0, 4, 3, bad))
	assert_true(bad.has_issue(ValidationResult.CODE_OUT_OF_RANGE, "wave"))


func test_inputs_are_copied_not_aliased() -> void:
	var item: StatContribution = _item(&"x", StatBlock.create(10, 0, 0), StatBlock.new())
	var items: Array[StatContribution] = [item]
	var diag := ValidationResult.new()
	var state: ActorCombatState = ActorCombatState.create(
		ActorRef.create(1, 1), FixtureStatTables.profile(&"warrior"), 1, items, diag
	)
	item.flat.max_hp = 9999
	items.clear()
	assert_eq(state.max_hp(), 230)
	var out: StatBlock = state.final_stats()
	out.max_hp = 1
	assert_eq(state.max_hp(), 230, "final_stats returns a copy")
