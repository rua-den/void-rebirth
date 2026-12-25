extends GutTest

func test_reserved_ids_and_population() -> void:
	var catalog := AreaCatalog.production()
	assert_not_null(catalog)
	assert_eq(catalog.areas.size(), 8)
	for index: int in AreaCatalog.AREA_IDS.size():
		assert_eq(catalog.areas[index].id, AreaCatalog.AREA_IDS[index])
	for index: int in 6:
		assert_true(catalog.areas[index].populated)
	for index: int in range(6, 8):
		assert_false(catalog.areas[index].populated)

func test_lookup_unknown_is_null() -> void:
	var catalog := AreaCatalog.production()
	assert_null(catalog.find(&"area_99"))
	assert_eq(catalog.wave_counts(&"area_99", 1), {})

func test_unlock_levels_are_frozen() -> void:
	var catalog := AreaCatalog.production()
	assert_eq(catalog.find(&"area_01").level_min, 1)
	assert_eq(catalog.find(&"area_02").level_min, 10)
	assert_eq(catalog.find(&"area_03").level_min, 20)
	assert_eq(catalog.find(&"area_02").unlock_requires_area_id, &"area_01")
	assert_eq(catalog.find(&"area_03").unlock_requires_area_id, &"area_02")

func test_invalid_populated_rows_are_rejected() -> void:
	var catalog := AreaCatalog.production()
	var area := catalog.find(&"area_03")
	area.boss_id = &"unknown_boss"
	assert_false(catalog.validate().is_valid())
	area.boss_id = &"quarry_colossus"
	area.previous_archetype_id = &"missing_previous"
	assert_false(catalog.validate().is_valid())
	area.previous_archetype_id = &"spitter"
	area.roster.clear()
	assert_false(catalog.validate().is_valid())
	area.roster = [&"grunt", &"swarmer", &"brute", &"shieldbearer", &"spitter"]
	area.unlock_requires_area_id = &"area_01"
	assert_false(catalog.validate().is_valid())
	area.unlock_requires_area_id = &"area_02"
	area.roster[0] = &"wrong_row"
	assert_false(catalog.validate().is_valid())
	var reserved_catalog := AreaCatalog.production()
	var reserved := reserved_catalog.find(&"area_07")
	reserved.populated = true
	assert_false(reserved_catalog.validate().is_valid())

func test_unknown_rank_gate_is_rejected_on_foundation_area() -> void:
	var catalog := AreaCatalog.production()
	catalog.find(&"area_01").rank_gate = &"rank1"
	assert_false(catalog.validate().is_valid())

func test_rank_1_gate_is_rejected_on_foundation_area() -> void:
	var catalog := AreaCatalog.production()
	catalog.find(&"area_01").rank_gate = &"rank_1"
	assert_false(catalog.validate().is_valid())

func test_order_and_references_are_validated_independently() -> void:
	var swapped := AreaCatalog.production()
	swapped.areas[2].order = -100
	assert_false(swapped.validate().is_valid())
	var wrong_shell := AreaCatalog.production()
	wrong_shell.find(&"area_02").arena_shell_id = &"other_shell"
	assert_false(wrong_shell.validate().is_valid())
	var wrong_rule := AreaCatalog.production()
	wrong_rule.find(&"area_03").composition_rule_id = &"area_02_formula"
	assert_false(wrong_rule.validate().is_valid())
	var missing_tier := AreaCatalog.production()
	missing_tier.find(&"area_01").item_tier_rule.clear()
	assert_false(missing_tier.validate().is_valid())


func test_cinder_requires_rank_one_quarry_clear_and_level_thirty() -> void:
	var catalog := AreaCatalog.live()
	var area := catalog.find(&"area_04")
	assert_eq(area.display_name, "Cinder Steppe")
	assert_eq([area.rank_gate, area.unlock_min_level, area.unlock_requires_area_id], [&"rank_1", 30, &"area_03"])
	assert_eq([area.enemy_cap, area.farm_wave, area.boss_wave, area.final_wave], [14, 15, 21, 21])
	assert_eq([area.miniboss_id, area.miniboss_wave, area.boss_id], [&"coal_warden", 10, &"ember_khan"])
	assert_eq(area.item_tier_at_wave(1), 2)
	assert_eq(area.item_tier_at_wave(21), 2)
	assert_eq(area.item_tier_at_wave(22), 0)
	assert_true(area.playable)
	assert_true(catalog.find(&"area_05").playable)
	assert_true(catalog.find(&"area_06").playable)
	assert_false(catalog.find(&"area_07").playable)
	area.rank_gate = &"base"
	assert_false(catalog.validate().is_valid())


