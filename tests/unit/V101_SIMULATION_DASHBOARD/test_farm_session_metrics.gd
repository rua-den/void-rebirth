extends GutTest

const Metrics := preload("res://game/application/projection/farm_session_metrics.gd")


func _step(tick: int, generation: int = 1, attempt: int = 1, character: StringName = &"char_1") -> StepResult:
	var out := StepResult.new()
	out.ran = true
	out.tick = tick
	out.generation = generation
	out.attempt_id = attempt
	out.character_id = character
	return out


func test_scope_accepts_each_step_once_and_rejects_stale_attempts() -> void:
	var m := Metrics.new()
	m.begin(&"char_1", 1, 1, false, 1000)
	assert_true(m.observe_step(_step(0), 2, 0))
	assert_false(m.observe_step(_step(0), 2, 0))
	assert_false(m.observe_step(_step(1, 2), 5, 1))
	assert_false(m.observe_step(_step(1, 1, 2), 5, 1))
	assert_false(m.observe_step(_step(1, 1, 1, &"char_2"), 5, 1))
	var unrun := _step(1)
	unrun.ran = false
	assert_false(m.observe_step(unrun, 5, 1))
	assert_true(m.observe_step(_step(1), 0, 1))
	assert_eq(m.snapshot(2000).get("sim_ticks"), 2)
	assert_eq(m.snapshot(2000).get("kills"), 2)
	assert_eq(m.snapshot(2000).get("deaths"), 1)


func test_continuation_freeze_and_new_session_preserve_or_reset_facts() -> void:
	var m := Metrics.new()
	m.begin(&"char_1", 1, 1, false, 1000)
	m.observe_step(_step(0), 2, 1)
	m.begin(&"char_1", 2, 2, true, 5000)
	assert_true(m.observe_step(_step(0, 2, 2), 3, 0))
	assert_eq(m.snapshot(6000).get("kills"), 5)
	assert_eq(m.snapshot(6000).get("sim_ticks"), 2)
	assert_eq(m.snapshot(6000).get("wall_elapsed_ms"), 5000)
	m.freeze(6000)
	assert_eq(m.snapshot(10000).get("wall_elapsed_ms"), 5000)
	assert_false(m.observe_step(_step(1, 2, 2), 1, 0))
	m.begin(&"char_1", 3, 3, false, 11000)
	assert_eq(m.snapshot(11000).get("kills"), 0)
	assert_eq(m.snapshot(11000).get("sim_ticks"), 0)
	m.reset()
	assert_false(m.snapshot(12000).get("available", true))


func test_reward_breakdown_and_floor_facts_are_bounded_and_detached() -> void:
	var m := Metrics.new()
	m.begin(&"char_1", 1, 1, false, 0)
	var step := _step(0)
	m.observe_step(step, 2, 0)
	var receipts: Array[Dictionary] = [
		{"spawn_id": "a", "exp": 900, "wallet_credit": {"gold": 9, "cogs": 4, "capped_gold": 7, "capped_cogs": 2}, "loot_status": &"admitted", "loot_item_instance_id": "item_6"},
		{"spawn_id": "b", "exp": 100, "wallet_credit": {"gold": 2, "cogs": 0}, "loot_status": &"filtered"}]
	m.accept_rewards(step, receipts, {"applied": 400, "reserve": 300, "capped": 300}, {"gold": 10, "cogs": 5})
	m.accept_rewards(step, receipts, {}, {"gold": 10, "cogs": 5})
	var facts := m.snapshot(0)
	assert_eq(facts.get("gross_xp"), 1000)
	assert_eq(facts.get("xp_applied"), 400)
	assert_eq(facts.get("xp_reserve"), 300)
	assert_eq(facts.get("xp_capped"), 300)
	assert_eq(facts.get("direct_gold"), 9)
	assert_eq(facts.get("direct_cogs"), 4)
	assert_eq(facts.get("filtered"), 1)
	assert_eq(facts.get("admitted"), 1)
	assert_false(facts.get("currency_complete", true), "Reported direct Gold exceeded the accepted delta excluding filtering.")
	step = _step(1)
	m.observe_step(step, 1, 0)
	m.accept_rewards(step, [{"spawn_id": "c", "exp": 13}], {}, {})
	assert_false(m.snapshot(0).get("xp_breakdown_complete", true))
	assert_eq(m.snapshot(0).get("xp_unknown_gross"), 13)
	assert_eq(m.snapshot(0).get("xp_unknown_rewards"), 1)
	for id: int in range(1, 23):
		m.floor_added(id)
	assert_eq(m.snapshot(0).get("floor_pending"), 20)
	assert_eq(m.snapshot(0).get("floor_lost"), 2)
	m.floor_picked([1, 3, 3])
	assert_eq(m.snapshot(0).get("floor_pending"), 19)
	assert_eq(m.snapshot(0).get("admitted"), 2)
	m.floor_cleared()
	assert_eq(m.snapshot(0).get("floor_lost"), 21)
	facts["kills"] = 999
	assert_ne(m.snapshot(0).get("kills"), 999)


func test_malformed_and_oversized_private_facts_fail_closed_without_wrapping() -> void:
	var m := Metrics.new()
	m.begin(&"char_1", 1, 1, false, 0)
	var step := _step(0)
	m.observe_step(step, 3, 0)
	var limit := SaveWireNumbers.MAX_SAFE_INTEGER
	m.accept_rewards(step, [
		{"spawn_id": "a", "exp": limit, "wallet_credit": {"gold": limit}},
		{"spawn_id": "b", "exp": limit, "wallet_credit": {"gold": limit}},
		{"spawn_id": "b", "exp": 10, "wallet_credit": []},
		{"spawn_id": {}, "exp": []}], {"applied": limit, "reserve": limit, "capped": limit},
		{"gold": limit, "cogs": 0})
	var facts := m.snapshot(0)
	assert_false(facts.get("xp_breakdown_complete", true))
	assert_false(facts.get("currency_complete", true))
	assert_eq(facts.get("xp_applied"), 0)
	assert_eq(facts.get("gross_xp"), limit)
	assert_eq(facts.get("direct_gold"), limit)
	assert_eq(facts.get("xp_unknown_gross"), limit)


func test_missing_currency_witness_is_not_the_same_as_verified_zero() -> void:
	var m := Metrics.new()
	m.begin(&"char_1", 1, 1, false, 0)
	var step := _step(0)
	m.observe_step(step, 1, 0)
	m.accept_rewards(step, [{"spawn_id": "a", "exp": 0}],
		{"applied": 0, "reserve": 0, "capped": 0}, {"gold": 0, "cogs": 0})
	assert_false(m.snapshot(0).get("currency_complete", true))
	assert_eq(m.snapshot(0).get("direct_gold"), 0)
	m.begin(&"char_1", 2, 2, false, 0)
	step = _step(0, 2, 2)
	m.observe_step(step, 1, 0)
	m.accept_rewards(step, [{"spawn_id": "a", "exp": 0,
		"wallet_credit": {"gold": 0, "cogs": 0, "capped_gold": 0, "capped_cogs": 0}}],
		{"applied": 0, "reserve": 0, "capped": 0}, {"gold": 0, "cogs": 0})
	assert_true(m.snapshot(0).get("currency_complete", false))
	assert_eq(m.snapshot(0).get("direct_gold"), 0)
