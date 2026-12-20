extends GutTest

func test_area_01_uses_unchanged_stock_rows() -> void:
	var catalog := AreaCatalog.production()
	for wave: int in range(1, 30):
		var stock := WaveFixture.counts(wave)
		assert_eq(catalog.wave_counts(&"area_01", wave), {&"grunt": stock.x, &"swarmer": stock.y, &"brute": stock.z})
	assert_eq(catalog.wave_counts(&"area_01", 30), {&"hollow_warden": 1, &"swarmer": WaveFixture.BOSS_ESCORT_COUNT})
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
	assert_eq(catalog.wave_counts(&"area_03", 5).get(&"spitter"), 1)
	assert_eq(catalog.wave_counts(&"area_03", 6).get(&"spitter"), 1)
