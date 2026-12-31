extends GutTest
## V101-D94 pins G2/G3 from the authored rows; D89 risk: Lv.200 single-attribute builds.


func _stock(diag: ValidationResult) -> Dictionary:
	var stock := {}
	for starter: V101W2TrialRewardContent.Starter in V101W2TrialRewardContent.compile(diag):
		stock[starter.template.template_id] = starter.template
	for template: V101ItemTemplate in V101W2WearableContent.compile(diag):
		stock[template.template_id] = template
	return stock


func _minimum(template: V101ItemTemplate, tier_tenths: int, diag: ValidationResult) -> V101ItemInstance:
	var copy := template.duplicate_template()
	var main: Array[ItemRolledValue] = []
	for rule: ItemRollRule in copy.main_roll_rules:
		if rule.quality_id != &"bronze":
			continue
		if tier_tenths > 0:
			rule.minimum = (tier_tenths * rule.minimum + 5) / 10
			rule.maximum = (tier_tenths * rule.maximum + 5) / 10
		main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
	return V101ItemInstance.create(&"item_1", copy, &"bronze", copy.roll_schema_version, main, [], diag)


## Lowest eight-slot minimum-roll Bronze score over the five professions.
func _lowest(templates: Array, tier_tenths: int) -> int:
	var diag := ValidationResult.new()
	var lowest := -1
	for class_id: StringName in V101ItemTemplate.CLASSES.slice(1):
		for weapon: V101ItemTemplate in templates:
			if weapon.slot_id != &"weapon" or V101ItemTemplate.FAMILY_CLASSES[weapon.weapon_family_id] != class_id:
				continue
			var equipped: Array[V101ItemInstance] = [_minimum(weapon, tier_tenths, diag)]
			for template: V101ItemTemplate in templates:
				if template.slot_id != &"weapon":
					equipped.append(_minimum(template, tier_tenths, diag))
			assert_eq(equipped.size(), 8)
			var score := GearScore.of_items(equipped)
			lowest = score if lowest < 0 else mini(lowest, score)
	assert_true(diag.is_valid())
	return lowest


func test_g2_is_nine_tenths_of_the_lowest_tier_three_bronze_set() -> void:
	var diag := ValidationResult.new()
	var rows := V101TierTwoEquipmentContent.compile(_stock(diag), diag, "w2_fixture_t3_",
		V101TierTwoEquipmentContent.TIER_THREE)
	assert_true(diag.is_valid())
	var lowest := _lowest(rows, 0)
	assert_eq(lowest, 192)
	assert_eq(GearScore.G2, lowest * 9 / 10)


## Tier IV content is wave 4; D100 gives its rolls as 6.4x of Tier I, applied here directly.
func test_g3_is_the_same_rule_over_tier_four() -> void:
	var diag := ValidationResult.new()
	var rows := V101TierTwoEquipmentContent.compile(_stock(diag), diag, "w2_fixture_t3_",
		V101TierTwoEquipmentContent.TIER_THREE)
	var tier_one: Array = []
	var stock := _stock(diag)
	for item: V101ItemTemplate in rows:
		var key := StringName(String(item.template_id).trim_prefix("w2_fixture_t3_"))
		var family := item.weapon_family_id
		if item.slot_id == &"weapon":
			var source := V101W2TrialWeaponDefinitions.schema2_template_id(family
				if V101ItemTemplate.TRIAL_FAMILIES.has(family) else _trial_of(family))
			var copy: V101ItemTemplate = stock[source].duplicate_template()
			copy.weapon_family_id = family
			tier_one.append(copy)
		else:
			tier_one.append(stock[V101W2WearableContent.template_id(&"gloves" if key == &"wear_gloves" else key)])
	var lowest := _lowest(tier_one, 64)
	assert_eq(lowest, 306)
	assert_eq(GearScore.G3, lowest * 9 / 10)


func _trial_of(family: StringName) -> StringName:
	for trial: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if V101ItemTemplate.FAMILY_CLASSES[trial] == V101ItemTemplate.FAMILY_CLASSES[family]:
			return trial
	return &""


func _stats(class_id: StringName, attribute: StringName, level: int, rank: StringName) -> StatBlock:
	var diag := ValidationResult.new()
	var points := AttributeAllocation.earned_for(level, rank)
	var spread := {&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}
	spread[attribute] = points
	var allocation := AttributeAllocation.restore(level, rank, points, spread, 0, diag)
	var family: StringName = &""
	for trial: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if V101ItemTemplate.FAMILY_CLASSES[trial] == class_id:
			family = trial
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var bound := policy.compile_loadout(family, level, allocation, V101ClassCatalog.core_contributions(class_id),
		AttributeScalingRule.class_rules(), AttributeScalingRule.family_rules(family), diag, null, class_id)
	assert_true(diag.is_valid(), "%s %s %d" % [class_id, attribute, level])
	return null if bound == null else bound.final_stats


## Recorded finding, not a tuned rule: 1695 AGI reaches the registry attack speed ceiling.
func test_every_single_attribute_build_resolves_at_level_200() -> void:
	for class_id: StringName in V101ItemTemplate.CLASSES.slice(1):
		for attribute: StringName in AttributeAllocation.IDS:
			var before := _stats(class_id, attribute, 80, &"rank_1")
			var after := _stats(class_id, attribute, 200, &"rank_3")
			if before == null or after == null:
				fail_test("%s %s produced no stats" % [class_id, attribute])
				continue
			var label := "%s %s" % [class_id, attribute]
			for id: StringName in StatRegistry.INTEGER_IDS:
				assert_true(after.get_integer(id) >= before.get_integer(id), "%s %s shrank" % [label, id])
				var at_ceiling: bool = after.get_integer(id) == StatRegistry.max_integer(id)
				assert_eq(at_ceiling, attribute == &"agi" and id == StatRegistry.ATTACK_SPEED,
					"%s %s ceiling" % [label, id])
