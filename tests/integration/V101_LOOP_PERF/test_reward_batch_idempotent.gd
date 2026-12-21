extends GutTest
## P0-WP03: replaying a step's receipts cannot grant twice or move any ledger.

const Equivalence := preload("res://tests/integration/V101_LOOP_PERF/test_reward_batch_equivalence.gd")


func test_replayed_batch_is_empty_and_changes_nothing() -> void:
	var helper := Equivalence.new()
	for run_seed: int in [5, 71, 1234]:
		var fixture := helper._fixture(run_seed)
		var claims := helper._claims(10)
		var rng := helper._rng(run_seed)
		var first := helper._stage(fixture, claims, rng)
		assert_false(first.is_empty())
		if first.is_empty():
			return
		rng.state = first.rng_state
		var committed_profile: Dictionary = first.profile.duplicate(true)
		var again := V101ConquestRewards.stage(first.profile, first.items, claims,
			ExpFixtureData.w1_table(), fixture.pilot, rng, ValidationResult.new())
		assert_true(again.is_empty(), "A replay mints no gear, EXP, wallet or receipt.")
		assert_eq(rng.state, first.rng_state, "Replay consumes no RNG.")
		assert_eq(first.profile, committed_profile, "Replay leaves the ledger untouched.")
		# A half-new batch pays only the unseen claim.
		var extra := helper._claims(11)
		var mixed := V101ConquestRewards.stage(first.profile, first.items, extra,
			ExpFixtureData.w1_table(), fixture.pilot, rng, ValidationResult.new())
		assert_false(mixed.is_empty())
		if not mixed.is_empty():
			assert_eq(mixed.events.size(), 1)
			assert_eq(mixed.profile.characters.char_1.reward_claim_ids.size(), 11)
	helper.free()
