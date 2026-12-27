extends GutTest

func test_area_01_uses_unchanged_stock_rows() -> void:
	var catalog := AreaCatalog.production()
	for wave: int in range(1, 30):
		var stock := WaveFixture.counts(wave)
		assert_eq(catalog.wave_counts(&"area_01", wave), {&"grunt": stock.x, &"swarmer": stock.y, &"brute": stock.z})
	assert_eq(catalog.wave_counts(&"area_01", 30), {&"hollow_warden": 1, &"grunt": WaveFixture.BOSS_ESCORT_COUNT})
	assert_eq(catalog.farm_counts(&"area_01"), catalog.wave_counts(&"area_01", WaveFixture.FARM_WAVE))

func test_area_02_and_03_have_twenty_ordinary_and_boss_wave() -> void:
	var catalog := AreaCatalog.production()
	for area_id: StringName in [&"area_02", &"area_03"]:
		for wave: int in range(1, 21):
			assert_false(catalog.wave_counts(area_id, wave).is_empty())
		assert_eq(catalog.wave_counts(area_id, 21).size(), 1)
		assert_eq(catalog.wave_counts(area_id, 21).values()[0], 1)
		assert_false(catalog.farm_counts(area_id).is_empty())

func test_area_formula_boundaries() -> void:
	var catalog := AreaCatalog.production()
	assert_eq(catalog.wave_counts(&"area_02", 2).get(&"spitter"), 0)
	assert_eq(catalog.wave_counts(&"area_02", 3).get(&"spitter"), 1)
	assert_eq(catalog.wave_counts(&"area_03", 5).get(&"spitter"), 0)
	assert_eq(catalog.wave_counts(&"area_03", 6).get(&"spitter"), 1)

func test_new_rows_match_formula_for_every_wave() -> void:
	var catalog := AreaCatalog.production()
	for area_id: StringName in [&"area_02", &"area_03"]:
		var area := catalog.find(area_id)
		for wave: int in range(1, 21):
			var stock := WaveFixture.counts(wave)
			var expected := {&"grunt": stock.x, &"swarmer": stock.y, &"brute": stock.z}
			var cap := 5 if area.new_archetype_id == &"spitter" else 4
			expected[area.new_archetype_id] = 0 if wave < 3 else mini(cap, 1 + (wave - 3) / 4)
			if area.previous_archetype_id != &"":
				expected[area.previous_archetype_id] = 0 if wave < 6 else mini(5, 1 + (wave - 6) / 6)
			assert_eq(catalog.wave_counts(area_id, wave), expected)


func test_cinder_replaces_large_slots_and_never_repeats_miniboss_in_farm() -> void:
	var catalog := AreaCatalog.production()
	var order := catalog.wave_order(&"area_04")
	var areas_seen: Dictionary = {}
	for wave: int in range(1, 21):
		var expected := WaveFixture.area_counts(wave, &"splitter", &"shieldbearer", 4, 4)
		var counts := catalog.wave_counts(&"area_04", wave)
		var total := 0
		var scheduled := 0
		for id: StringName in expected:
			total += int(expected[id])
		for id: StringName in counts:
			assert_has(order, id)
			assert_gte(int(counts[id]), 0)
			scheduled += int(counts[id])
			if counts[id] > 0 and not areas_seen.has(id):
				areas_seen[id] = wave
		assert_eq(scheduled, total, "wave %d spawn budget" % wave)
		assert_eq(int(counts.get(&"coal_warden", 0)), 1 if wave == 10 else 0)
	assert_eq(areas_seen[&"splitter"], 3)
	assert_eq(areas_seen[&"cinder_bomber"], 8)
	assert_eq(areas_seen[&"ash_caller"], 12)
	assert_eq(catalog.wave_counts(&"area_04", 21), {&"ember_khan": 1})
	assert_eq(catalog.farm_counts(&"area_04"), catalog.wave_counts(&"area_04", 15))
	assert_does_not_have(catalog.farm_counts(&"area_04").keys(), &"coal_warden")


