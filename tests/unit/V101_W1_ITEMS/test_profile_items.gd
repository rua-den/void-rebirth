extends GutTest
## C04/D36 staged profile ownership. No real saves or live facade calls.

func _template(id: StringName, slot: StringName, family: StringName,
		stat: StringName, value: int) -> V101ItemTemplate:
	var t := V101ItemTemplate.new()
	t.template_id = id
	t.slot_id = slot
	t.weapon_family_id = family
	t.class_eligibility = [&"base", &"warrior", &"wizard"]
	t.allowed_quality_ids = [&"bronze"]
	t.affix_pool_id = &"fixture_pool"
	t.main_roll_rules = [ItemRollRule.create(&"bronze", &"", stat, &"flat", value, value)]
	t.affix_rules = [ItemRollRule.create(&"bronze", &"fixture_hp", &"max_hp", &"flat", 2, 2)]
	return t


func _catalog() -> Dictionary:
	var sword := _template(&"fixture_sword", &"weapon", &"sword", &"physical_atk", 20)
	var wand := _template(&"fixture_wand", &"weapon", &"wand", &"magic_atk", 20)
	var ring := _template(&"fixture_ring", &"ring", &"", &"magic_atk", 3)
	return {sword.template_id: sword, wand.template_id: wand, ring.template_id: ring}


func _locations() -> Dictionary:
	return {&"char_1": {"inventory": [], "equipment": {}},
		&"char_2": {"inventory": [], "equipment": {}}}


