extends GutTest
## W1 fixture only: range validation, eight slots, quality, eligibility, detached rolls.

func _template(slot: StringName = &"weapon", family: StringName = &"sword",
		stat: StringName = &"physical_atk", amount: int = 20) -> V101ItemTemplate:
	var t := V101ItemTemplate.new()
	t.template_id = StringName("fixture_%s" % slot)
	t.slot_id = slot
	t.weapon_family_id = family
	t.class_eligibility = [&"base", &"warrior", &"wizard"]
	t.affix_pool_id = &"fixture_pool"
	for q: StringName in t.allowed_quality_ids:
		t.main_roll_rules.append(ItemRollRule.create(q, &"", stat, &"flat", amount, amount))
		t.affix_rules.append(ItemRollRule.create(q, &"fixture_hp", &"max_hp", &"flat", 2, 2))
		t.affix_rules.append(ItemRollRule.create(q, &"fixture_def", &"physical_def", &"flat", 1, 1))
	return t


func _main(stat: StringName = &"physical_atk", amount: int = 20) -> Array[ItemRolledValue]:
	return [ItemRolledValue.create(&"", stat, &"flat", amount)]


func _affixes(silver: bool = false) -> Array[ItemRolledValue]:
	var rows: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 2)]
	if silver:
		rows.append(ItemRolledValue.create(&"fixture_def", &"physical_def", &"flat", 1))
	return rows


func test_quality_counts_and_exact_rolls() -> void:
	var t := _template()
	var diag := ValidationResult.new()
	var bronze := V101ItemInstance.create(&"item_1", t, &"bronze", 1, _main(), _affixes(), diag)
	var silver := V101ItemInstance.create(&"item_2", t, &"silver", 1, _main(), _affixes(true), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(bronze)
	assert_not_null(silver)
	assert_eq(bronze.affixes().size(), 1)
	assert_eq(silver.affixes().size(), 2)
	assert_eq(silver.roll_schema_version(), 1)
	assert_eq(silver.contributions()[0].source_id, &"item_2")


func test_detachment_and_no_reroll() -> void:
	var t := _template()
	var main := _main()
	var affixes := _affixes()
	var diag := ValidationResult.new()
	var item := V101ItemInstance.create(&"item_7", t, &"bronze", 1, main, affixes, diag)
	assert_not_null(item)
	main[0].value = 999
	affixes[0].value = 999
	t.main_roll_rules[0].minimum = 888
	var out := item.main_stats()
	out[0].value = 555
	var contributions := item.contributions()
	contributions[0].value = 333
	assert_eq(item.instance_id(), &"item_7")
	assert_eq(item.main_stats()[0].value, 20)
	assert_eq(item.affixes()[0].value, 2)
	assert_eq(item.contributions()[0].value, 20)


func test_reject_duplicate_wrong_quality_and_outside_ranges() -> void:
	var t := _template()
	var duplicate := _affixes(true)
	duplicate[1] = duplicate[0].duplicate_value()
	var diag := ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", t, &"silver", 1, _main(), duplicate, diag))
	assert_true(diag.has_code(ValidationResult.CODE_DUPLICATE_ID))
	diag = ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", t, &"bronze", 1, _main(), _affixes(true), diag))
	diag = ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", t, &"bronze", 1, _main(&"physical_atk", 21), _affixes(), diag))
	diag = ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", t, &"gold", 1, _main(), _affixes(), diag))
	diag = ValidationResult.new()
	assert_null(V101ItemInstance.create(&"item_1", t, &"bronze", 2, _main(), _affixes(), diag))


func test_template_rejects_unknown_stat_and_inverted_range() -> void:
	var t := _template()
	t.main_roll_rules[0].stat_id = &"crit_chance"
	assert_false(t.validate().is_valid())
	t = _template()
	t.main_roll_rules[0].maximum = 19
	assert_false(t.validate().is_valid())
	t = _template()
	t.affix_rules.remove_at(3)
	assert_false(t.validate().is_valid(), "Silver needs two distinct affixes.")
	t = _template()
	t.slot_id = &"armor"
	assert_false(t.validate().is_valid())


func test_weapon_class_and_rank_eligibility() -> void:
	var sword := _template()
	var wand := _template(&"weapon", &"wand", &"magic_atk")
	assert_true(sword.is_eligible(&"base", &"base", 1))
	assert_true(wand.is_eligible(&"base", &"base", 30))
	assert_false(sword.is_eligible(&"base", &"base", 31))
	assert_true(sword.is_eligible(&"warrior", &"rank_1", 30))
	assert_false(sword.is_eligible(&"wizard", &"rank_1", 30))
	assert_true(wand.is_eligible(&"wizard", &"rank_1", 30))
	assert_false(wand.is_eligible(&"warrior", &"rank_1", 30))
	sword.weapon_family_id = &"saber"
	assert_false(sword.is_eligible(&"base", &"base", 30))
	assert_true(sword.is_eligible(&"warrior", &"rank_1", 30))
	sword.min_character_level = 40
	assert_false(sword.is_eligible(&"warrior", &"rank_1", 39))
	assert_true(sword.is_eligible(&"warrior", &"rank_1", 40))
	sword.min_class_rank = &"rank_1"
	sword.weapon_family_id = &"sword"
	assert_false(sword.is_eligible(&"base", &"base", 30))


func test_all_eight_slots_contribute_through_shared_calculator() -> void:
	var stats: Array[StringName] = [&"physical_atk", &"physical_def", &"max_hp",
		&"physical_def", &"attack_speed", &"move_speed", &"magic_def", &"magic_atk"]
	var values: Array[int] = [20, 3, 20, 4, 500, 5, 4, 3]
	var rows: Array[TypedStatContribution] = []
	var diag := ValidationResult.new()
	for i: int in V101ItemTemplate.SLOT_ORDER.size():
		var slot := V101ItemTemplate.SLOT_ORDER[i]
		var family: StringName = &"sword" if slot == &"weapon" else &""
		var t := _template(slot, family, stats[i], values[i])
		var item := V101ItemInstance.create(StringName("item_%d" % (i + 1)), t, &"bronze", 1,
			_main(stats[i], values[i]), _affixes(), diag)
		assert_not_null(item)
		rows.append_array(item.contributions())
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 100.0
	var profile := ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	var out := StatCalculator.calculate_v101(profile, 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.size(), 16)
	assert_eq(out.max_hp, 136)
	assert_eq(out.physical_atk, 120)
	assert_eq(out.physical_def, 39)
	assert_eq(out.magic_atk, 83)
	assert_eq(out.magic_def, 19)
	assert_eq(out.attack_speed, 10500)
	assert_eq(out.move_speed, 105.0)
