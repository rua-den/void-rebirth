extends GutTest
## F11-T04: modifier contributions and D09/D15-h arithmetic through the F02 StatCalculator.

var _catalog: ItemCatalog
var _inv: Inventory
var _eq: Equipment


func before_each() -> void:
	_catalog = ItemCatalog.fixture()
	_inv = Inventory.create(&"hero", _catalog)
	_eq = Equipment.create(_inv, _catalog, &"hero")


func _equip(template: StringName) -> String:
	var id: String = _inv.admit(template).item_instance_id
	assert_true(_eq.equip(id).ok)
	return id


func _stats(level: int = 1) -> StatBlock:
	var diag := ValidationResult.new()
	var stats: StatBlock = StatCalculator.calculate(
		FixtureStatTables.profile(&"warrior"), level, _eq.contributions(), diag
	)
	assert_true(diag.is_valid(), diag.summary())
	return stats


func test_no_equipment_means_no_contributions_and_base_stats() -> void:
	assert_eq(_eq.contributions().size(), 0)
	var s: StatBlock = _stats()
	assert_eq([s.max_hp, s.attack, s.defense], [220, 18, 2])


func test_warden_edge_mixed_flat_and_percent() -> void:
	var id: String = _equip(&"warden_edge")
	var contributions: Array[StatContribution] = _eq.contributions()
	assert_eq(contributions.size(), 1)
	assert_eq(contributions[0].source_id, StringName(id), "source is the item instance")
	assert_true(contributions[0].flat.equals(StatBlock.create(0, 22, 0)))
	assert_true(contributions[0].pct.equals(StatBlock.create(0, 10, 0)))
	assert_eq(_stats().attack, 44, "floor((18+22)*110/100)")


func test_hollow_plate_three_modifiers() -> void:
	_equip(&"hollow_plate")
	var s: StatBlock = _stats()
	assert_eq([s.max_hp, s.attack, s.defense], [385, 18, 8], "floor((220+130)*110/100)")


func test_percent_points_are_additive_across_items() -> void:
	_equip(&"hollow_plate")
	_equip(&"bone_charm")  # +5% max_hp
	assert_eq(_stats().max_hp, 402, "floor(350*115/100) = 402.5 -> 402")


func test_all_three_slots_together() -> void:
	_equip(&"warden_edge")
	_equip(&"hollow_plate")
	_equip(&"void_shard")  # +12% attack, +8% max_hp
	var s: StatBlock = _stats()
	assert_eq(s.attack, floori((18 + 22) * 122 / 100.0))
	assert_eq(s.max_hp, floori((220 + 130) * 118 / 100.0))
	assert_eq(s.defense, 8)
	var sources: Array[StringName] = []
	for c: StatContribution in _eq.contributions():
		sources.append(c.source_id)
	assert_eq(sources.size(), 3)


func test_swap_replaces_not_stacks() -> void:
	_equip(&"rusted_blade")
	var better: String = _inv.admit(&"iron_falchion").item_instance_id
	_eq.equip(better)
	assert_eq(_eq.contributions().size(), 1)
	assert_eq(_stats().attack, 30, "18 + 12 only")


func test_repeated_equip_does_not_stack_modifier() -> void:
	var id: String = _equip(&"rusted_blade")
	_eq.equip(id)
	_eq.equip(id)
	assert_eq(_stats().attack, 23)


func test_level_scaling_with_equipment_uses_calculator() -> void:
	_equip(&"warden_edge")
	var level5: StatBlock = _stats(5)
	assert_eq(level5.attack, floori((30 + 22) * 110 / 100.0))


func test_contributions_are_independent_copies() -> void:
	_equip(&"rusted_blade")
	var first: Array[StatContribution] = _eq.contributions()
	first[0].flat.attack = 999
	assert_eq(_eq.contributions()[0].flat.attack, 5)
	assert_eq(_catalog.find_template(&"rusted_blade").modifiers[0].value, 5)
