extends GutTest
## W2 opt-in at the same profile reward authority used by the real scene.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const DIRECTORY := "user://saves_v101/w2_currency_awards_test/"
const CAP: int = SaveWireNumbers.MAX_SAFE_INTEGER
# All three real wave-one spawn IDs pay under this deterministic seed.
const LIVE_SEED: int = 27887

var _quit_policy: bool


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	_clear_fixture()


func after_each() -> void:
	get_tree().auto_accept_quit = _quit_policy
	_clear_fixture()
	DirAccess.remove_absolute(DIRECTORY)


func _clear_fixture() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)


func _store() -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(V101W1BattleContent.item_catalog(), diag, DIRECTORY)
	assert_not_null(store, diag.summary())
	return store


func _scope(selected_seed: int = 123) -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	var hero := V101ProfileSaveCodec.new_character("char_1", selected_seed)
	hero["attempt_counter"] = 1
	profile["characters"]["char_1"] = hero
	var other := V101ProfileSaveCodec.new_character("char_2", 916)
	other["wallet"] = {"gold": "13", "cogs": "17"}
	profile["characters"]["char_2"] = other
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 3
	return profile


func _claim(actor: int, enemy: String, spawn: String, wave: int, owner: String = "char_1",
		attempt: int = 1) -> Dictionary:
	return {"actor_id": actor, "character_id": owner, "attempt_id": attempt, "spawn_id": spawn,
		"profile_id": enemy, "scale_wave": wave, "origin_family": "sword"}


func _stage(profile: Dictionary, claims: Array[Dictionary], rng: RandomNumberGenerator,
		diag: ValidationResult, opt_in: bool = true) -> Dictionary:
	var catalog := V101W1BattleContent.item_catalog()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var pilot := V101ConquestRewards.create_w2_pilot(catalog, diag) if opt_in else (
		V101ConquestRewards.create_representative_pilot(catalog, diag))
	return V101ConquestRewards.stage(profile, items, claims, ExpFixtureData.w1_table(), pilot, rng, diag)


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME),
		FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.BACKUP_NAME)]


func test_currency_only_changes_selected_wallet_and_leaves_gear_roll_rng_and_w1_unmodified() -> void:
	var base := _scope()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var initial_rng := rng.state
	var batch: Array[Dictionary] = [_claim(2, "grunt", "w1c1s0", 1),
		_claim(3, "hollow_warden", "w30c0boss", 30), _claim(4, "swarmer", "w30c0s1", 30),
		_claim(5, "brute", "w30c0s2", 30)]
	var diag := ValidationResult.new()
	var legacy := _stage(base, batch, rng, diag, false)
	assert_true(diag.is_valid(), diag.summary())
	var candidate := _stage(base, batch, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(legacy.is_empty() or candidate.is_empty())
	if legacy.is_empty() or candidate.is_empty():
		return
	var outcomes: Array = []
	var ordinary: Array = []
	for row: Dictionary in candidate.events:
		var copy := row.duplicate()
		outcomes.append(copy["wallet_credit"])
		copy.erase("wallet_credit")
		ordinary.append(copy)
	# seed 123 / char_1 / attempt 1; fixed stream-v1 known outcomes.
	assert_eq(outcomes, [
		{"gold": 2, "cogs": 0, "capped_gold": 0, "capped_cogs": 0},
		{"gold": 147, "cogs": 40, "capped_gold": 0, "capped_cogs": 0},
		{"gold": 0, "cogs": 0, "capped_gold": 0, "capped_cogs": 0},
		{"gold": 5, "cogs": 3, "capped_gold": 0, "capped_cogs": 0}])
	assert_eq(ordinary, legacy.events, "Loot, EXP, origin and exact gear IDs must match W1.")
	assert_eq(candidate.rng_state, legacy.rng_state)
	assert_eq(rng.state, initial_rng, "The staged object never commits the live gear RNG.")
	assert_eq(base["characters"]["char_1"]["wallet"], {"gold": "0", "cogs": "0"})
	assert_eq(candidate.profile["characters"]["char_2"], base["characters"]["char_2"])
	var candidate_copy: Dictionary = candidate.profile.duplicate(true)
	assert_eq(candidate_copy["characters"]["char_1"]["wallet"], {"gold": "154", "cogs": "43"})
	candidate_copy["characters"]["char_1"]["wallet"] = {"gold": "0", "cogs": "0"}
	assert_eq(candidate_copy, legacy.profile, "No other profile field changes.")
	rng.state = candidate.rng_state
	assert_true(_stage(candidate.profile, batch, rng, diag).is_empty())
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rng.state, candidate.rng_state)


