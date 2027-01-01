extends GutTest
## V101-D100: Tier IV and V gear, Area 08 / Rift Silver tier by rank, and unchanged Tier III.

const Rift = preload("res://game/application/composition/v101_rift.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")

## Rift Silver of a Rank I character, captured at base 98455309 before Tier IV existed.
const RANK_I_SILVER: Dictionary = {
	10: '{"affixes":[{"affix_id":"stamina","kind":"flat","stat_id":"max_hp","value":9}],"main":[{"kind":"flat","stat_id":"physical_atk","value":98}],"template_id":"w2_rust_t3_saber"}',
	20: '{"affixes":[{"affix_id":"ward","kind":"flat","stat_id":"magic_def","value":8}],"main":[{"kind":"flat","stat_id":"physical_atk","value":100}],"template_id":"w2_rust_t3_sword"}',
}


func _stock(diag: ValidationResult) -> Dictionary:
	var stock := {}
	for starter: V101W2TrialRewardContent.Starter in V101W2TrialRewardContent.compile(diag):
		stock[starter.template.template_id] = starter.template
	for template: V101ItemTemplate in V101W2WearableContent.compile(diag):
		stock[template.template_id] = template
	return stock


## The runtime's rewarded catalog plus the Tier IV and V pools.
func _catalog(diag: ValidationResult) -> Dictionary:
	var catalog: Dictionary = V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag).duplicate()
	for tier: int in [4, 5]:
		for template: V101ItemTemplate in V101RustEquipmentContent.compile(_stock(diag), diag, tier):
			catalog[template.template_id] = template
	return catalog


func _row(rank: String) -> Dictionary:
	return {"character_id": "c_pin", "run_seed": 4242, "class_id": "warrior", "rank_id": rank,
		"rift": {"runs": 3}}


func test_tier_four_and_five_rows_scale_tier_one_and_wear_tier_three_art() -> void:
	var diag := ValidationResult.new()
	var stock := _stock(diag)
	var third := V101RustEquipmentContent.compile(stock, diag, 3)
	for tier: int in [4, 5]:
		var tenths: int = {4: 64, 5: 96}[tier]
		var rows := V101RustEquipmentContent.compile(stock, diag, tier)
		assert_eq(rows.size(), third.size())
		for index: int in rows.size():
			var item := rows[index]
			var below := third[index]
			assert_eq(V101RustEquipmentContent.key_of(item.template_id), V101RustEquipmentContent.key_of(below.template_id))
			assert_eq(V101RustEquipmentContent.tier_of(item.template_id), tier)
			assert_eq(item.tier, tier)
			assert_eq(item.min_character_level, 80 if tier == 4 else 150)
			assert_eq(item.min_class_rank, &"rank_2" if tier == 4 else &"rank_3")
			assert_false(item.class_eligibility.has(&"base"))
			assert_eq(item.visual_key, below.visual_key, String(item.template_id))
			assert_eq(item.icon_key, below.icon_key, String(item.template_id))
			assert_eq(V101RustEquipmentContent.display_name(item.template_id),
				V101RustEquipmentContent.display_name(below.template_id))
	var sword: V101ItemTemplate = stock[V101W2TrialWeaponDefinitions.schema2_template_id(&"sword")]
	var shared := V101TierTwoEquipmentContent.compile(stock, diag, "w2_fixture_t5_", 5)
	for item: V101ItemTemplate in shared:
		if item.template_id == &"w2_fixture_t5_sword":
			for index: int in sword.main_roll_rules.size():
				assert_eq(item.main_roll_rules[index].minimum, (96 * sword.main_roll_rules[index].minimum + 5) / 10)
				assert_eq(item.main_roll_rules[index].maximum, (96 * sword.main_roll_rules[index].maximum + 5) / 10)
	assert_true(diag.is_valid())


