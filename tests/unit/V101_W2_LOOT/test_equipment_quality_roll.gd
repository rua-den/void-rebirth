extends GutTest
## Synthetic opt-in rules only. No authored enemy rates, Gold, runtime bindings or save writes.

const BRONZE: StringName = &"bronze"
const SILVER: StringName = &"silver"
const CHANCE_SCALE: int = StatRegistry.BPS


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _template(two_qualities: bool = true) -> V101ItemTemplate:
	var item := V101W1BattleContent.item_catalog()[&"w1_starter_sword"] as V101ItemTemplate
	item.template_id = &"test_quality_roll_equipment"
	if two_qualities:
		item.allowed_quality_ids.append(SILVER)
		item.main_roll_rules.append(ItemRollRule.create(SILVER, &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 1, 2))
		item.affix_rules.append(ItemRollRule.create(SILVER, &"test_hp", StatRegistry.MAX_HP, StatRegistry.FLAT, 1, 2))
		item.affix_rules.append(ItemRollRule.create(SILVER, &"test_armor", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 1, 2))
	assert_true(item.validate().is_valid(), item.validate().summary())
	return item


func test_outer_basis_point_gate_is_inclusive_and_miss_never_picks_quality() -> void:
	var template := _template()
	var seed_value := 31229
	var mirror := _rng(seed_value)
	var gate := mirror.randi_range(1, CHANCE_SCALE)
	for threshold: int in [0, gate - 1]:
		var rng := _rng(seed_value)
		var miss := V101EquipmentQualityRoll.roll(template, threshold, [BRONZE, SILVER], [7, 12], rng)
		assert_eq(miss.error, &"")
		assert_eq(miss.drop_roll, gate)
		assert_eq(miss.quality_roll, 0)
		assert_eq(miss.quality_id, &"")
		assert_eq(miss.template_id, &"")
		assert_false(miss.dropped())
		assert_eq(rng.state, mirror.state, "A valid miss only draws the outer chance.")
	var picked := mirror.randi_range(1, 19)
	for threshold: int in [gate, CHANCE_SCALE]:
		var rng := _rng(seed_value)
		var hit := V101EquipmentQualityRoll.roll(template, threshold, [BRONZE, SILVER], [7, 12], rng)
		assert_true(hit.dropped())
		assert_eq(hit.error, &"")
		assert_eq(hit.drop_roll, gate)
		assert_eq(hit.quality_roll, picked)
		assert_eq(hit.template_id, template.template_id)
		assert_eq(hit.quality_id, BRONZE if picked <= 7 else SILVER)
		assert_eq(rng.state, mirror.state, "Exactly the outer gate and one weighted range request.")


func test_relative_weights_are_ordered_not_percentages_and_pick_only_one_quality() -> void:
	var template := _template()
	var seen: Dictionary = {}
	for seed_value: int in 80:
		var mirror := _rng(seed_value)
		var rng := _rng(seed_value)
		var gate := mirror.randi_range(1, CHANCE_SCALE)
		var expected := mirror.randi_range(1, 19)
		var hit := V101EquipmentQualityRoll.roll(template, CHANCE_SCALE, [SILVER, BRONZE], [7, 12], rng)
		assert_eq(hit.drop_roll, gate)
		assert_eq(hit.quality_roll, expected)
		assert_eq(hit.template_id, template.template_id)
		assert_eq(hit.quality_id, SILVER if expected <= 7 else BRONZE)
		assert_eq(rng.state, mirror.state)
		seen[expected] = true
	for covered: int in [1, 7, 8, 19]:
		assert_true(seen.has(covered), "Both sides of cumulative boundary and end rolls exercised.")
	assert_eq(template.allowed_quality_ids, [BRONZE, SILVER], "Eligibility input was not mutated.")


