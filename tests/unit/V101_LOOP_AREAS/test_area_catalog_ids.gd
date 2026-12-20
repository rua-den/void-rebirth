extends GutTest

func test_reserved_ids_and_population() -> void:
	var catalog := AreaCatalog.production()
	assert_not_null(catalog)
	assert_eq(catalog.areas.size(), 8)
	for index: int in AreaCatalog.AREA_IDS.size():
		assert_eq(catalog.areas[index].id, AreaCatalog.AREA_IDS[index])
	for index: int in 3:
		assert_true(catalog.areas[index].populated)
	for index: int in range(3, 8):
		assert_false(catalog.areas[index].populated)

func test_lookup_unknown_is_null() -> void:
	var catalog := AreaCatalog.production()
	assert_null(catalog.find(&"area_99"))
	assert_eq(catalog.wave_counts(&"area_99", 1), {})
