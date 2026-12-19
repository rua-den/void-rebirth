extends GutTest
## P0-WP01: total Attack Speed clamps at +100% (20000 bps); other speeds untouched.


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(220, 100, 2)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	return ClassStatProfile.create(&"base", &"p0_wp01", base, StatBlock.new())


func _agi_stats(points: int, extra: int = 0) -> StatBlock:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 30, &"base"))
	if points > 0:
		assert_true(ledger.allocate(&"agi", points))
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve(ledger, &"class_attributes", AttributeScalingRule.class_rules(), diag)
	if extra != 0:
		rows.append(TypedStatContribution.create(&"item_speed", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, extra))
	var out := StatCalculator.calculate_v101(_profile(), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func test_below_cap_is_linear() -> void:
	assert_eq(_agi_stats(100).attack_speed, 14000)


func test_exactly_plus_100_percent_is_allowed() -> void:
	assert_eq(_agi_stats(0, 10000).attack_speed, 20000)
	assert_eq(_agi_stats(145, 4200).attack_speed, 20000)


func test_above_cap_clamps_at_plus_100_percent() -> void:
	assert_eq(_agi_stats(145, 6000).attack_speed, 20000)
	assert_eq(_agi_stats(145, 10000).attack_speed, 20000)
	assert_eq(_agi_stats(145, 10000).cast_speed, StatRegistry.BPS)
