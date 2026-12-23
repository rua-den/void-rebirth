extends GutTest
## P1-WP08: 1% on the elite stream, eligibility, the alive cap (skip, never re-roll) and seeds.


func _spawn(area_id: StringName = &"area_02", archetype: StringName = &"grunt") -> ActorSpawn:
	return EnemyArchetypeContent.spawn(area_id, archetype, Vector2.ZERO, 1)


func _request(bypass: bool = false) -> SpawnRequest:
	var request := SpawnRequest.create(1, &"w1c0s0", &"grunt")
	request.bypass_cap = bypass
	return request


func _sequence(seed_value: int, count: int) -> Array[StringName]:
	var elites := ElitePromotion.new()
	elites.begin(seed_value, 1)
	var result: Array[StringName] = []
	for index: int in count:
		var spawn := _spawn()
		elites.promote(spawn, _request(), 0)
		result.append(spawn.elite_affix)
	return result


func test_one_percent_of_ten_thousand_spawns_is_within_binomial_99_percent_bounds() -> void:
	var drawn := _sequence(7, 10000)
	var total := drawn.size() - drawn.count(&"")
	# n=10000, p=0.01: mean 100, sigma 9.95, two-sided 99% = 74.4 .. 125.6.
	assert_between(total, 75, 125, "elites in 10000 spawns: %d" % total)
	for affix: StringName in EliteAffixes.AFFIX_IDS:
		assert_between(drawn.count(affix), total / 4, total * 3 / 4, "uniform pick of %s" % affix)


func test_same_seed_reproduces_and_another_seed_differs() -> void:
	assert_eq(_sequence(11, 2000), _sequence(11, 2000))
	assert_ne(_sequence(11, 2000), _sequence(12, 2000))


func test_bosses_adds_and_stock_area_01_rows_never_draw() -> void:
	var elites := ElitePromotion.new()
	elites.chance_bps = StatRegistry.BPS
	elites.begin(7, 1)
	var before := elites.stream_state()
	var add := _spawn(&"area_02", &"spitter")
	var boss := AreaBossContent.spawn(&"mire_matron", Vector2.ZERO, 1)
	var stock := V101W1BattleContent.enemy_spawn(&"grunt", Vector2.ZERO, 1)
	elites.promote(add, _request(true), 0)
	elites.promote(boss, _request(), 0)
	elites.promote(stock, _request(), 0)
	assert_eq([add.elite_affix, boss.elite_affix, stock.elite_affix], [&"", &"", &""])
	assert_eq(elites.stream_state(), before, "An ineligible spawn draws nothing.")
	elites.enabled = false
	elites.promote(_spawn(), _request(), 0)
	assert_eq(elites.stream_state(), before, "A disabled promotion draws nothing.")


func test_a_success_over_the_alive_cap_is_dropped_not_rerolled() -> void:
	var open := ElitePromotion.new()
	var full := ElitePromotion.new()
	for elites: ElitePromotion in [open, full]:
		elites.chance_bps = StatRegistry.BPS
		elites.begin(7, 1)
	assert_ne(open.draw(1), &"")
	assert_eq(full.draw(EliteAffixes.MAX_ALIVE), &"")
	assert_eq(full.stream_state(), open.stream_state(), "The cap consumes the same draws.")
	assert_eq(full.draw(0), open.draw(0), "The later spawn gets its own roll, not the skipped one.")
