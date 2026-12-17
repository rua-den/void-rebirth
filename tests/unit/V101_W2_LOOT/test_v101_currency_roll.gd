extends GutTest
## Pinned Python hashlib SHA-256 vectors, not outputs recycled from this class.

const MAX_SAFE: int = 9007199254740991


func _key(character: StringName = &"char_1", attempt: int = 7,
		spawn: StringName = &"w21c0s1") -> RewardEntitlementKey:
	return RewardEntitlementKey.create(character, attempt, spawn)


func _check(group: StringName, run_seed: int, claim: RewardEntitlementKey, expected: Vector2i) -> void:
	var result := V101CurrencyRoll.roll(group, run_seed, claim)
	assert_eq(result.error, &"")
	assert_eq(Vector2i(result.gold, result.cogs), expected,
		"%s %d %s" % [group, run_seed, claim.to_string_key()])


func test_independent_golden_vectors_include_group_and_identity_boundaries() -> void:
	_check(&"small", 0, _key(), Vector2i(0, 0))
	_check(&"medium", 0, _key(), Vector2i(2, 2))
	_check(&"large", 0, _key(), Vector2i(2, 2))
	_check(&"boss", 0, _key(), Vector2i(120, 35))
	_check(&"boss", 1, _key(), Vector2i(149, 38))
	_check(&"small", 42, _key(), Vector2i(1, 0))
	_check(&"medium", 42, _key(), Vector2i(5, 3))
	_check(&"large", 42, _key(), Vector2i(5, 3))
	_check(&"boss", 42, _key(), Vector2i(103, 34))
	_check(&"boss", 42, _key(&"char_2"), Vector2i(102, 39))
	_check(&"boss", 42, _key(&"char_1", 8), Vector2i(138, 34))
	_check(&"boss", 42, _key(&"char_1", 7, &"w21c0s2"), Vector2i(148, 40))
	_check(&"boss", MAX_SAFE, _key(&"char_1", MAX_SAFE), Vector2i(113, 30))


func test_basis_point_gates_are_exact_and_inclusive_for_each_currency() -> void:
	# Independent gold/cog gates are, in order: 3000, 3001, 4000, 4001;
	# 1000, 1001, 2000, 2001. Other currency is checked on the same claim.
	_check(&"small", 790, _key(), Vector2i(3, 0))
	_check(&"small", 8847, _key(), Vector2i(0, 0))
	_check(&"medium", 19368, _key(), Vector2i(5, 0))
	_check(&"large", 26335, _key(), Vector2i(0, 0))
	_check(&"small", 5932, _key(), Vector2i(1, 1))
	_check(&"small", 45262, _key(), Vector2i(2, 0))
	_check(&"medium", 2295, _key(), Vector2i(0, 3))
	_check(&"large", 3985, _key(), Vector2i(2, 0))


func test_incomplete_modulo_bucket_is_rejected_instead_of_biased() -> void:
	# SHA at retry 0 starts 4,294,963,155 (outside unbiased BPS bucket).
	# Naive modulo returns 3156/miss; retry 1 returns 2963/hit.
	_check(&"small", 403968, _key(), Vector2i(2, 0))


func test_unknown_group_and_invalid_claim_return_error_and_zero_awards() -> void:
	for group: StringName in [&"", &"elite", &"brute", &"Boss"]:
		var result := V101CurrencyRoll.roll(group, 5, _key())
		assert_eq(result.error, V101CurrencyRoll.ERROR_UNKNOWN_GROUP)
		assert_eq(Vector2i(result.gold, result.cogs), Vector2i.ZERO)
	for bad: Array in [[-1, _key()], [MAX_SAFE + 1, _key()], [0, null], [0, _key(&"")],
			[0, _key(&"a|b")], [0, _key(&"char_1", 0)], [0, _key(&"char_1", MAX_SAFE + 1)],
			[0, _key(&"char_1", 2, &"")], [0, _key(&"char_1", 2, &"w1\nc0")],
			[0, _key(StringName("a".repeat(129)))], [0, _key(&"chár_1")]]:
		var result := V101CurrencyRoll.roll(&"boss", bad[0], bad[1])
		assert_eq(result.error, V101CurrencyRoll.ERROR_INVALID_CLAIM)
		assert_eq(Vector2i(result.gold, result.cogs), Vector2i.ZERO)


func test_claim_retry_order_and_equipment_rng_are_independent() -> void:
	var gear_stream := RandomNumberGenerator.new()
	gear_stream.seed = 77
	var gear_before := gear_stream.state
	var claim := _key()
	var first := V101CurrencyRoll.roll(&"large", 42, claim)
	for seed: int in 12:
		var unrelated := V101CurrencyRoll.roll(&"boss", seed, _key(&"char_2", 8))
		assert_eq(unrelated.error, &"")
	_check(&"large", 42, claim, Vector2i(first.gold, first.cogs))
	assert_eq(gear_stream.state, gear_before)
	assert_eq(claim.to_string_key(), "char_1|7|w21c0s1")


func test_authored_ranges_and_endpoints_across_deterministic_samples() -> void:
	var counts := [Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO]
	var amounts: Array[Dictionary] = [{}, {}, {}, {}, {}, {}]
	var rows := [
		[&"small", 1, 3, 1, 1],
		[&"medium", 2, 5, 1, 3],
		[&"boss", 100, 150, 30, 40],
	]
	var claim := _key()
	for seed: int in 512:
		for i: int in rows.size():
			var row: Array = rows[i]
			var result := V101CurrencyRoll.roll(row[0], seed, claim)
			assert_eq(result.error, &"")
			assert_true((result.gold == 0 and i != 2) or (result.gold >= row[1] and result.gold <= row[2]))
			assert_true((result.cogs == 0 and i != 2) or (result.cogs >= row[3] and result.cogs <= row[4]))
			counts[i] += Vector2i(int(result.gold > 0), int(result.cogs > 0))
			amounts[i * 2][result.gold] = true
			amounts[i * 2 + 1][result.cogs] = true
	for i: int in rows.size():
		assert_true(amounts[i * 2].has(rows[i][1]) and amounts[i * 2].has(rows[i][2]))
		assert_true(amounts[i * 2 + 1].has(rows[i][3]) and amounts[i * 2 + 1].has(rows[i][4]))
	assert_eq(counts, [Vector2i(137, 42), Vector2i(207, 94), Vector2i(512, 512)])
