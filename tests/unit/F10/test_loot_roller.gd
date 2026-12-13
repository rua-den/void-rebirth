extends GutTest
## D08 loot tables, D06 starter/boss rules, D11-d determinism.

var _content: LootContent
var _roller: LootRoller


func before_each() -> void:
	_content = LootContent.fixture()
	_roller = LootRoller.create(_content)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _expect(table: StringName, rolls: Array, ids: Array) -> void:
	for i: int in rolls.size():
		assert_eq(_roller.template_for_roll(table, rolls[i]), ids[i], "%s roll %d" % [table, rolls[i]])


func test_fixture_content_validates_against_catalog() -> void:
	assert_true(ItemCatalog.fixture().validate().is_valid())
	var result: ValidationResult = _content.validate(ItemCatalog.fixture())
	assert_true(result.is_valid(), result.summary())
	assert_eq(_content.table_total(&"tier1"), 9)
	assert_eq(_content.table_total(&"tier2"), 8)
	assert_eq(_content.table_total(&"tier3"), 9)
	assert_eq(_content.table_total(&"boss"), 3)


func test_tier1_boundaries() -> void:
	_expect(&"tier1", [1, 3, 4, 6, 7, 8, 9], [&"rusted_blade", &"rusted_blade", &"patched_hide", &"patched_hide", &"bone_charm", &"bone_charm", &"iron_falchion"])
	assert_eq(_roller.template_for_roll(&"tier1", 0), &"")
	assert_eq(_roller.template_for_roll(&"tier1", 10), &"")


func test_tier2_boundaries() -> void:
	_expect(&"tier2", [1, 2, 3, 4, 5, 6, 7, 8], [&"iron_falchion", &"iron_falchion", &"ironbound_mail", &"ironbound_mail", &"ember_sigil", &"ember_sigil", &"rusted_blade", &"patched_hide"])


func test_tier3_boundaries() -> void:
	_expect(&"tier3", [1, 2, 3, 4, 5, 6, 7, 8, 9], [&"warden_edge", &"warden_edge", &"hollow_plate", &"hollow_plate", &"void_shard", &"void_shard", &"iron_falchion", &"ironbound_mail", &"ember_sigil"])


func test_boss_boundaries() -> void:
	_expect(&"boss", [1, 2, 3], [&"warden_edge", &"hollow_plate", &"void_shard"])


func test_table_choice_by_wave() -> void:
	assert_eq(_roller.table_for_wave(1, false), &"tier1")
	assert_eq(_roller.table_for_wave(10, false), &"tier1")
	assert_eq(_roller.table_for_wave(11, false), &"tier2")
	assert_eq(_roller.table_for_wave(20, false), &"tier2")
	assert_eq(_roller.table_for_wave(21, false), &"tier3")
	assert_eq(_roller.table_for_wave(29, false), &"tier3")
	assert_eq(_roller.table_for_wave(20, true), &"tier3", "farm uses tier3 regardless of w")


func test_starter_drop_has_no_drop_roll_and_uses_tier1() -> void:
	var rng := _rng(7)
	var mirror := _rng(7)
	var result: LootRollResult = _roller.roll_normal(&"swarmer", 25, false, true, rng)
	assert_eq(result.source, LootRollResult.SOURCE_STARTER)
	assert_true(result.dropped)
	assert_eq(result.drop_roll, 0)
	assert_eq(result.table_id, &"tier1")
	assert_eq(result.draws_consumed, 1)
	assert_eq(result.pick_roll, mirror.randi_range(1, 9))
	assert_eq(rng.state, mirror.state, "exactly one draw")


func test_normal_roll_uses_drop_roll_then_pick() -> void:
	var rng := _rng(11)
	var mirror := _rng(11)
	var expected_drop: int = mirror.randi_range(1, 100)
	var result: LootRollResult = _roller.roll_normal(&"brute", 12, false, false, rng)
	assert_eq(result.drop_roll, expected_drop)
	assert_eq(result.dropped, expected_drop <= 30)
	if result.dropped:
		assert_eq(result.table_id, &"tier2")
		assert_eq(result.pick_roll, mirror.randi_range(1, 8))
		assert_eq(result.draws_consumed, 2)
	else:
		assert_eq(result.draws_consumed, 1)
		assert_eq(result.pick_roll, 0)
	assert_eq(rng.state, mirror.state)


func test_drop_rates_match_table_over_many_seeded_rolls() -> void:
	var rng := _rng(2024)
	var hits: Dictionary = {&"grunt": 0, &"swarmer": 0, &"brute": 0}
	for enemy: StringName in hits.keys():
		for i: int in 2000:
			if _roller.roll_normal(enemy, 1, false, false, rng).dropped:
				hits[enemy] += 1
	assert_almost_eq(float(hits[&"grunt"]) / 2000.0, 0.12, 0.03)
	assert_almost_eq(float(hits[&"swarmer"]) / 2000.0, 0.06, 0.03)
	assert_almost_eq(float(hits[&"brute"]) / 2000.0, 0.30, 0.04)


func test_boss_always_drops_boss_table() -> void:
	var rng := _rng(3)
	for i: int in 50:
		var result: LootRollResult = _roller.roll_boss(rng)
		assert_true(result.dropped)
		assert_eq(result.table_id, &"boss")
		assert_true([&"warden_edge", &"hollow_plate", &"void_shard"].has(result.template_id))
		assert_eq(result.drop_roll, 0)


func test_same_seed_same_sequence() -> void:
	var a := _rng(99)
	var b := _rng(99)
	for i: int in 40:
		var ra: LootRollResult = _roller.roll_normal(&"grunt", 5, false, false, a)
		var rb: LootRollResult = _roller.roll_normal(&"grunt", 5, false, false, b)
		assert_eq([ra.dropped, ra.template_id, ra.drop_roll, ra.pick_roll], [rb.dropped, rb.template_id, rb.drop_roll, rb.pick_roll])


func test_invalid_input_consumes_no_draws() -> void:
	var rng := _rng(5)
	var mirror := _rng(5)
	assert_eq(_roller.roll_normal(&"dragon", 1, false, false, rng).error, LootRollResult.ERROR_UNKNOWN_ENEMY_TYPE)
	assert_eq(_roller.roll_normal(&"grunt", 0, false, false, rng).error, LootRollResult.ERROR_INVALID_WAVE)
	assert_eq(_roller.roll_normal(&"grunt", 1, false, false, null).error, LootRollResult.ERROR_NO_RNG)
	assert_eq(_roller.roll_boss(null).error, LootRollResult.ERROR_NO_RNG)
	assert_eq(rng.state, mirror.state)
	assert_eq(LootRoller.create(null).roll_boss(rng).error, LootRollResult.ERROR_INVALID_CONTENT)


func test_invalid_content_is_reported() -> void:
	var bad := LootContent.fixture()
	bad.tables[&"boss"]["ids"] = [&"nope"]
	bad.tables[&"boss"]["weights"] = [0]
	bad.drop_pct_by_enemy[&"grunt"] = 0
	var result: ValidationResult = bad.validate(ItemCatalog.fixture())
	assert_true(result.has_code(ValidationResult.CODE_UNKNOWN_KIND))
	assert_true(result.has_code(ValidationResult.CODE_NOT_POSITIVE))
	assert_true(result.has_code(ValidationResult.CODE_OUT_OF_RANGE))
