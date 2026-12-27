extends GutTest
## Area 02/03 composition, counts, interleave order, caps and edges (EXT-44).


func _count(entries: Array[WaveEntry], profile: StringName) -> int:
	return entries.filter(func(entry: WaveEntry) -> bool: return entry.profile_id == profile).size()


func test_area_02_counts_follow_the_formula_for_every_wave() -> void:
	var content := AreaRunContent.for_area(&"area_02")
	var totals := {&"grunt": 0, &"swarmer": 0, &"brute": 0, &"spitter": 0}
	for wave: int in range(1, 21):
		var entries := content.ordinary_entries(wave, 0)
		var expected := {&"grunt": 3 + wave / 2, &"swarmer": 0 if wave < 4 else (wave - 2) / 2,
			&"brute": 0 if wave < 8 else 1 + (wave - 8) / 5,
			&"spitter": 0 if wave < 3 else mini(5, 1 + (wave - 3) / 4)}
		for profile: StringName in expected:
			assert_eq(_count(entries, profile), expected[profile], "wave %d %s" % [wave, profile])
			totals[profile] += expected[profile]
		assert_eq(entries.size(), expected.values().reduce(func(a: int, b: int) -> int: return a + b, 0))
	assert_eq(totals, {&"grunt": 160, &"swarmer": 81, &"brute": 24, &"spitter": 50})


func test_area_03_adds_previous_spitters_and_caps_shieldbearers() -> void:
	var content := AreaRunContent.for_area(&"area_03")
	for wave: int in range(1, 21):
		var entries := content.ordinary_entries(wave, 0)
		assert_eq(_count(entries, &"shieldbearer"), 0 if wave < 3 else mini(4, 1 + (wave - 3) / 4), "wave %d" % wave)
		assert_eq(_count(entries, &"spitter"), 0 if wave < 6 else mini(5, 1 + (wave - 6) / 6), "wave %d" % wave)
	var farm := content.ordinary_entries(15, 1)
	assert_eq([_count(farm, &"grunt"), _count(farm, &"swarmer"), _count(farm, &"brute"),
		_count(farm, &"shieldbearer"), _count(farm, &"spitter")], [10, 6, 2, 4, 2])


func test_interleave_order_ids_edges_and_scaling() -> void:
	var entries := AreaRunContent.for_area(&"area_03").ordinary_entries(8, 2)
	# grunt 7, shieldbearer 2, swarmer 3, spitter 1, brute 1 in round-robin order.
	var names: Array[StringName] = []
	for entry: WaveEntry in entries:
		names.append(entry.profile_id)
	assert_eq(names, [&"grunt", &"shieldbearer", &"swarmer", &"spitter", &"brute",
		&"grunt", &"shieldbearer", &"swarmer", &"grunt", &"swarmer",
		&"grunt", &"grunt", &"grunt", &"grunt"] as Array[StringName])
	for index: int in entries.size():
		assert_eq(entries[index].spawn_id, SpawnRequest.make_id(8, 2, index))
		assert_eq(entries[index].edge, index % 4)
		assert_eq(entries[index].t, -1.0)
		assert_eq(entries[index].scale_wave, 8)


func test_area_01_has_no_interleave_order_and_unknown_areas_no_content() -> void:
	var catalog := AreaCatalog.production()
	assert_eq(catalog.wave_order(&"area_01"), [] as Array[StringName])
	assert_true(AreaRunContent.for_area(&"area_01").is_stock())
	assert_not_null(AreaRunContent.for_area(&"area_05"))
	assert_not_null(AreaRunContent.for_area(&"area_06"))
	assert_not_null(AreaRunContent.for_area(&"area_07"))
	assert_not_null(AreaRunContent.for_area(&"area_08"))
	assert_null(AreaRunContent.for_area(&"area_09"))
	assert_null(AreaRunContent.for_area(&"nowhere"))


func test_caps_and_final_waves_come_from_the_catalog() -> void:
	for row: Array in [[&"area_01", 10, 30, 20], [&"area_02", 12, 21, 15], [&"area_03", 12, 21, 15], [&"area_04", 14, 21, 15], [&"area_05", 14, 21, 15], [&"area_06", 14, 21, 15], [&"area_07", 14, 21, 15], [&"area_08", 14, 21, 15]]:
		var area := AreaRunContent.for_area(row[0]).area
		assert_eq([area.enemy_cap, area.final_wave, area.farm_wave], [row[1], row[2], row[3]])