func test_independent_cap_does_not_reject_kill_and_bad_currency_claim_keeps_valid_rewards() -> void:
	var base := _scope()
	base["characters"]["char_1"]["wallet"] = {"gold": str(CAP - 2), "cogs": "0"}
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var diag := ValidationResult.new()
	var staged := _stage(base, [_claim(2, "hollow_warden", "w30c0boss", 30)], rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(staged.is_empty())
	if staged.is_empty():
		return
	assert_eq(staged.events[0]["wallet_credit"], {"gold": 2, "cogs": 40,
		"capped_gold": 145, "capped_cogs": 0})
	assert_eq(staged.profile["characters"]["char_1"]["wallet"], {"gold": str(CAP), "cogs": "40"})
	assert_eq(staged.events[0].exp, 400)
	assert_eq(staged.events[0].loot_status, LootDelivery.STATUS_ADMITTED)

	var reverse := base.duplicate(true)
	reverse["characters"]["char_1"]["wallet"] = {"gold": "0", "cogs": str(CAP)}
	var reverse_result := _stage(reverse, [_claim(2, "hollow_warden", "w30c0boss", 30)], rng, diag)
	assert_false(reverse_result.is_empty())
	if not reverse_result.is_empty():
		assert_eq(reverse_result.events[0]["wallet_credit"], {"gold": 147, "cogs": 0,
			"capped_gold": 0, "capped_cogs": 40})
		assert_eq(reverse_result.profile["characters"]["char_1"]["wallet"], {"gold": "147", "cogs": str(CAP)})

	# Legal in the pre-existing entitlement/save shape but exceeds the
	# independently versioned currency stream's ID input bound.
	var old_id := "a".repeat(129)
	var bad := _stage(base, [_claim(2, "grunt", old_id, 1)], rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_false(bad.is_empty())
	if bad.is_empty():
		return
	assert_eq(bad.events[0]["wallet_credit"], {"gold": 0, "cogs": 0,
		"capped_gold": 0, "capped_cogs": 0, "error": String(V101CurrencyRoll.ERROR_INVALID_CLAIM)})
	assert_eq(bad.profile["characters"]["char_1"]["wallet"], base["characters"]["char_1"]["wallet"])
	assert_eq(bad.profile["characters"]["char_1"]["exp"], 100)
	assert_eq(bad.events[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(bad.profile["characters"]["char_1"]["reward_claim_ids"], ["char_1|1|" + old_id])
	var validated := V101ProfileSaveCodec.validate(bad.profile, V101W1BattleContent.item_catalog())
	assert_true(validated.is_valid(), validated.summary())
	assert_true(_stage(bad.profile, [_claim(2, "grunt", old_id, 1)], rng, diag).is_empty())


func test_wrong_hero_or_attempt_rejects_the_whole_batch_before_live_mutation() -> void:
	var base := _scope()
	var original := base.duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var initial_rng := rng.state
	var valid := _claim(2, "grunt", "w1c1s0", 1)
	for wrong: Dictionary in [_claim(3, "grunt", "w1c1s1", 1, "char_2"),
			_claim(3, "grunt", "w1c1s1", 1, "char_1", 2)]:
		var diag := ValidationResult.new()
		assert_true(_stage(base, [valid, wrong], rng, diag).is_empty())
		assert_false(diag.is_valid())
		assert_eq(base, original)
		assert_eq(rng.state, initial_rng)


func test_real_wave_full_pack_pays_once_and_failed_checkpoint_can_retry_then_reopen() -> void:
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var store := _store()
	var seed := V101ProfileRuntime.create(store, catalog, diag)
	assert_true(seed.initialize(LIVE_SEED).has_profile())
	assert_true(seed.menu_loadout(&"equip", &"item_1", seed.revision(), true, diag), diag.summary())
	var profile := seed.snapshot()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var id := &"char_1"
	for i: int in range(items.inventory(id).size(), V101ProfileItems.PACK_CAPACITY):
		items = items.stage_admit(id, &"w1_starter_wand", &"bronze",
			V101W1BattleContent.starter_main_rolls(&"wand"),
			V101W1BattleContent.starter_affix_rolls(), diag)
	assert_true(diag.is_valid(), diag.summary())
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"][String(id)].merge(V101ItemWireCodec.encode_location(items, id), true)
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())

	var pilot := V101ConquestRewards.create_w2_pilot(catalog, diag)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_true(runtime.initialize(LIVE_SEED).has_profile())
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	assert_true(bool(main.call("inject_fixture", null, runtime)))
	add_child_autofree(main)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var rewards: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			rewards.append(event))
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var durable := _hashes()
	var death_step: StepResult
	for tick: int in 1400:
		death_step = game.step()
		if not rewards.is_empty():
			break
	assert_eq(rewards.size(), 1)
	if rewards.is_empty():
		assert_true(game.stop_run().accepted)
		return
	var reward := rewards[0]
	assert_eq(reward.character_id, "char_1")
	assert_eq(reward.exp, 100)
	assert_eq(reward.loot_status, LootDelivery.STATUS_REJECTED)
	assert_false(reward.has("loot_item_instance_id"))
	assert_eq(runtime.snapshot()["next_item_counter"], profile["next_item_counter"])
	var credit: Dictionary = reward["wallet_credit"]
	var expected_gold: Dictionary = {"w1c0s0": 2, "w1c0s1": 3, "w1c0s2": 2}
	assert_eq(int(credit.gold), int(expected_gold.get(reward.spawn_id, -1)))
	assert_eq(credit.cogs, 1)
	assert_eq(runtime.selected_row()["wallet"], {"gold": str(credit.gold), "cogs": "1"})
	assert_eq(runtime.selected_row()["exp"], 100)
	assert_eq(runtime.selected_row()["first_loot_state"], V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1)
	assert_eq(durable, _hashes(), "No disk writes were added to the actual kill tick.")
	var staged := runtime.snapshot()
	var revision := runtime.revision()
	var live_rng: RandomNumberGenerator = game.get("_loot_rng")
	var rng_state := live_rng.state
	game._on_phase5_pre_spawn(death_step)
	assert_eq(runtime.snapshot(), staged)
	assert_eq(runtime.revision(), revision)
	assert_eq(rewards.size(), 1)
	assert_eq(live_rng.state, rng_state)

	store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_eq(durable, _hashes())
	assert_eq(runtime.snapshot(), staged)
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["wallet"],
		{"gold": "0", "cogs": "0"})
	store.fault_hook = Callable()
	assert_true(game.request_focus_checkpoint().succeeded())
	var reopened := V101ProfileRuntime.create(_store(), catalog, diag, pilot)
	assert_true(reopened.initialize(916).has_profile())
	assert_eq(reopened.snapshot(), staged)
	assert_eq(rewards.size(), 1)
	assert_eq(live_rng.state, rng_state)
	assert_true(game.stop_run().accepted)
	main.queue_free()
	await get_tree().process_frame
