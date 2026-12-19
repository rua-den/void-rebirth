extends GutTest
## P0-WP03: one step's kills staged as one batch equal the same kills staged one per
## step (the pre-batch per-kill path), for the real W2 equipment pilot on 3 seeds.

const SEEDS: Array[int] = [5, 71, 1234]
const KILLS: int = 12


func _fixture(run_seed: int) -> Dictionary:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
	var catalog := policy.catalog(diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(
		catalog, V101W2TrialRewardContent.family_weights(), diag)
	var profile := V101ProfileSaveCodec.new_profile()
	var row := V101ProfileSaveCodec.new_character("char_1", run_seed)
	row["attempt_counter"] = 1
	row["first_loot_state"] = V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE
	profile["characters"]["char_1"] = row
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 2
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	row.merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
	assert_true(diag.is_valid(), diag.summary())
	return {"profile": profile, "items": items, "pilot": pilot}


func _claims(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var profiles: Array[String] = ["grunt", "swarmer", "brute"]
	var families: Array[String] = ["sword", "wand", "dagger", "gloves", "slingshot"]
	for index: int in count:
		out.append({"actor_id": index + 2, "character_id": "char_1", "attempt_id": 1,
			"spawn_id": "w3c0s%d" % index, "profile_id": profiles[index % 3], "scale_wave": 3,
			"origin_family": families[index % 5], "farm": false})
	return out


func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 100
	return rng


func _stage(fixture: Dictionary, claims: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var diag := ValidationResult.new()
	var staged := V101ConquestRewards.stage(fixture.profile, fixture.items, claims,
		ExpFixtureData.w1_table(), fixture.pilot, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	return staged


func test_one_batch_equals_per_kill_path_on_three_seeds() -> void:
	for run_seed: int in SEEDS:
		var claims := _claims(KILLS)
		var whole_rng := _rng(run_seed)
		var whole := _stage(_fixture(run_seed), claims, whole_rng)
		assert_false(whole.is_empty(), "seed %d" % run_seed)
		var step_rng := _rng(run_seed)
		var current := _fixture(run_seed)
		var events: Array[Dictionary] = []
		for claim: Dictionary in claims:
			var one := _stage(current, [claim], step_rng)
			assert_false(one.is_empty(), "seed %d" % run_seed)
			if one.is_empty() or whole.is_empty():
				return
			events.append_array(one.events)
			step_rng.state = one.rng_state
			current = {"profile": one.profile, "items": one.items, "pilot": current.pilot}
		assert_eq(whole.events, events, "receipts and order, seed %d" % run_seed)
		assert_eq(whole.profile, current.profile, "wallet, items, exp, level, claims, seed %d" % run_seed)
		assert_eq(whole.rng_state, step_rng.state, "RNG stream, seed %d" % run_seed)
		var row: Dictionary = whole.profile.characters.char_1
		assert_eq(row.reward_claim_ids.size(), KILLS)
		assert_eq(row.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