func _empty(catalog: Dictionary = {}) -> V101ProfileItems:
	var diag := ValidationResult.new()
	var stash: Array[StringName] = []
	var actual := _catalog() if catalog.is_empty() else catalog
	var out := V101ProfileItems.restore(actual, {}, _locations(), stash, 1, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(out)
	return out


func _admit(owner: V101ProfileItems, template_id: StringName = &"fixture_sword",
		character: StringName = &"char_1", stat: StringName = &"physical_atk",
		value: int = 20) -> V101ProfileItems:
	var diag := ValidationResult.new()
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", stat, &"flat", value)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 2)]
	var out := owner.stage_admit(character, template_id, &"bronze", main, affixes, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(out)
	return out


func _equip(owner: V101ProfileItems, id: StringName) -> V101ProfileItems:
	var diag := ValidationResult.new()
	var out := owner.stage_equip(&"char_1", id, &"base", &"base", 1, true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(out)
	return out


func test_admission_allocates_profile_ids_and_detaches_views() -> void:
	var start := _empty()
	var first := _admit(start)
	var second := _admit(first, &"fixture_sword", &"char_2")
	assert_eq(start.next_item_counter(), 1)
	assert_eq(start.item_ids().size(), 0)
	assert_eq(first.next_item_counter(), 2)
	assert_eq(second.next_item_counter(), 3)
	assert_eq(second.inventory(&"char_1"), [&"item_1"] as Array[StringName])
	assert_eq(second.inventory(&"char_2"), [&"item_2"] as Array[StringName])
	var view := second.inventory(&"char_1")
	view.clear()
	var copy := second.item(&"item_1").main_stats()
	copy[0].value = 999
	assert_eq(second.item(&"item_1").main_stats()[0].value, 20)
	assert_eq(second.inventory(&"char_1").size(), 1)


func test_full_inventory_swap_then_rejected_unequip() -> void:
	var owner := _equip(_admit(_empty()), &"item_1")
	owner = _admit(owner, &"fixture_wand", &"char_1", &"magic_atk")
	for i: int in V101ProfileItems.PACK_CAPACITY - 1:
		owner = _admit(owner)
	assert_eq(owner.inventory(&"char_1").size(), 30)
	var swapped := _equip(owner, &"item_2")
	assert_eq(swapped.inventory(&"char_1").size(), 30)
	assert_eq(swapped.inventory(&"char_1")[0], &"item_1")
	assert_eq(swapped.equipment(&"char_1")[&"weapon"], &"item_2")
	assert_eq(owner.equipment(&"char_1")[&"weapon"], &"item_1")
	var diag := ValidationResult.new()
	assert_null(swapped.stage_unequip(&"char_1", &"weapon", true, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_FULL))
	assert_eq(swapped.equipment(&"char_1")[&"weapon"], &"item_2")
	assert_eq(swapped.next_item_counter(), 32)


func test_stash_transfer_preserves_rolls_and_checks_source() -> void:
	var owner := _admit(_empty())
	var diag := ValidationResult.new()
	var stash := owner.stage_transfer(&"char_1", &"item_1", true, true, diag)
	assert_not_null(stash)
	assert_eq(stash.inventory(&"char_1").size(), 0)
	assert_eq(stash.shared_stash(), [&"item_1"] as Array[StringName])
	assert_eq(owner.inventory(&"char_1").size(), 1)
	var received := stash.stage_transfer(&"char_2", &"item_1", false, true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(received.shared_stash().size(), 0)
	assert_eq(received.inventory(&"char_2"), [&"item_1"] as Array[StringName])
	assert_eq(received.item(&"item_1").main_stats()[0].value, 20)
	assert_eq(received.item(&"item_1").affixes()[0].value, 2)
	assert_eq(received.next_item_counter(), 2)
	assert_null(received.stage_transfer(&"char_1", &"item_1", true, true, diag))


func test_full_stash_and_full_inventory_transfer_reject_unchanged() -> void:
	var owner := _empty()
	for i: int in 24:
		owner = _admit(owner)
		var diag := ValidationResult.new()
		owner = owner.stage_transfer(&"char_1", StringName("item_%d" % (i + 1)), true, true, diag)
		assert_true(diag.is_valid(), diag.summary())
	owner = _admit(owner)
	var rejected := ValidationResult.new()
	assert_null(owner.stage_transfer(&"char_1", &"item_25", true, true, rejected))
	assert_true(rejected.has_code(V101ProfileItems.CODE_FULL))
	assert_eq(owner.shared_stash().size(), 24)
	for i: int in V101ProfileItems.PACK_CAPACITY:
		owner = _admit(owner, &"fixture_sword", &"char_2")
	rejected = ValidationResult.new()
	assert_null(owner.stage_transfer(&"char_2", &"item_1", false, true, rejected))
	assert_true(rejected.has_code(V101ProfileItems.CODE_FULL))
	assert_eq(owner.inventory(&"char_2").size(), 30)
	assert_eq(owner.shared_stash().size(), 24)


func test_equipment_requires_safe_boundary_and_eligibility() -> void:
	var owner := _admit(_empty(), &"fixture_wand", &"char_1", &"magic_atk")
	var diag := ValidationResult.new()
	assert_null(owner.stage_equip(&"char_1", &"item_1", &"warrior", &"rank_1", 30, true, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_INELIGIBLE))
	diag = ValidationResult.new()
	assert_null(owner.stage_equip(&"char_1", &"item_1", &"base", &"base", 1, false, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_BOUNDARY))
	diag = ValidationResult.new()
	assert_null(owner.stage_transfer(&"char_1", &"item_1", true, false, diag))
	var equipped := _equip(owner, &"item_1")
	diag = ValidationResult.new()
	assert_null(equipped.stage_transfer(&"char_1", &"item_1", true, true, diag))
	diag = ValidationResult.new()
	assert_null(equipped.stage_unequip(&"char_1", &"weapon", false, diag))
	diag = ValidationResult.new()
	var unequipped := equipped.stage_unequip(&"char_1", &"weapon", true, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(unequipped.inventory(&"char_1"), [&"item_1"] as Array[StringName])
	assert_eq(unequipped.equipment(&"char_1").size(), 0)
	assert_eq(equipped.equipment(&"char_1").size(), 1)


func test_restore_rejects_duplicate_dangling_unowned_and_counter() -> void:
	var catalog := _catalog()
	var owner := _admit(_empty(catalog))
	var items := {&"item_1": owner.item(&"item_1")}
	var locations := _locations()
	var stash: Array[StringName] = [&"item_1"]
	var diag := ValidationResult.new()
	var valid := V101ProfileItems.restore(catalog, items, locations, stash, 3, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_not_null(valid)
	var later := _admit(valid)
	assert_eq(later.inventory(&"char_1"), [&"item_3"] as Array[StringName])
	locations[&"char_1"]["inventory"] = [&"item_1"]
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, items, locations, stash, 2, diag))
	assert_true(diag.has_code(ValidationResult.CODE_DUPLICATE_ID))
	locations = _locations()
	stash = [&"item_99"]
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, items, locations, stash, 100, diag))
	stash.clear()
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, items, locations, stash, 2, diag))
	stash = [&"item_1"]
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, items, locations, stash, 1, diag))
	stash.clear()
	locations[&"char_1"]["equipment"] = {&"ring": &"item_1"}
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, items, locations, stash, 2, diag))


