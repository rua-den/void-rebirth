extends GutTest
## Area kill awards, currency multipliers and size groups (EXT-43/49/57).


func test_area_exp_tables_round_half_up_and_area_01_is_unchanged() -> void:
	var stock := ExpFixtureData.w1_table()
	var first := ExpFixtureData.area_table(&"area_01")
	assert_eq([first.label, first.base_exp, first.boss_exp], [stock.label, stock.base_exp, stock.boss_exp])
	var marsh := ExpFixtureData.area_table(&"area_02")
	assert_eq(marsh.base_exp, {&"grunt": 120, &"swarmer": 120, &"brute": 180, &"spitter": 144})
	assert_eq(marsh.boss_exp, {&"mire_matron": 4800})
	var quarry := ExpFixtureData.area_table(&"area_03")
	assert_eq(quarry.base_exp, {&"grunt": 180, &"swarmer": 180, &"brute": 270, &"shieldbearer": 270, &"spitter": 216})
	assert_eq(quarry.boss_exp, {&"quarry_colossus": 7200})
	for table: LevelingTable in [marsh, quarry]:
		assert_true(table.validate().is_valid())
		assert_eq([table.max_level, table.threshold_constant], [stock.max_level, stock.threshold_constant])
	var cinder := ExpFixtureData.area_table(&"area_04")
	assert_true(cinder.validate().is_valid())
	assert_eq(cinder.base_exp[&"splitter_child"], cinder.base_exp[&"swarmer"])
	assert_gt(cinder.base_exp[&"coal_warden"], 0)
	assert_eq(cinder.boss_exp, {&"ember_khan": 12000})
	var abbey := ExpFixtureData.area_table(&"area_05")
	assert_true(abbey.validate().is_valid())
	assert_eq(abbey.base_exp[&"splitter_child"], abbey.base_exp[&"swarmer"])
	assert_eq(abbey.base_exp[&"totem"], 540)
	assert_gt(abbey.base_exp[&"drowned_prior"], 0)
	assert_eq(abbey.boss_exp, {&"abbess_of_tides": 14400})
	var rust := ExpFixtureData.area_table(&"area_06")
	assert_true(rust.validate().is_valid())
	assert_gt(rust.base_exp[&"charger"], 0)
	assert_gt(rust.base_exp[&"turret"], 0)
	assert_gt(rust.base_exp[&"iron_bailiff"], 0)
	assert_eq(rust.boss_exp, {&"gearwright": 16800})
	assert_eq(ExpFixtureData.area_table(&"area_07").boss_exp, {&"weeping_stag": 19200})
	assert_eq(ExpFixtureData.area_table(&"area_08").boss_exp, {&"herald_of_the_void": 21600})
	assert_null(ExpFixtureData.area_table(&"area_09"))


func test_full_area_02_conquest_pays_404_4_xp() -> void:
	var content := AreaRunContent.for_area(&"area_02")
	var total := 0
	for wave: int in range(1, 21):
		for entry: WaveEntry in content.ordinary_entries(wave, 0):
			total += content.leveling_table.base_exp[entry.profile_id]
	assert_eq(total, 40440)


func test_size_groups_cover_every_archetype_and_boss() -> void:
	var groups := {&"grunt": &"small", &"swarmer": &"small", &"spitter": &"small", &"brute": &"large",
		&"shieldbearer": &"large", &"hollow_warden": &"boss", &"mire_matron": &"boss",
		&"quarry_colossus": &"boss", &"totem": &"large", &"drowned_prior": &"large", &"abbess_of_tides": &"boss",
		&"turret": &"large", &"iron_bailiff": &"large", &"gearwright": &"boss"}
	for id: StringName in groups:
		assert_eq(V101W2EquipmentRewards.group_for_enemy(id), groups[id], String(id))


func test_currency_amounts_scale_from_the_same_draw() -> void:
	var seen := {}
	for index: int in 400:
		var claim := RewardEntitlementKey.create(&"char_1", 1, StringName("w1c0s%d" % index))
		for group: StringName in [V101CurrencyRoll.SMALL, V101CurrencyRoll.LARGE, V101CurrencyRoll.BOSS]:
			var stock := V101CurrencyRoll.roll(group, 99, claim)
			var marsh := V101CurrencyRoll.roll(group, 99, claim, 16000)
			var quarry := V101CurrencyRoll.roll(group, 99, claim, 25000)
			var abbey := V101CurrencyRoll.roll(group, 99, claim, 45000)
			var rust := V101CurrencyRoll.roll(group, 99, claim, 60000)
			assert_eq(marsh.gold, (stock.gold * 16000 + 5000) / 10000)
			assert_eq(marsh.cogs, (stock.cogs * 16000 + 5000) / 10000)
			assert_eq(quarry.gold, (stock.gold * 25000 + 5000) / 10000)
			if marsh.gold > 0:
				seen[group] = [mini(seen.get(group, [999, 0])[0], marsh.gold), maxi(seen.get(group, [999, 0])[1], marsh.gold)]
	# EXT-57 area 02 ranges.
	assert_eq(seen[V101CurrencyRoll.SMALL], [2, 5])
	assert_eq(seen[V101CurrencyRoll.LARGE], [3, 8])
	assert_between(seen[V101CurrencyRoll.BOSS][0], 160, 240)
	assert_between(seen[V101CurrencyRoll.BOSS][1], 160, 240)
