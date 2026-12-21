extends GutTest

const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")
const Fixture = preload("res://tests/unit/V101_W2_BASE/weapon_definitions/trial_weapon_fixture.gd")


func test_exact_trial_metadata_and_unchanged_w1_category_lanes() -> void:
	assert_eq(Definitions.FAMILIES, [&"slingshot", &"gloves", &"dagger"])
	var profession := {&"slingshot": &"archer", &"gloves": &"brawler", &"dagger": &"assassin"}
	var stock := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, [])
	var eligible_set: Dictionary = {}
	for family: StringName in Definitions.FAMILIES:
		var diag := ValidationResult.new()
		var authored := Fixture.profile(family, diag)
		assert_not_null(authored, diag.summary())
		if authored == null:
			continue
		var item := authored.item_template()
		assert_eq(item.template_id, StringName("w2_trial_%s" % family))
		assert_eq(item.slot_id, &"weapon")
		assert_eq(item.weapon_family_id, family)
		assert_eq(item.tier, 1)
		assert_eq(item.allowed_quality_ids, [&"bronze", &"silver"])
		assert_true(item.is_eligible(&"base", &"base", 1))
		assert_true(item.is_eligible(&"base", &"base", 30))
		assert_false(item.is_eligible(&"base", &"base", 31))
		assert_true(item.is_eligible(profession[family], &"rank_1", 30))
		assert_false(item.is_eligible(&"wizard", &"rank_1", 30))
		assert_false(eligible_set.has(item.template_id))
		eligible_set[item.template_id] = true
		var actions := authored.actions()
		assert_eq(actions.size(), 2)
		assert_eq(actions[0].category, ActionDef.NORMAL)
		assert_eq(actions[1].category, ActionDef.WEAPON_ACTIVE)
		assert_eq(actions[0].cooldown_group, stock.action_definitions[0].cooldown_group)
		assert_eq(actions[1].cooldown_group, stock.action_definitions[1].cooldown_group)
		assert_ne(actions[0].cooldown_group, actions[1].cooldown_group)
		assert_eq(actions[1].resource_cost, 0)
		assert_eq(actions[1].resource_id, &"")
		assert_gt(actions[1].cooldown_ticks, 0)
		assert_eq(authored.family_passive().source_id, Definitions.passive_id(family))
	assert_eq(eligible_set.size(), 3)
	for outside: StringName in [&"sword", &"wand", &"bow", &"claws", &""]:
		var diag := ValidationResult.new()
		assert_eq(Definitions.template_id(outside), &"")
		assert_null(Fixture.profile(outside, diag))
		assert_true(diag.has_code(ValidationResult.CODE_UNKNOWN_KIND))


func test_compiled_input_and_accessor_values_are_detached() -> void:
	var family := &"gloves"
	var diag := ValidationResult.new()
	var main := Fixture.main_rules()
	var affixes := Fixture.affix_rules()
	var normal := Fixture.normal(family)
	var active := Fixture.active(family)
	var passive := Fixture.passive(family)
	var authored := Definitions.compile(family, normal, active, passive, main, affixes, diag)
	assert_not_null(authored, diag.summary())
	if authored == null:
		return
	normal.range_units = 500.0
	active.resource_cost = 42
	main[0].minimum = 100
	affixes.clear()
	passive.value = 200
	assert_eq(authored.actions()[0].range_units, 30.0)
	assert_eq(authored.actions()[1].resource_cost, 0)
	assert_eq(authored.item_template().main_roll_rules[0].minimum, 1)
	assert_eq(authored.item_template().affix_rules.size(), 3)
	assert_eq(authored.family_passive().value, 5)
	var output := authored.actions()
	output[0].range_units = 400.0
	var template := authored.item_template()
	template.slot_id = &"gloves"
	var stat := authored.family_passive()
	stat.value = 30
	assert_eq(authored.actions()[0].range_units, 30.0)
	assert_eq(authored.item_template().slot_id, &"weapon")
	assert_eq(authored.family_passive().value, 5)


func test_wrong_role_quality_or_passive_rejects_the_whole_profile() -> void:
	var family := &"dagger"
	for fault: StringName in [&"borrowed_action", &"same_lane", &"zero_cd", &"resource",
			&"unknown_stat", &"foreign_passive", &"missing_passive", &"missing_silver"]:
		var normal := Fixture.normal(family)
		var active := Fixture.active(family)
		var passive := Fixture.passive(family)
		var affixes := Fixture.affix_rules()
		match fault:
			&"borrowed_action": normal = Fixture.normal(&"gloves")
			&"same_lane": active.cooldown_group = normal.cooldown_group
			&"zero_cd": active.cooldown_ticks = 0
			&"resource":
				active.resource_id = &"mana"
				active.resource_cost = 10
			&"unknown_stat": passive.stat_id = &"qa_unknown"
			&"foreign_passive": passive = Fixture.passive(&"slingshot")
			&"missing_passive": passive = null
			&"missing_silver": affixes.pop_back()
		var diag := ValidationResult.new()
		assert_null(Definitions.compile(family, normal, active, passive, Fixture.main_rules(), affixes, diag), String(fault))
		assert_false(diag.is_valid(), String(fault))


func test_compiled_bronze_silver_rolls_use_the_existing_item_wire() -> void:
	var bearing := Fixture.profile(&"slingshot", ValidationResult.new())
	assert_not_null(bearing)
	if bearing == null:
		return
	for quality: StringName in [&"bronze", &"silver"]:
		var template := bearing.item_template()
		var main: Array[ItemRolledValue] = []
		var affixes: Array[ItemRolledValue] = []
		for rule: ItemRollRule in template.main_roll_rules:
			if rule.quality_id == quality:
				main.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind, rule.minimum))
		for rule: ItemRollRule in template.affix_rules:
			if rule.quality_id == quality:
				affixes.append(ItemRolledValue.create(rule.affix_id, rule.stat_id, rule.kind, rule.maximum))
		var diag := ValidationResult.new()
		var rolled := V101ItemInstance.create(&"item_42", template, quality,
			V101ItemInstance.ROLL_SCHEMA_VERSION, main, affixes, diag)
		assert_not_null(rolled, diag.summary())
		if rolled != null:
			assert_eq(rolled.affixes().size(), 1 if quality == &"bronze" else 2)
			assert_eq(rolled.template_id(), Definitions.template_id(&"slingshot"))
			assert_eq(rolled.quality_id(), quality)
			affixes[0].value = 1000
			assert_eq(rolled.affixes()[0].value, 2 if quality == &"bronze" else 4)
