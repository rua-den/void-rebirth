extends GutTest
## Entitlement + roll + inventory composed (D06, D11-c, D11-d). Domain only; F15 owns wiring.

var _content: LootContent
var _roller: LootRoller
var _catalog: ItemCatalog


func before_each() -> void:
	_content = LootContent.fixture()
	_roller = LootRoller.create(_content)
	_catalog = ItemCatalog.fixture()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _key(attempt: int, index: int) -> RewardEntitlementKey:
	return RewardEntitlementKey.create(&"hero", attempt, StringName("w1c0s%d" % index))


func _run(inventory: Inventory, rng: RandomNumberGenerator, kills: int) -> Array:
	var ledger := RewardEntitlementLedger.new()
	var picks: Array = []
	for i: int in kills:
		var d: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, i), _roller, inventory, &"grunt", 5, false, rng)
		picks.append([d.roll.template_id, d.roll.drop_roll, d.roll.pick_roll])
	return picks


func test_first_kill_is_starter_drop_without_drop_roll() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var d: LootDelivery = LootDelivery.deliver_normal(RewardEntitlementLedger.new(), _key(1, 0), _roller, inventory, &"grunt", 1, false, _rng(1))
	assert_eq(d.status, LootDelivery.STATUS_ADMITTED)
	assert_eq(d.roll.source, LootRollResult.SOURCE_STARTER)
	assert_eq(d.roll.drop_roll, 0)
	assert_eq(d.roll.table_id, &"tier1")
	assert_eq(d.admit.item_instance_id, "hero#1")
	assert_false(inventory.is_first_kill())


func test_second_kill_is_a_normal_roll() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var ledger := RewardEntitlementLedger.new()
	var rng := _rng(1)
	LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	var d: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 1), _roller, inventory, &"grunt", 1, false, rng)
	assert_eq(d.roll.source, LootRollResult.SOURCE_NORMAL)
	assert_between(d.roll.drop_roll, 1, 100)


func test_boss_drops_tier3_boss_table_and_admits() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var d: LootDelivery = LootDelivery.deliver_boss(RewardEntitlementLedger.new(), RewardEntitlementKey.create(&"hero", 1, &"w30c0boss"), _roller, inventory, _rng(8))
	assert_eq(d.status, LootDelivery.STATUS_ADMITTED)
	assert_eq(d.roll.source, LootRollResult.SOURCE_BOSS)
	assert_eq(d.roll.table_id, &"boss")
	assert_eq(_catalog.find_template(d.roll.template_id).tier, 3)
	assert_eq(inventory.size(), 1)


func test_duplicate_key_grants_nothing_and_draws_nothing() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var ledger := RewardEntitlementLedger.new()
	var rng := _rng(4)
	var first: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	assert_eq(first.status, LootDelivery.STATUS_ADMITTED)
	var state_after_first: int = rng.state
	var dup: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	assert_eq(dup.status, LootDelivery.STATUS_DUPLICATE)
	assert_null(dup.roll)
	assert_null(dup.admit)
	assert_eq(inventory.size(), 1)
	assert_eq(inventory.item_counter(), 1)
	assert_eq(rng.state, state_after_first)


func test_duplicate_after_inventory_state_change_still_ignored() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var ledger := RewardEntitlementLedger.new()
	var rng := _rng(4)
	var first: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	inventory.discard(first.admit.item_instance_id, func(_id: String) -> bool: return false)
	var dup: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	assert_eq(dup.status, LootDelivery.STATUS_DUPLICATE)
	assert_eq(inventory.size(), 0)


func test_new_attempt_same_spawn_grants_again() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	var ledger := RewardEntitlementLedger.new()
	var rng := _rng(4)
	LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"grunt", 1, false, rng)
	var again: LootDelivery = LootDelivery.deliver_normal(ledger, _key(2, 0), _roller, inventory, &"grunt", 1, false, rng)
	assert_ne(again.status, LootDelivery.STATUS_DUPLICATE)
	assert_not_null(again.roll)


