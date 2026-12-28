extends GutTest
## W3-02 (V101-D46, D48): five classes, three families each, resource rows and core passives.

const CLASS_IDS: Array[StringName] = [&"warrior", &"archer", &"wizard", &"brawler", &"assassin"]
const FAMILIES: Dictionary = {
	&"warrior": [&"sword", &"saber", &"hammer"],
	&"archer": [&"slingshot", &"bow", &"crossbow"],
	&"wizard": [&"wand", &"rod", &"spellbook"],
	&"brawler": [&"gloves", &"knuckle_dusters", &"claws"],
	&"assassin": [&"dagger", &"curved_sword", &"dual_blades"],
}
const KEYS: Array[String] = [
	"resource_id", "capacity_x100", "initial_x100", "regen_x100", "regen_interval_ticks",
	"gain_hit_dealt_x100", "gain_hit_taken_x100", "gain_kill_x100", "gain_combo_x100",
	"combo_window_ticks", "gain_behind_x100", "loss_hit_taken_bps", "gain_delivery_kind",
]
# class -> [resource id, initial, regen per 30 ticks, the other non-zero keys] (V101-D46).
const ROWS: Dictionary = {
	&"warrior": [&"rage", 0, 100, {"gain_hit_dealt_x100": 600, "gain_hit_taken_x100": 400}],
	&"archer": [&"focus", 10000, 300, {"gain_hit_dealt_x100": 200,
		"gain_delivery_kind": &"projectile", "loss_hit_taken_bps": 5000}],
	&"wizard": [&"mana", 10000, 400, {"gain_kill_x100": 1000}],
	&"brawler": [&"chi", 0, 100, {"gain_combo_x100": 800, "combo_window_ticks": 60,
		"gain_delivery_kind": &"melee"}],
	&"assassin": [&"energy", 10000, 500, {"gain_behind_x100": 1500}],
}


func test_five_classes_with_three_families_each_cover_all_fifteen() -> void:
	assert_eq(V101ClassCatalog.class_ids(), CLASS_IDS)
	var seen: Dictionary = {}
	for class_id: StringName in CLASS_IDS:
		assert_true(V101ClassCatalog.has_class(class_id))
		assert_eq(V101ClassCatalog.families(class_id), Array(FAMILIES[class_id], TYPE_STRING_NAME, &"", null))
		for family: StringName in V101ClassCatalog.families(class_id):
			assert_eq(V101ItemTemplate.FAMILY_CLASSES[family], class_id)
			seen[family] = true
	assert_eq(seen.size(), 15)


func test_resource_rows_carry_the_shared_keys_and_d46_values() -> void:
	assert_eq(V101ClassCatalog.RESOURCE_KEYS.size(), KEYS.size())
	for class_id: StringName in CLASS_IDS:
		var row := V101ClassCatalog.resource_row(class_id)
		assert_eq(row.size(), KEYS.size(), String(class_id))
		var expected: Array = ROWS[class_id]
		var others: Dictionary = expected[3]
		for key: String in KEYS:
			var want: Variant = others.get(key, &"" if key == "gain_delivery_kind" else 0)
			match key:
				"resource_id": want = expected[0]
				"capacity_x100": want = 10000
				"initial_x100": want = expected[1]
				"regen_x100": want = expected[2]
				"regen_interval_ticks": want = 30
			assert_true(row.has(StringName(key)), "%s.%s" % [class_id, key])
			assert_eq(typeof(row.get(StringName(key))), typeof(want), "%s.%s type" % [class_id, key])
			assert_eq(row.get(StringName(key)), want, "%s.%s" % [class_id, key])


func test_rows_and_profiles_are_detached() -> void:
	var row := V101ClassCatalog.resource_row(&"warrior")
	row[&"regen_x100"] = 999
	assert_eq(V101ClassCatalog.resource_row(&"warrior")[&"regen_x100"], 100)
	var profile := V101ClassCatalog.profile(&"warrior")
	profile.base.max_hp = 1
	profile.promoted_growth_x2.max_hp = 1
	assert_eq(V101ClassCatalog.profile(&"warrior").base.max_hp, 220)
	assert_eq(V101ClassCatalog.profile(&"warrior").promoted_growth_x2.max_hp, 28)
	V101ClassCatalog.core_contributions(&"warrior")[0].value = 1
	assert_eq(V101ClassCatalog.core_contributions(&"warrior")[0].value, 500)


