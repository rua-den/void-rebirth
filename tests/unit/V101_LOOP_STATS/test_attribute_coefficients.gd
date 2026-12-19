extends GutTest
## P0-WP01 (EXT-06 / D28): integer attribute coefficients through the single StatCalculator.


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(220, 100, 2)
	base.magic_atk = 80
	base.magic_def = 1
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	base.move_speed = 120.0
	return ClassStatProfile.create(&"base", &"p0_wp01", base, StatBlock.new())


func _stats(attribute_id: StringName, points: int) -> StatBlock:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 30, &"base"))
	assert_true(ledger.allocate(attribute_id, points))
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve(ledger, &"class_attributes", AttributeScalingRule.class_rules(), diag)
	assert_true(diag.is_valid(), diag.summary())
	var out := StatCalculator.calculate_v101(_profile(), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func test_str_adds_two_physical_atk_only() -> void:
	var zero := _stats(&"str", 1)
	var out := _stats(&"str", 10)
	assert_eq(out.physical_atk, 120)
	assert_eq(out.max_hp, 220)
	assert_eq(out.magic_atk, 80)
	assert_eq(zero.physical_atk, 102)


func test_agi_adds_forty_bps_attack_speed_and_nothing_else() -> void:
	var out := _stats(&"agi", 10)
	assert_eq(out.attack_speed, 10400)
	assert_eq(out.cast_speed, StatRegistry.BPS, "D28: no Cast Speed from AGI.")
	assert_eq(out.projectile_speed, StatRegistry.BPS, "D28: no Projectile Speed from AGI.")
	assert_eq(out.cooldown_reduction, 0, "D28: no CDR from AGI.")
	assert_eq(out.physical_atk, 100)
	assert_eq(out.max_hp, 220)


func test_vit_adds_hp_and_physical_def() -> void:
	var out := _stats(&"vit", 5)
	assert_eq(out.max_hp, 280)
	assert_eq(out.physical_def, 7)
	assert_eq(out.magic_def, 1)


func test_int_adds_magic_atk_and_magic_def() -> void:
	var out := _stats(&"int", 5)
	assert_eq(out.magic_atk, 90)
	assert_eq(out.magic_def, 6)
	assert_eq(out.physical_atk, 100)


func test_no_class_rule_touches_cast_cdr_or_projectile() -> void:
	for rule: AttributeScalingRule in AttributeScalingRule.class_rules():
		assert_false([StatRegistry.CAST_SPEED, StatRegistry.COOLDOWN_REDUCTION,
			StatRegistry.PROJECTILE_SPEED].has(rule.stat_id), String(rule.attribute_id))
		assert_eq(rule.modifier_kind, StatRegistry.FLAT)