func test_abbey_stages_three_roles_with_two_totems_and_keeps_the_spawn_budget() -> void:
	var catalog := AreaCatalog.production()
	var order := catalog.wave_order(&"area_05")
	var first_seen: Dictionary = {}
	for wave: int in range(1, 21):
		var expected := WaveFixture.area_counts(wave, &"totem", &"splitter", 2, 4)
		var actual := catalog.wave_counts(&"area_05", wave)
		assert_eq(actual.values().reduce(func(a: int, b: int) -> int: return a + b, 0),
			expected.values().reduce(func(a: int, b: int) -> int: return a + b, 0), "wave %d budget" % wave)
		assert_eq(actual[&"totem"], expected[&"totem"], "Totem cap")
		for id: StringName in actual:
			assert_has(order, id)
			assert_gte(int(actual[id]), 0)
			if int(actual[id]) > 0 and not first_seen.has(id):
				first_seen[id] = wave
		assert_eq(int(actual.get(&"drowned_prior", 0)), 1 if wave == 10 else 0)
	assert_eq([first_seen[&"totem"], first_seen[&"splitter"], first_seen[&"bell_ringer"], first_seen[&"undertow"]], [3, 6, 8, 12])
	assert_eq(catalog.wave_counts(&"area_05", 21), {&"abbess_of_tides": 1})
	assert_eq(catalog.farm_counts(&"area_05"), catalog.wave_counts(&"area_05", 15))
	assert_does_not_have(catalog.farm_counts(&"area_05").keys(), &"drowned_prior")
	assert_eq(catalog.wave_counts(&"area_09", 1), {})


func test_rust_stages_four_roles_and_preserves_large_budget_with_miniboss_only_on_ten() -> void:
	var catalog := AreaCatalog.production()
	var order := catalog.wave_order(&"area_06")
	var first_seen: Dictionary = {}
	for wave: int in range(1, 21):
		var expected := WaveFixture.area_counts(wave, &"charger", &"totem", 3, 2)
		var actual := catalog.wave_counts(&"area_06", wave)
		assert_eq(actual.values().reduce(func(a: int, b: int) -> int: return a + b, 0),
			expected.values().reduce(func(a: int, b: int) -> int: return a + b, 0), "wave %d budget" % wave)
		assert_eq(actual[&"charger"], int(expected[&"charger"]) - (1 if wave >= 12 else 0))
		assert_eq(actual[&"totem"], int(expected[&"totem"]) - (1 if wave >= 14 else 0))
		for id: StringName in actual:
			assert_has(order, id)
			assert_gte(int(actual[id]), 0)
			if int(actual[id]) > 0 and not first_seen.has(id):
				first_seen[id] = wave
		assert_eq(int(actual.get(&"iron_bailiff", 0)), 1 if wave == 10 else 0)
	assert_eq([first_seen[&"charger"], first_seen[&"totem"], first_seen[&"riveter"],
		first_seen[&"vent_keeper"], first_seen[&"turret"]], [3, 6, 8, 12, 14])
	assert_eq(catalog.wave_counts(&"area_06", 21), {&"gearwright": 1})
	assert_eq(catalog.farm_counts(&"area_06"), catalog.wave_counts(&"area_06", 15))
	assert_does_not_have(catalog.farm_counts(&"area_06").keys(), &"iron_bailiff")
	assert_eq(catalog.wave_counts(&"area_09", 1), {})


func test_canopy_and_threshold_match_all_authored_wave_budgets() -> void:
	var catalog := AreaCatalog.live()
	var budgets := [3, 4, 5, 7, 7, 10, 11, 14, 14, 16, 17, 20, 21, 23, 24, 26, 26, 30, 30, 32]
	for id: StringName in [&"area_07", &"area_08"]:
		var area := catalog.find(id)
		var order := catalog.wave_order(id)
		assert_eq(order.size(), 6)
		var totals := [0, 0, 0, 0, 0, 0]
		for wave: int in range(1, 21):
			var row := catalog.wave_counts(id, wave)
			var count := 0
			for i: int in order.size():
				var n := int(row.get(order[i], 0))
				totals[i] += n
				count += n
			assert_eq(count, budgets[wave - 1], "%s wave %d" % [id, wave])
			assert_eq(int(row.get(area.miniboss_id, 0)), int(wave == 10))
			assert_eq(area.item_tier_at_wave(wave), 3)
		assert_eq(totals, [160, 48, 81, 27, 23, 1])
		assert_eq(catalog.wave_counts(id, 21), {area.boss_id: 1})
		assert_eq(catalog.farm_counts(id), catalog.wave_counts(id, 15))
		assert_eq(catalog.wave_counts(id, 22), {})
