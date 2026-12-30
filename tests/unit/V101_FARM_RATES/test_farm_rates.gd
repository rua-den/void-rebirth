extends GutTest

const Rates := preload("res://game/application/farm/farm_rates.gd")


func test_threshold_example_and_clock_boundaries() -> void:
	var rate := Rates.sample(2400, 180, 16092, 92, 21)
	assert_eq(rate, {"xp_x100": 6237, "gold": 35, "cogs": 8})
	for seconds in [-10, 0, 59]:
		assert_eq(Rates.quote(rate, seconds), {"xp_x100": 0, "gold": 0, "cogs": 0})
	assert_eq(Rates.quote(rate, 60), {"xp_x100": 11226, "gold": 63, "cogs": 14})
	assert_eq(Rates.quote(rate, 3600), {"xp_x100": 673596, "gold": 3780, "cogs": 864})
	assert_eq(Rates.quote(rate, 14399), {"xp_x100": 2694196, "gold": 15118, "cogs": 3455})
	for seconds in [14400, 14401, 259200]:
		assert_eq(Rates.quote(rate, seconds), {"xp_x100": 2694384, "gold": 15120, "cogs": 3456})


func test_rolling_medians_never_mix_areas_and_break_ties_in_catalog_order() -> void:
	var window := []
	for value in [50, 20, 40, 10]:
		window = Rates.append(window, Rates.sample(820, 180, value, 70 - value, 1))
	assert_eq(Rates.best({"area_01": window}), {})
	var full := Rates.append(window, Rates.sample(820, 180, 30, 100, 1))
	assert_eq(window.size(), 4)
	var rich := Rates.sample(820, 180, 30, 900, 91)
	var windows := {"area_02": [rich, rich, rich, rich, rich], "area_01": full}
	assert_eq(Rates.best(windows), {"area": "area_01", "rate": {"xp_x100": 30, "gold": 50, "cogs": 1}})
	windows.area_01 = Rates.append(full, Rates.sample(820, 180, 5, 20, 8))
	assert_eq(windows.area_01.size(), 5)
	assert_eq(Rates.best(windows), {"area": "area_02", "rate": rich})
	assert_eq(full[0].xp_x100, 50)


func test_corrupt_or_incomplete_samples_and_large_products() -> void:
	for rest in [0, 179, 181, 360]:
		assert_eq(Rates.sample(820, rest, 5, 0, 0), {})
	assert_eq(Rates.sample(0, 180, 1, 1, 1), {})
	assert_eq(Rates.sample(820, 180, 0, -1, 0), {})
	assert_eq(Rates.best({"area_09": []}), {})
	assert_eq(Rates.best({"area_01": [null]}), {})
	assert_eq(Rates.best({"area_01": [{"xp_x100": true, "gold": 0, "cogs": 0}]}), {})
	assert_eq(Rates.sample(1, 180, Rates.LIMIT, 0, 0), {})
	var maximum := Rates.sample(820, 180, Rates.LIMIT, 0, 0)
	assert_eq(Rates.quote(maximum, 14401).xp_x100, Rates.LIMIT * 432)
