extends GutTest
## P0-WP01 (D14): the family scaling attribute adds +1 ATK on its channel per point.


func _profile() -> ClassStatProfile:
	var base := StatBlock.create(220, 100, 2)
	base.magic_atk = 80
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	return ClassStatProfile.create(&"base", &"p0_wp01", base, StatBlock.new())


func _ledger(attribute_id: StringName, points: int) -> AttributeAllocation:
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 30, &"base"))
	assert_true(ledger.allocate(attribute_id, points))
	return ledger


## One compile of class + family rows, the same shape as the commit-boundary loadout compile.
func _compile(family: StringName, ledger: AttributeAllocation) -> StatBlock:
	var diag := ValidationResult.new()
	var rows := AttributeScalingRule.resolve(ledger, &"class_attributes", AttributeScalingRule.class_rules(), diag)
	rows.append_array(AttributeScalingRule.resolve(
		ledger, StringName("weapon_attributes_" + String(family)), AttributeScalingRule.family_rules(family), diag))
	var out := StatCalculator.calculate_v101(_profile(), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


func test_sword_and_gloves_scale_with_str() -> void:
	for family: StringName in [&"sword", &"gloves"]:
		var out := _compile(family, _ledger(&"str", 10))
		assert_eq(out.physical_atk, 100 + 20 + 10, String(family))
		assert_eq(out.magic_atk, 80)


func test_dagger_and_slingshot_scale_with_agi_on_physical() -> void:
	for family: StringName in [&"dagger", &"slingshot", &"bow"]:
		var out := _compile(family, _ledger(&"agi", 10))
		assert_eq(out.physical_atk, 110, String(family))
		assert_eq(out.attack_speed, 10400)


func test_wand_scales_with_int_on_magic() -> void:
	var out := _compile(&"wand", _ledger(&"int", 10))
	assert_eq(out.magic_atk, 80 + 20 + 10)
	assert_eq(out.physical_atk, 100)


func test_unmatched_attribute_gets_no_family_bonus() -> void:
	assert_eq(_compile(&"sword", _ledger(&"agi", 10)).physical_atk, 100)
	assert_eq(_compile(&"wand", _ledger(&"str", 10)).magic_atk, 80)


func test_swapping_family_recomputes_from_the_same_allocation_once() -> void:
	var ledger := _ledger(&"str", 10)
	var sword := _compile(&"sword", ledger)
	var dagger := _compile(&"dagger", ledger)
	var again := _compile(&"sword", ledger)
	assert_eq(sword.physical_atk, 130)
	assert_eq(dagger.physical_atk, 120, "Dagger scales AGI; STR only gets the class rule.")
	assert_eq(again.physical_atk, sword.physical_atk, "Deterministic: no state carried across a swap.")
	assert_eq(ledger.points(&"str"), 10, "The ledger is not mutated by a compile.")


func test_unknown_family_has_no_rules() -> void:
	assert_true(AttributeScalingRule.family_rules(&"unknown_bow").is_empty())