func test_full_inventory_rejects_but_rng_stream_matches_non_full_run() -> void:
	var roomy := Inventory.create(&"hero", _catalog, 1000)
	var full := Inventory.create(&"hero", _catalog)
	for i: int in 24:
		full.admit(&"bone_charm")
	var rng_a := _rng(123)
	var rng_b := _rng(123)
	var picks_roomy: Array = _run(roomy, rng_a, 60)
	var picks_full: Array = _run(full, rng_b, 60)
	assert_eq(picks_full.slice(1), picks_roomy.slice(1), "all normal rolls identical (index 0 differs only by starter rule)")
	assert_eq(rng_a.state, rng_b.state)
	assert_eq(full.size(), 24)


func test_full_inventory_reports_loot_rejected_and_exp_independent() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	for i: int in 24:
		inventory.admit(&"bone_charm")
	var ledger := RewardEntitlementLedger.new()
	var rng := _rng(2)
	var rejected: LootDelivery = null
	for i: int in 200:
		var d: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, i), _roller, inventory, &"brute", 1, false, rng)
		assert_ne(d.status, LootDelivery.STATUS_DUPLICATE)
		if d.status == LootDelivery.STATUS_REJECTED:
			rejected = d
			break
	assert_not_null(rejected)
	assert_eq(rejected.admit.event_type, &"loot_rejected")
	assert_true(ledger.has_granted(RewardEntitlementKey.create(&"hero", 1, &"w1c0s%d" % 0)), "entitlement is still consumed: no retry")
	assert_eq(inventory.size(), 24)


func test_boss_rejected_when_full_keeps_inventory() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	for i: int in 24:
		inventory.admit(&"bone_charm")
	var before: Dictionary = inventory.snapshot()
	var d: LootDelivery = LootDelivery.deliver_boss(RewardEntitlementLedger.new(), RewardEntitlementKey.create(&"hero", 1, &"w30c0boss"), _roller, inventory, _rng(1))
	assert_eq(d.status, LootDelivery.STATUS_REJECTED)
	assert_eq(inventory.snapshot(), before)


func test_same_seed_same_deliveries() -> void:
	var a := Inventory.create(&"hero", _catalog)
	var b := Inventory.create(&"hero", _catalog)
	assert_eq(_run(a, _rng(77), 50), _run(b, _rng(77), 50))
	assert_eq(a.snapshot(), b.snapshot())


func test_invalid_roll_does_not_burn_entitlement() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	inventory.admit(&"bone_charm")
	var ledger := RewardEntitlementLedger.new()
	var bad: LootDelivery = LootDelivery.deliver_normal(ledger, _key(1, 0), _roller, inventory, &"dragon", 1, false, _rng(1))
	assert_eq(bad.status, LootDelivery.STATUS_INVALID)
	assert_false(ledger.has_granted(_key(1, 0)))
	var invalid_key: LootDelivery = LootDelivery.deliver_normal(ledger, RewardEntitlementKey.create(&"", 1, &"x"), _roller, inventory, &"grunt", 1, false, _rng(1))
	assert_eq(invalid_key.status, LootDelivery.STATUS_INVALID)


func test_discard_flow_after_full_allows_next_drop() -> void:
	var inventory := Inventory.create(&"hero", _catalog)
	for i: int in 24:
		inventory.admit(&"bone_charm")
	assert_true(inventory.discard("hero#3", func(_id: String) -> bool: return false).ok)
	var d: LootDelivery = LootDelivery.deliver_boss(RewardEntitlementLedger.new(), RewardEntitlementKey.create(&"hero", 1, &"w30c0boss"), _roller, inventory, _rng(1))
	assert_eq(d.status, LootDelivery.STATUS_ADMITTED)
	assert_eq(d.admit.item_instance_id, "hero#25")