func test_staged_swap_supplies_complete_item_contributions_in_slot_order() -> void:
	var owner := _equip(_admit(_empty()), &"item_1")
	owner = _equip(_admit(owner, &"fixture_ring", &"char_1", &"magic_atk", 3), &"item_2")
	owner = _admit(owner, &"fixture_wand", &"char_1", &"magic_atk")
	var swapped := _equip(owner, &"item_3")
	var old_rows := owner.contributions(&"char_1")
	var new_rows := swapped.contributions(&"char_1")
	assert_eq(old_rows.size(), 4)
	assert_eq(new_rows.size(), 4)
	assert_eq(old_rows[0].source_id, &"item_1")
	assert_eq(new_rows[0].source_id, &"item_3")
	assert_eq(new_rows[2].source_id, &"item_2")
	var base := StatBlock.create(100, 100, 32)
	base.magic_atk = 80
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var profile := ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	var diag := ValidationResult.new()
	var before := StatCalculator.calculate_v101(profile, 1, old_rows, diag)
	var after := StatCalculator.calculate_v101(profile, 1, new_rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(before.physical_atk, 120)
	assert_eq(before.magic_atk, 83)
	assert_eq(after.physical_atk, 100)
	assert_eq(after.magic_atk, 103)
	assert_eq(after.max_hp, before.max_hp)

func test_catalog_is_detached_once_including_nested_rules_and_staged_owners() -> void:
	var catalog := _catalog()
	var sword: V101ItemTemplate = catalog[&"fixture_sword"]
	var equipped := _equip(_admit(_empty(catalog)), &"item_1")
	var diag := ValidationResult.new()
	var before := V101ItemWireCodec.encode_item_fields(equipped, diag)
	assert_true(diag.is_valid(), diag.summary())
	sword.template_id = &"changed"
	sword.slot_id = &"ring"
	sword.weapon_family_id = &""
	sword.main_roll_rules[0].maximum = 1
	sword.affix_rules[0].minimum = 100
	sword.class_eligibility.clear()
	catalog.clear()
	assert_true(equipped.validate_eligibility(&"char_1", &"base", &"base", 1, diag))
	assert_eq(equipped.weapon_family(&"char_1"), &"sword")
	assert_eq(equipped.item(&"item_1").main_stats()[0].value, 20)
	var unequipped := equipped.stage_unequip(&"char_1", &"weapon", true, diag)
	assert_not_null(unequipped)
	var stash := unequipped.stage_transfer(&"char_1", &"item_1", true, true, diag)
	assert_not_null(stash)
	assert_eq(stash.item(&"item_1").affixes()[0].value, 2)
	var reequipped := _equip(_admit(equipped), &"item_2")
	assert_eq(reequipped.weapon_family(&"char_1"), &"sword")
	assert_eq(V101ItemWireCodec.encode_item_fields(equipped, diag), before)
	assert_true(diag.is_valid(), diag.summary())


func test_restore_rejects_invalid_even_unused_catalog_definitions() -> void:
	var stash: Array[StringName] = []
	var catalog := _catalog()
	var sword: V101ItemTemplate = catalog[&"fixture_sword"]
	sword.main_roll_rules[0].maximum = 1
	var diag := ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, {}, _locations(), stash, 1, diag))
	assert_false(diag.is_valid())
	catalog = _catalog()
	sword = catalog[&"fixture_sword"]
	sword.template_id = &"wrong_key"
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, {}, _locations(), stash, 1, diag))
	assert_false(diag.is_valid())
	catalog = _catalog()
	catalog[&"not_a_template"] = 1
	diag = ValidationResult.new()
	assert_null(V101ProfileItems.restore(catalog, {}, _locations(), stash, 1, diag))
	assert_false(diag.is_valid())