func test_core_passives_are_typed_rows() -> void:
	var expected: Dictionary = {
		&"warrior": [&"warrior_iron_will", [[&"max_hp", &"percent_bps", 500]]],
		&"archer": [&"archer_steady_aim",
			[[&"projectile_speed", &"flat", 300], [&"physical_atk", &"percent_bps", 300]]],
		&"wizard": [&"wizard_arcane_mind", [[&"magic_atk", &"percent_bps", 500]]],
		&"brawler": [&"brawler_iron_body", [[&"max_hp", &"percent_bps", 600]]],
		&"assassin": [&"assassin_shadow_instinct", []],
	}
	for class_id: StringName in CLASS_IDS:
		assert_eq(V101ClassCatalog.core_passive_id(class_id), expected[class_id][0])
		var rows: Array = []
		for row: TypedStatContribution in V101ClassCatalog.core_contributions(class_id):
			assert_eq(row.source_id, expected[class_id][0])
			assert_true(row.validate("core").is_valid())
			rows.append([row.stat_id, row.modifier_kind, row.value])
		assert_eq(rows, expected[class_id][1], String(class_id))


func test_only_the_assassin_core_affects_allocated_primaries() -> void:
	for class_id: StringName in CLASS_IDS:
		var terms := V101ClassCatalog.primary_core_terms(class_id)
		if class_id != &"assassin":
			assert_eq(terms.size(), 0, String(class_id))
			continue
		assert_eq(terms.size(), 1)
		assert_eq(terms[0].attribute_id, &"agi")
		assert_eq(terms[0].percent_bps, 500)


func test_core_rows_resolve_through_the_one_calculator() -> void:
	var diag := ValidationResult.new()
	var warrior := StatCalculator.calculate_v101(V101ClassCatalog.profile(&"warrior"), 30,
		V101ClassCatalog.core_contributions(&"warrior"), diag)
	var archer := StatCalculator.calculate_v101(V101ClassCatalog.profile(&"archer"), 30,
		V101ClassCatalog.core_contributions(&"archer"), diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(warrior.max_hp, 474, "floor(452 * 1.05)")
	assert_eq(archer.physical_atk, 132, "floor(129 * 1.03)")
	assert_eq(archer.projectile_speed, 10300)


func test_unknown_class_yields_nothing() -> void:
	for class_id: StringName in [&"base", &"mage", &""]:
		assert_false(V101ClassCatalog.has_class(class_id))
		assert_eq(V101ClassCatalog.families(class_id).size(), 0)
		assert_eq(V101ClassCatalog.resource_row(class_id), {})
		assert_null(V101ClassCatalog.profile(class_id))
		assert_eq(V101ClassCatalog.core_passive_id(class_id), &"")
		assert_eq(V101ClassCatalog.core_contributions(class_id).size(), 0)
		assert_eq(V101ClassCatalog.primary_core_terms(class_id).size(), 0)


func test_shadow_instinct_adds_to_dagger_before_scaling_once() -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_owner_kit(diag)
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 30, &"base"))
	var rules := AttributeScalingRule.family_rules(&"dagger")
	var zero := policy.compile_loadout(&"dagger", 30, allocation, [], [], rules, diag, null, &"assassin")
	assert_eq(zero.primary.value_q(&"agi"), 0)
	assert_true(allocation.allocate(&"agi", 20))
	var base := policy.compile_loadout(&"dagger", 30, allocation, [], [], rules, diag)
	var assassin := policy.compile_loadout(&"dagger", 30, allocation, [], [], rules, diag, null, &"assassin")
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(base.primary.value_q(&"agi"), 210000)
	assert_eq(assassin.primary.value_q(&"agi"), 220000)
	assert_gt(assassin.final_stats.physical_atk, base.final_stats.physical_atk)
	assert_eq(allocation.points(&"agi"), 20)
	var term := EffectivePrimarySnapshot.PassiveTerm.create(&"agi", 500)
	assert_null(EffectivePrimarySnapshot.from_allocation(allocation, &"dagger", &"dagger", [], diag, [term, term]))
	assert_false(diag.is_valid())
