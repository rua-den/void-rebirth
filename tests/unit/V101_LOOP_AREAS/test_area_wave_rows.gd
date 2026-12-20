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
				expected[area.previous_archetype_id] = 0 if wave < 6 else mini(4, 1 + (wave - 6) / 6)
			assert_eq(catalog.wave_counts(area_id, wave), expected)