func test_invalid_or_ineligible_pool_rejects_without_any_rng_consumption() -> void:
	var template := _template()
	var bronze_only := _template(false)
	var rng := _rng(13)
	var before := rng.state
	var pools: Array = [
		[[], []], [[BRONZE], [1, 2]], [[BRONZE, BRONZE], [1, 1]],
		[[BRONZE, &"gold"], [1, 1]], [[&""], [1]], [["bronze"], [1]],
		[[BRONZE], [0]], [[BRONZE], [-1]], [[BRONZE], [1.0]], [[BRONZE], [true]],
		[[BRONZE], [9223372036854775807]],
		[[BRONZE, SILVER], [V101EquipmentQualityRoll.MAX_WEIGHT_TOTAL, 1]],
	]
	for pool: Array in pools:
		# Even zero chance must expose the invalid configuration.
		var bad := V101EquipmentQualityRoll.roll(template, 0, pool[0], pool[1], rng)
		assert_eq(bad.error, V101EquipmentQualityRoll.ERROR_INVALID_POOL, str(pool))
		assert_false(bad.dropped())
		assert_eq(bad.drop_roll, 0)
		assert_eq(bad.quality_roll, 0)
		assert_eq(rng.state, before)
	var incompatible := V101EquipmentQualityRoll.roll(bronze_only, CHANCE_SCALE, [SILVER], [1], rng)
	assert_eq(incompatible.error, V101EquipmentQualityRoll.ERROR_INVALID_POOL)
	assert_eq(rng.state, before)


func test_invalid_template_chance_and_rng_return_no_result() -> void:
	var template := _template()
	var rng := _rng(11)
	var before := rng.state
	for chance: int in [-1, CHANCE_SCALE + 1, 9223372036854775807]:
		var bad := V101EquipmentQualityRoll.roll(template, chance, [BRONZE], [1], rng)
		assert_eq(bad.error, V101EquipmentQualityRoll.ERROR_INVALID_CHANCE)
		assert_false(bad.dropped())
	var invalid_template := template.duplicate_template()
	invalid_template.category = &"material"
	for item: V101ItemTemplate in [null, invalid_template]:
		var bad := V101EquipmentQualityRoll.roll(item, CHANCE_SCALE, [BRONZE], [1], rng)
		assert_eq(bad.error, V101EquipmentQualityRoll.ERROR_INVALID_TEMPLATE)
		assert_false(bad.dropped())
	assert_eq(rng.state, before)
	assert_eq(V101EquipmentQualityRoll.roll(template, 1, [BRONZE], [1], null).error,
		V101EquipmentQualityRoll.ERROR_NO_RNG)


func test_singleton_and_safe_max_integer_bounds_match_native_range_contract() -> void:
	var template := _template()
	var singleton_rng := _rng(221)
	var singleton_mirror := _rng(221)
	var expected_gate := singleton_mirror.randi_range(1, CHANCE_SCALE)
	var post_gate := singleton_mirror.state
	assert_eq(singleton_mirror.randi_range(1, 1), 1)
	assert_eq(singleton_mirror.state, post_gate, "Pinned Godot does not advance for a singleton range.")
	var singleton := V101EquipmentQualityRoll.roll(template, CHANCE_SCALE, [SILVER], [1], singleton_rng)
	assert_eq(singleton.drop_roll, expected_gate)
	assert_eq(singleton.quality_roll, 1)
	assert_eq(singleton.quality_id, SILVER)
	assert_eq(singleton_rng.state, post_gate)

	var wide_rng := _rng(31229)
	var wide_mirror := _rng(31229)
	wide_mirror.randi_range(1, CHANCE_SCALE)
	var upper := V101EquipmentQualityRoll.MAX_WEIGHT_TOTAL
	var expected := wide_mirror.randi_range(1, upper)
	var hit := V101EquipmentQualityRoll.roll(template, CHANCE_SCALE, [BRONZE, SILVER], [upper - 1, 1], wide_rng)
	assert_true(hit.dropped())
	assert_eq(hit.error, &"")
	assert_eq(hit.quality_roll, expected)
	assert_eq(hit.quality_id, BRONZE if expected < upper else SILVER)
	assert_eq(wide_rng.state, wide_mirror.state)


func test_legacy_table_guard_still_precedes_invalid_table_data_and_outside_rolls() -> void:
	var content := LootContent.fixture()
	content.tables[&"unvalidated"] = {}
	var legacy := LootRoller.create(content)
	assert_eq(legacy.template_for_roll(&"unvalidated", 0), &"")
	assert_eq(legacy.template_for_roll(&"missing", 1), &"")
	assert_eq(legacy.template_for_roll(LootContent.TABLE_TIER1, 0), &"")
	assert_eq(legacy.template_for_roll(LootContent.TABLE_TIER1, 10), &"")
	assert_eq(legacy.template_for_roll(LootContent.TABLE_TIER1, 9), &"iron_falchion")
	assert_false(content.validate(ItemCatalog.fixture()).is_valid())
