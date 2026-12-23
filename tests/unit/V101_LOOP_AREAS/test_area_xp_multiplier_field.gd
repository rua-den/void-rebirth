extends GutTest

func test_frozen_xp_multipliers_are_bps() -> void:
	var catalog := AreaCatalog.production()
	assert_eq(catalog.find(&"area_01").xp_mult_bps, 10000)
	assert_eq(catalog.find(&"area_02").xp_mult_bps, 12000)
	assert_eq(catalog.find(&"area_03").xp_mult_bps, 18000)