func test_abbey_requires_rank_one_ember_clear_level_forty() -> void:
	var catalog := AreaCatalog.live()
	var area := catalog.find(&"area_05")
	assert_eq(area.display_name, "Drowned Abbey")
	assert_eq([area.rank_gate, area.unlock_min_level, area.unlock_requires_area_id], [&"rank_1", 40, &"area_04"])
	assert_eq([area.enemy_cap, area.farm_wave, area.boss_wave, area.final_wave], [14, 15, 21, 21])
	assert_eq([area.miniboss_id, area.miniboss_wave, area.boss_id], [&"drowned_prior", 10, &"abbess_of_tides"])
	assert_eq(AreaCatalog.miniboss_display_name(area.miniboss_id), "Drowned Prior")
	assert_eq(AreaCatalog.first_clear_currency(area.id), Vector2i(2000, 400))
	for wave: int in range(1, 22):
		assert_eq(area.item_tier_at_wave(wave), 2)
	assert_eq(area.item_tier_at_wave(22), 0)
	assert_true(catalog.find(&"area_06").populated)
	assert_false(catalog.find(&"area_07").populated)
	area.miniboss_id = &"coal_warden"
	assert_false(catalog.validate().is_valid())


func test_rust_requires_rank_one_abbess_and_level_fifty_with_tier_boundary() -> void:
	var catalog := AreaCatalog.live()
	var area := catalog.find(&"area_06")
	assert_eq(area.display_name, "Rust Labyrinth")
	assert_eq([area.rank_gate, area.unlock_min_level, area.unlock_requires_area_id], [&"rank_1", 50, &"area_05"])
	assert_eq([area.enemy_cap, area.farm_wave, area.boss_wave, area.final_wave], [14, 15, 21, 21])
	assert_eq([area.miniboss_id, area.miniboss_wave, area.boss_id], [&"iron_bailiff", 10, &"gearwright"])
	assert_eq(AreaCatalog.miniboss_display_name(area.miniboss_id), "Iron Bailiff")
	assert_eq(AreaCatalog.first_clear_currency(area.id), Vector2i(3000, 600))
	assert_eq([area.hp_mult_bps, area.atk_mult_bps, area.def_add, area.xp_mult_bps, area.currency_mult_bps],
		[130000, 68000, 16, 42000, 60000])
	for wave: int in range(1, 22):
		assert_eq(area.item_tier_at_wave(wave), 2 if wave < 10 else 3)
	assert_eq(area.item_tier_at_wave(22), 0)
	assert_false(catalog.find(&"area_07").populated)
	area.item_tier_rule = [{"from_wave": 1, "tier": 3}]
	assert_false(catalog.validate().is_valid())


func test_six_areas_have_fifteen_independent_ordinary_roles_and_three_minibosses() -> void:
	var catalog := AreaCatalog.live()
	var ordinary: Dictionary = {}
	var bosses: Dictionary = {}
	var minibosses: Dictionary = {}
	for area: AreaDefinition in catalog.areas:
		if not area.populated:
			continue
		for id: StringName in area.roster:
			ordinary[id] = true
		bosses[area.boss_id] = true
		if area.miniboss_id != &"":
			minibosses[area.miniboss_id] = true
	assert_eq([ordinary.size(), bosses.size(), minibosses.size()], [15, 6, 3])
	assert_does_not_have(ordinary.keys(), &"splitter_child")
	for id: StringName in bosses:
		assert_does_not_have(ordinary.keys(), id)
	for id: StringName in minibosses:
		assert_does_not_have(ordinary.keys(), id)
