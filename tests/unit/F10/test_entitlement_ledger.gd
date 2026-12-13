extends GutTest
## D11-c: once per (character_id, attempt_id, spawn_id); new attempt -> new keys.


func _key(attempt: int, spawn: StringName = &"w1c0s0", character: StringName = &"hero") -> RewardEntitlementKey:
	return RewardEntitlementKey.create(character, attempt, spawn)


func test_first_grant_then_duplicate() -> void:
	var ledger := RewardEntitlementLedger.new()
	assert_eq(ledger.grant(_key(1)), RewardEntitlementLedger.STATUS_GRANTED)
	assert_eq(ledger.grant(_key(1)), RewardEntitlementLedger.STATUS_DUPLICATE)
	assert_eq(ledger.grant(_key(1)), RewardEntitlementLedger.STATUS_DUPLICATE)
	assert_eq(ledger.granted_count(), 1)


func test_new_attempt_grants_again_even_on_same_ledger() -> void:
	var ledger := RewardEntitlementLedger.new()
	ledger.grant(_key(1))
	assert_eq(ledger.grant(_key(2)), RewardEntitlementLedger.STATUS_GRANTED)
	assert_eq(ledger.granted_count(), 2)


func test_fresh_ledger_per_attempt_grants_same_key_again() -> void:
	var first := RewardEntitlementLedger.new()
	first.grant(_key(1))
	assert_eq(RewardEntitlementLedger.new().grant(_key(1)), RewardEntitlementLedger.STATUS_GRANTED)


func test_distinct_spawns_and_characters_are_independent() -> void:
	var ledger := RewardEntitlementLedger.new()
	assert_eq(ledger.grant(_key(1, &"w1c0s0")), RewardEntitlementLedger.STATUS_GRANTED)
	assert_eq(ledger.grant(_key(1, &"w1c0s1")), RewardEntitlementLedger.STATUS_GRANTED)
	assert_eq(ledger.grant(_key(1, &"w1c0s0", &"other")), RewardEntitlementLedger.STATUS_GRANTED)
	assert_eq(ledger.grant(_key(1, &"w1c1s0")), RewardEntitlementLedger.STATUS_GRANTED, "farm cycle 1")


func test_invalid_keys_rejected() -> void:
	var ledger := RewardEntitlementLedger.new()
	assert_eq(ledger.grant(null), RewardEntitlementLedger.STATUS_INVALID_KEY)
	assert_eq(ledger.grant(_key(0)), RewardEntitlementLedger.STATUS_INVALID_KEY)
	assert_eq(ledger.grant(_key(1, &"")), RewardEntitlementLedger.STATUS_INVALID_KEY)
	assert_eq(ledger.grant(_key(1, &"x", &"")), RewardEntitlementLedger.STATUS_INVALID_KEY)
	assert_eq(ledger.granted_count(), 0)
	assert_false(ledger.has_granted(null))