func test_eligibility_is_refused_one_level_and_one_rank_short() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	var third: V101ItemTemplate = catalog[&"w2_rust_t3_sword"]
	var fourth: V101ItemTemplate = catalog[&"w2_rust_t4_sword"]
	var fifth: V101ItemTemplate = catalog[&"w2_rust_t5_sword"]
	assert_true(fourth.is_eligible(&"warrior", &"rank_2", 80))
	assert_false(fourth.is_eligible(&"warrior", &"rank_1", 80), "one rank short")
	assert_false(fourth.is_eligible(&"warrior", &"rank_1", 79), "one level short")
	assert_true(fourth.is_eligible(&"warrior", &"rank_3", 150))
	assert_true(fifth.is_eligible(&"warrior", &"rank_3", 150))
	assert_false(fifth.is_eligible(&"warrior", &"rank_2", 150), "one rank short")
	assert_false(fifth.is_eligible(&"warrior", &"rank_2", 149), "one level short")
	for pair: Array in [[&"rank_2", 80], [&"rank_3", 200]]:
		assert_true(third.is_eligible(&"warrior", pair[0], pair[1]), "lower tiers stay usable")
	assert_true(diag.is_valid())


func test_only_area_eight_follows_the_rank() -> void:
	for pair: Array in [[&"base", 3], [&"rank_1", 3], [&"rank_2", 4], [&"rank_3", 5], [&"nope", 3]]:
		assert_eq(V101W2EquipmentRewards.drop_tier(&"area_08", 3, pair[0]), pair[1], String(pair[0]))
	for area: StringName in [&"area_04", &"area_06", &"area_07"]:
		assert_eq(V101W2EquipmentRewards.drop_tier(area, 2, &"rank_3"), 2, String(area))
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	for tier: int in [4, 5]:
		assert_null(V101W2EquipmentRewards.create_frontier_policy(&"area_07", catalog, ValidationResult.new(), tier))
		var policy := V101W2EquipmentRewards.create_frontier_policy(&"area_08", catalog, diag, tier)
		assert_not_null(policy)
		if policy == null:
			continue
		for class_id: StringName in V101ItemTemplate.CLASSES.slice(1):
			for index: int in 20:
				var offer := policy.offer_of_quality(&"bronze", "%s|%d" % [class_id, index], class_id)
				assert_true(offer.dropped())
				assert_eq(V101RustEquipmentContent.tier_of(offer.template_id), tier)
	assert_true(diag.is_valid())


func test_rift_silver_follows_the_rank_and_leaves_rank_one_unchanged() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	for floor_id: int in RANK_I_SILVER:
		assert_eq(JSON.stringify(Rift.silver(_row("rank_1"), catalog, floor_id)), RANK_I_SILVER[floor_id])
		for pair: Array in [["rank_2", 4], ["rank_3", 5]]:
			var offer := Rift.silver(_row(pair[0]), catalog, floor_id)
			assert_eq(V101RustEquipmentContent.tier_of(StringName(offer.template_id)), pair[1])
	# A catalog without the rank's tier still pays Area 08's own Tier III.
	var old: Dictionary = V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag).duplicate()
	for id: StringName in old.keys():
		if V101RustEquipmentContent.tier_of(id) > 3:
			old.erase(id)
	assert_eq(JSON.stringify(Rift.silver(_row("rank_2"), old, 10)), RANK_I_SILVER[10])
	assert_true(diag.is_valid())


func test_a_waiting_silver_survives_promotion_but_never_exceeds_the_rank() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	var row := _row("rank_1")
	row.rift = {"runs": 1, "best_floor": 10, "start": 1, "last_floor": 10, "pending": {}}
	row.world_progress = {"areas": {"area_08": {"cleared": true}}}
	var third := Rift.silver(row, catalog, 10)
	row.rift.pending = JSON.parse_string(JSON.stringify(third))
	assert_true(Rift.valid_row(row, catalog))
	row.rank_id = "rank_2"
	assert_true(Rift.valid_row(row, catalog), "kept from Rank I")
	var fourth := Rift.silver(row, catalog, 10)
	row.rift.pending = JSON.parse_string(JSON.stringify(fourth))
	assert_true(Rift.valid_row(row, catalog))
	row.rank_id = "rank_1"
	assert_false(Rift.valid_row(row, catalog), "Tier IV needs Rank II")
	assert_true(diag.is_valid())


