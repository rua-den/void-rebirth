extends GutTest
## C02/D12-D16: pilot entitlement, allocation, refund staging and data-only scaling.

func test_base_rank_boundary_and_rank_1_rate() -> void:
	var ledger := AttributeAllocation.new()
	assert_eq(ledger.earned(), 0)
	assert_true(ledger.grant_levels(1, 30, &"base"))
	assert_eq(ledger.earned(), 145)
	assert_false(ledger.grant_levels(1, 30, &"base"), "Replay grants nothing.")
	assert_false(ledger.grant_levels(30, 31, &"base"), "Base cap.")
	assert_true(ledger.grant_levels(30, 31, &"rank_1"))
	assert_eq(ledger.earned(), 152)
	assert_true(ledger.grant_levels(31, 80, &"rank_1"))
	assert_eq(ledger.earned(), 495)
	assert_false(ledger.grant_levels(80, 81, &"rank_1"))
	# V101-D89: the Rank II ledger continues from the same Level 80 entitlement.
	assert_true(ledger.grant_levels(80, 81, &"rank_2"))
	assert_eq(ledger.earned(), 505)


func test_allocation_conserves_points_and_rejects_invalid_commands() -> void:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 3, &"base"))
	assert_true(ledger.allocate(&"str", 6))
	assert_true(ledger.allocate(&"int", 4))
	assert_false(ledger.allocate(&"vit", 1))
	assert_false(ledger.allocate(&"str", -2))
	assert_false(ledger.allocate(&"agi", 0))
	assert_false(ledger.allocate(&"dex", 1))
	assert_eq(ledger.unspent(), 0)
	assert_eq(ledger.points(&"str"), 6)
	var detached := ledger.allocations()
	detached[&"str"] = 0
	assert_eq(ledger.points(&"str"), 6)


func test_first_advancement_stages_refund_without_mutating_original() -> void:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 30, &"base"))
	assert_true(ledger.allocate(&"str", 80))
	assert_true(ledger.allocate(&"vit", 65))
	assert_null(ledger.stage_first_advancement(30, &"base", false))
	assert_null(ledger.stage_first_advancement(29, &"base", true))
	assert_null(ledger.stage_first_advancement(30, &"rank_1", true))
	var staged := ledger.stage_first_advancement(30, &"base", true)
	assert_not_null(staged)
	assert_eq(staged.earned(), 145)
	assert_eq(staged.unspent(), 145)
	assert_eq(ledger.unspent(), 0)
	assert_eq(ledger.points(&"str"), 80)
	assert_true(staged.grant_levels(30, 31, &"rank_1"))
	assert_eq(staged.unspent(), 152)


func test_restore_validates_entitlement_conservation_and_shape() -> void:
	var allocations := {&"str": 3, &"agi": 2, &"vit": 0, &"int": 0}
	var diag := ValidationResult.new()
	var restored := AttributeAllocation.restore(2, &"base", 5, allocations, 0, diag)
	assert_not_null(restored)
	assert_true(diag.is_valid(), diag.summary())
	allocations[&"str"] = 1
	assert_eq(restored.points(&"str"), 3)
	diag = ValidationResult.new()
	assert_null(AttributeAllocation.restore(2, &"base", 5, allocations, 0, diag))
	assert_false(diag.is_valid())
	diag = ValidationResult.new()
	assert_null(AttributeAllocation.restore(2, &"base", 7, allocations, 4, diag))
	allocations[&"str"] = 1.5
	diag = ValidationResult.new()
	assert_null(AttributeAllocation.restore(2, &"base", 5, allocations, 2, diag))
	allocations[&"str"] = 1
	allocations[&"dex"] = 0
	diag = ValidationResult.new()
	assert_null(AttributeAllocation.restore(2, &"base", 5, allocations, 2, diag))


func test_scaling_uses_shared_stat_calculator_with_synthetic_rules() -> void:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 2, &"base"))
	assert_true(ledger.allocate(&"str", 3))
	assert_true(ledger.allocate(&"int", 2))
	var rules: Array[AttributeScalingRule] = [
		AttributeScalingRule.create(&"str", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 2),
		AttributeScalingRule.create(&"int", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, 4),
	]
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve(ledger, &"fixture_family", rules, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.size(), 2)
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var profile := ClassStatProfile.create(&"base", &"fixture", base, StatBlock.new())
	rows.append(TypedStatContribution.create(&"item_1", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20))
	var stats := StatCalculator.calculate_v101(profile, 2, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(stats.physical_atk, 126)
	assert_eq(stats.magic_atk, 88)
	# Changing authored coefficients does not change the calculator.
	rules[0].per_point = 4
	var changed := AttributeScalingRule.resolve(ledger, &"fixture_family", rules, diag)
	assert_eq(changed[0].value, 12)


func test_invalid_scaling_rejects_entire_batch_even_with_zero_points() -> void:
	var ledger := AttributeAllocation.new()
	var valid := AttributeScalingRule.create(&"str", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 2)
	var invalid := AttributeScalingRule.create(&"agi", StatRegistry.ATTACK_SPEED, StatRegistry.PERCENT_BPS, 2)
	var rules: Array[AttributeScalingRule] = [valid, invalid]
	var diag := ValidationResult.new()
	assert_eq(AttributeScalingRule.resolve(ledger, &"fixture", rules, diag).size(), 0)
	assert_false(diag.is_valid())
	rules = [valid, valid]
	diag = ValidationResult.new()
	assert_eq(AttributeScalingRule.resolve(ledger, &"fixture", rules, diag).size(), 0)
	assert_true(diag.has_code(ValidationResult.CODE_DUPLICATE_ID))