func test_tier_four_and_five_cost_what_tier_three_costs() -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog(diag)
	for tier: int in [4, 5]:
		for level: int in range(1, 11):
			assert_eq(V101ItemInstance.price(tier, level), V101ItemInstance.price(3, level))
		assert_eq(V101ItemInstance.cumulative_cogs(tier, 5), V101ItemInstance.cumulative_cogs(3, 5))
		var template: V101ItemTemplate = catalog[V101RustEquipmentContent.template_id(&"sword", false, tier)]
		var main: Array[ItemRolledValue] = []
		for rule: ItemRollRule in template.main_roll_rules:
			if rule.quality_id == &"bronze":
				main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
		var affixes: Array[ItemRolledValue] = []
		assert_null(V101ItemInstance.create(&"item_1", template, &"bronze", template.roll_schema_version,
			main, affixes, ValidationResult.new(), false, 1, 0), "a free upgrade history is refused")
		assert_not_null(V101ItemInstance.create(&"item_1", template, &"bronze", template.roll_schema_version,
			main, affixes, diag, false, 1, V101ItemInstance.cumulative_cogs(tier, 1)))
	assert_eq(V101ItemInstance.price(6, 1), Vector2i.ZERO)
	assert_true(diag.is_valid())


func test_every_tier_four_and_five_piece_wears_tier_three_art() -> void:
	var diag := ValidationResult.new()
	var stock := _stock(diag)
	for tier: int in [4, 5]:
		for item: V101ItemTemplate in V101RustEquipmentContent.compile(stock, diag, tier):
			var id := item.template_id
			var below := V101RustEquipmentContent.template_id(item.weapon_family_id if item.slot_id == &"weapon"
				else item.slot_id, item.slot_id != &"weapon", 3)
			var art := V101TierArt.weapon(id) if item.slot_id == &"weapon" else V101TierArt.wearable(id)
			var third := V101TierArt.weapon(below) if item.slot_id == &"weapon" else V101TierArt.wearable(below)
			assert_false(third.is_empty(), String(below))
			assert_false(art.is_empty(), String(id))
			if art.is_empty() or third.is_empty():
				continue
			assert_eq([art["tier"], third["tier"], art["stem"]], [tier, 3, third["stem"]], String(id))
			assert_not_null(V101TierArt.icon(art), String(id))
			assert_eq(ItemNames.of(String(id)), ItemNames.of(String(below)), String(id))
	assert_true(diag.is_valid())


## The runtime's producer: Rank I keeps the very Tier III pool, higher ranks get their own.
func test_the_conquest_pilot_binds_area_eight_by_rank() -> void:
	var diag := ValidationResult.new()
	var catalog: Dictionary = V101W2PlaytestPolicy.create_reward_kit(diag, true).catalog(diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights(), true)
	assert_true(diag.is_valid(), diag.summary())
	var eight := AreaCatalog.shared().find(&"area_08")
	var seven := AreaCatalog.shared().find(&"area_07")
	assert_same(pilot.equipment_for(eight, 1, &"rank_1"), pilot.equipment_for(eight, 1))
	assert_same(pilot.equipment_for(seven, 1, &"rank_3"), pilot.equipment_for(seven, 1))
	for pair: Array in [[&"rank_2", 4], [&"rank_3", 5]]:
		var offer := pilot.equipment_for(eight, 1, pair[0]).offer_of_quality(&"bronze", "pilot", &"warrior")
		assert_eq(V101RustEquipmentContent.tier_of(offer.template_id), pair[1])
