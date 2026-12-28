extends GutTest
## Dormant menu backend: prove exact removal and both currency credits share one checkpoint.
const DIR := "user://saves_v101/w2_pack_salvage_test/"
const PRIMARY := ProfileSaveStore.FILE_NAME
const BACKUP := ProfileSaveStore.BACKUP_NAME
const Payouts := preload("res://game/domain/inventory/storage/v101_salvage_payouts.gd")
var _store: ProfileSaveStore
var _catalog: Dictionary


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	_catalog = V101W1BattleContent.item_catalog()
	var ring := V101ItemTemplate.new()
	ring.template_id = &"salvage_fixture_ring"
	ring.slot_id = &"ring"
	ring.class_eligibility = [&"base"]
	ring.allowed_quality_ids = [&"silver"]
	ring.affix_pool_id = &"salvage_fixture_pool"
	ring.main_roll_rules = [ItemRollRule.create(&"silver", &"", &"max_hp", &"flat", 8, 8)]
	ring.affix_rules = [ItemRollRule.create(&"silver", &"fixture_def", &"physical_def", &"flat", 2, 2),
		ItemRollRule.create(&"silver", &"fixture_hp", &"max_hp", &"flat", 1, 1)]
	_catalog[ring.template_id] = ring
	_store = _new_store()
	assert_not_null(_store)


func after_each() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	DirAccess.remove_absolute(DIR)


func _new_store() -> ProfileSaveStore:
	return ProfileSaveStore.create_v101(_catalog, ValidationResult.new(), DIR)


func _runtime(store: ProfileSaveStore) -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_representative_pilot(_catalog, diag)
	var runtime := V101ProfileRuntime.create(store, _catalog, diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(12345).has_profile())
	return runtime


func _fixture(gold: String = "0", cogs: String = "0") -> V101ProfileRuntime:
	var initial := _runtime(_store)
	var profile := initial.snapshot()
	profile["next_character_counter"] = 3
	profile["characters"]["char_1"]["wallet"] = {"gold": gold, "cogs": cogs}
	profile["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 2)
	profile["characters"]["char_2"]["wallet"] = {"gold": "40", "cogs": "50"}
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(profile, _catalog, diag)
	assert_not_null(items, diag.summary())
	if items == null:
		return initial
	items = items.stage_equip(&"char_1", &"item_1", &"base", &"base", 1, true, diag)
	var main: Array[ItemRolledValue] = [ItemRolledValue.create(&"", &"max_hp", &"flat", 8)]
	var affixes: Array[ItemRolledValue] = [ItemRolledValue.create(&"fixture_def", &"physical_def", &"flat", 2),
		ItemRolledValue.create(&"fixture_hp", &"max_hp", &"flat", 1)]
	for character: StringName in [&"char_1", &"char_2", &"char_1"]:
		if items == null:
			break
		items = items.stage_admit(character, &"salvage_fixture_ring", &"silver", main, affixes, diag)
	assert_not_null(items, diag.summary())
	if items == null:
		return initial
	items = items.stage_transfer(&"char_1", &"item_5", true, true, diag)
	assert_not_null(items, diag.summary())
	if items == null:
		return initial
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	for character: String in ["char_1", "char_2"]:
		profile["characters"][character].merge(V101ItemWireCodec.encode_location(items, StringName(character)), true)
	var saved := _store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _runtime(_store)


func _hashes() -> Array[String]:
	return [FileAccess.get_sha256(DIR + PRIMARY), FileAccess.get_sha256(DIR + BACKUP)]


func _expected(before: Dictionary, id: String, gold: String, cogs: String) -> Dictionary:
	var result := before.duplicate(true)
	result["item_instances"].erase(id)
	result["characters"]["char_1"]["inventory"].erase(id)
	result["characters"]["char_1"]["wallet"] = {"gold": gold, "cogs": cogs}
	return result


func test_bronze_then_silver_credits_only_selected_hero_and_cold_replay_cannot_pay() -> void:
	var runtime := _fixture()
	var before := runtime.snapshot()
	var revision := runtime.revision()
	var diag := ValidationResult.new()
	assert_true(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, diag), diag.summary())
	var bronze := _expected(before, "item_2", "1", "1")
	assert_eq(runtime.snapshot(), bronze, "Only the exact item and that character's wallet may change.")
	assert_eq(runtime.revision(), revision + 1)
	assert_eq(runtime.durable_revision(), revision + 1)
	var hashes := _hashes()
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", runtime.revision(), true, ValidationResult.new()))
	assert_eq(_hashes(), hashes)
	assert_true(runtime.menu_salvage_pack(&"item_3", &"char_1", runtime.revision(), true, ValidationResult.new()))
	var both := _expected(bronze, "item_3", "3", "3")
	assert_eq(runtime.snapshot(), both, "The item ID high-water, gear, stash and second hero are unchanged.")
	var cold := _runtime(_new_store())
	assert_eq(cold.snapshot(), both)
	hashes = _hashes()
	assert_false(cold.menu_salvage_pack(&"item_3", &"char_1", cold.revision(), true, ValidationResult.new()))
	assert_eq(cold.snapshot(), both)
	assert_eq(_hashes(), hashes)


func test_gold_payout_is_ready_without_enabling_gold_or_unknown_quality() -> void:
	assert_eq(Payouts.for_quality(&"bronze"), Vector2i(1, 1))
	assert_eq(Payouts.for_quality(&"silver"), Vector2i(2, 2))
	assert_eq(Payouts.for_quality(&"gold"), Vector2i(3, 3))
	assert_eq(Payouts.for_quality(&"purple"), Vector2i.ZERO)
	assert_eq(Payouts.for_quality(&"unknown"), Vector2i.ZERO)
	var runtime := _fixture()
	var diag := ValidationResult.new()
	var before := runtime.snapshot()
	var items := V101ItemWireCodec.decode(before, _catalog, diag)
	assert_not_null(items, diag.summary())
	if items != null:
		assert_null(items.stage_admit(&"char_1", &"salvage_fixture_ring", &"gold", [], [], diag),
			"A payout entry cannot override an authored template's quality or roll contract.")
	assert_eq(runtime.snapshot(), before)


func test_stale_wrong_hero_equipped_stashed_and_foreign_copies_do_not_write() -> void:
	var runtime := _fixture()
	var before := runtime.snapshot()
	var hashes := _hashes()
	var revision := runtime.revision()
	for id: StringName in [&"item_1", &"item_4", &"item_5", &"item_99"]:
		assert_false(runtime.menu_salvage_pack(id, &"char_1", revision, true, ValidationResult.new()), String(id))
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_2", revision, true, ValidationResult.new()))
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", revision - 1, true, ValidationResult.new()))
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_hashes(), hashes)


func test_real_running_app_boundary_does_not_salvage() -> void:
	var runtime := _fixture()
	var game := MvpGame.new(_store, null, null, Callable(), runtime)
	assert_true(game.initialize().has_profile())
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var before := runtime.snapshot()
	var hashes := _hashes()
	var diag := ValidationResult.new()
	assert_false(runtime.menu_salvage_pack(&"item_2", runtime.selected_id(), runtime.revision(),
		game.app_state == MvpGame.AppState.MENU, diag))
	assert_true(diag.has_code(V101ProfileItems.CODE_BOUNDARY), diag.summary())
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), hashes)
	assert_true(game.return_to_menu().accepted)
	game.session.dispose()


func test_either_wallet_overflow_keeps_the_entire_exact_item_and_both_balances() -> void:
	var upper := str(SaveWireNumbers.MAX_SAFE_INTEGER)
	var fixture := _fixture().snapshot()
	for credit_gold: bool in [true, false]:
		var wire := fixture.duplicate(true)
		wire["characters"]["char_1"]["wallet"] = {
			"gold": upper if credit_gold else "0", "cogs": "0" if credit_gold else upper}
		assert_true(_store.save_snapshot(SaveSnapshot.create(wire)).succeeded())
		var runtime := _runtime(_store)
		var before := runtime.snapshot()
		var hashes := _hashes()
		var revision := runtime.revision()
		var diag := ValidationResult.new()
		assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, diag))
		assert_true(diag.has_code(ValidationResult.CODE_OUT_OF_RANGE), diag.summary())
		assert_eq(runtime.snapshot(), before)
		assert_eq(runtime.revision(), revision)
		assert_eq(_hashes(), hashes)


func test_early_checkpoint_failure_preserves_both_copies_and_allows_one_retry() -> void:
	var runtime := _fixture()
	var before := runtime.snapshot()
	var hashes := _hashes()
	var revision := runtime.revision()
	_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(runtime.durable_revision(), revision)
	assert_eq(_hashes(), hashes)
	_store.fault_hook = Callable()
	assert_true(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
	assert_eq(_runtime(_new_store()).snapshot(), _expected(before, "item_2", "1", "1"))


func test_interrupted_rotation_recovers_the_whole_pre_salvage_profile() -> void:
	var runtime := _fixture()
	var before := runtime.snapshot()
	var original_primary := _hashes()[0]
	var revision := runtime.revision()
	_store.fault_hook = func(phase: String) -> bool: return phase == "after_primary_to_backup"
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_false(FileAccess.file_exists(DIR + PRIMARY))
	assert_eq(FileAccess.get_sha256(DIR + BACKUP), original_primary)
	var cold_store := _new_store()
	var cold := _runtime(cold_store)
	assert_eq(cold.snapshot(), before)
	assert_true(cold.menu_salvage_pack(&"item_2", &"char_1", cold.revision(), true, ValidationResult.new()))
	assert_eq(_runtime(_new_store()).snapshot(), _expected(before, "item_2", "1", "1"))


func test_reentrant_menu_replay_switch_and_checkpoint_cannot_supersede_the_commit() -> void:
	var runtime := _fixture()
	var before := runtime.snapshot()
	var revision := runtime.revision()
	var results: Array[bool] = []
	_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			results.append(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
			results.append(runtime.select_character(&"char_2", revision, true, ValidationResult.new()))
			results.append(runtime.checkpoint_current().succeeded())
		return false
	assert_true(runtime.menu_salvage_pack(&"item_2", &"char_1", revision, true, ValidationResult.new()))
	_store.fault_hook = Callable()
	assert_eq(results, [false, false, false])
	assert_eq(runtime.snapshot(), _expected(before, "item_2", "1", "1"))
	assert_eq(_runtime(_new_store()).snapshot(), runtime.snapshot())


func test_exact_upper_balance_is_reachable_without_wrap_or_rounding() -> void:
	var one_under := str(SaveWireNumbers.MAX_SAFE_INTEGER - 1)
	var upper := str(SaveWireNumbers.MAX_SAFE_INTEGER)
	var runtime := _fixture(one_under, one_under)
	var before := runtime.snapshot()
	assert_true(runtime.menu_salvage_pack(&"item_2", &"char_1", runtime.revision(), true, ValidationResult.new()))
	var expected := _expected(before, "item_2", upper, upper)
	assert_eq(runtime.snapshot(), expected)
	assert_eq(_runtime(_new_store()).snapshot(), expected)
	var hashes := _hashes()
	assert_false(runtime.menu_salvage_pack(&"item_3", &"char_1", runtime.revision(), true, ValidationResult.new()))
	assert_eq(runtime.snapshot(), expected)
	assert_eq(_hashes(), hashes)


func test_last_starter_is_kept_until_an_equip_eligible_replacement_is_accessible() -> void:
	var runtime := _runtime(_store)
	var first := runtime.revision()
	assert_true(runtime.menu_salvage_pack(&"item_1", &"char_1", first, true, ValidationResult.new()))
	var before := runtime.snapshot()
	var hashes := _hashes()
	var diag := ValidationResult.new()
	assert_false(runtime.menu_salvage_pack(&"item_2", &"char_1", runtime.revision(), true, diag))
	assert_true(diag.has_code(V101ProfileRuntime.CODE_LAST_PLAYABLE_WEAPON), diag.summary())
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), hashes)

	var cold := _runtime(_new_store())
	assert_eq(cold.snapshot(), before)
	assert_true(cold.menu_loadout(&"equip", &"item_2", cold.revision(), true, ValidationResult.new()))
	assert_true(cold.can_start_conquest())


func test_last_pack_weapon_can_be_salvaged_when_stash_has_a_replacement() -> void:
	var runtime := _runtime(_store)
	assert_true(runtime.menu_loadout(&"deposit", &"item_1", runtime.revision(), true, ValidationResult.new()))
	assert_true(runtime.menu_salvage_pack(&"item_2", &"char_1", runtime.revision(), true, ValidationResult.new()))
	assert_true(runtime.menu_loadout(&"withdraw", &"item_1", runtime.revision(), true, ValidationResult.new()))
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, ValidationResult.new()))
	assert_true(runtime.can_start_conquest())


func test_upgrade_history_lock_and_cold_replay() -> void:
	var runtime := _fixture("500", "120")
	var old := runtime.snapshot()
	var quote := runtime.gear_quote(&"item_3")
	assert_eq([quote.level, quote.cap, quote.gold, quote.cogs], [0, 8, 20, 12])
	assert_eq(quote.comparison[0].first_change, 4)
	assert_true(runtime.gear_quote(&"item_4").is_empty())
	assert_false(runtime.commit_gear(runtime.gear_quote(&"item_5"), &"enhance", ValidationResult.new()))
	var forged := quote.duplicate(true)
	forged.gold = 0
	assert_false(runtime.commit_gear(forged, &"enhance", ValidationResult.new()))
	_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(runtime.commit_gear(quote, &"enhance", ValidationResult.new()))
	assert_eq(runtime.snapshot(), old)
	_store.fault_hook = Callable()
	assert_true(runtime.commit_gear(runtime.gear_quote(&"item_3"), &"enhance", ValidationResult.new()))
	assert_false(runtime.commit_gear(quote, &"enhance", ValidationResult.new()))
	assert_true(runtime.commit_gear(runtime.gear_quote(&"item_3"), &"lock", ValidationResult.new()))
	var reopened := _runtime(_new_store())
	var copy := reopened.item(&"item_3")
	assert_eq([copy.enhancement, copy.spent_cogs, copy.locked], [1, 12, true])
	assert_eq(reopened.selected_row().wallet, {"gold": "480", "cogs": "108"})
	assert_eq(copy.main_stats()[0].value, 8)
	assert_eq(copy.affixes()[0].value, 2)
	assert_false(reopened.menu_salvage_pack(&"item_3", reopened.selected_id(), reopened.revision(), true, ValidationResult.new()))
	assert_true(reopened.commit_gear(reopened.gear_quote(&"item_3"), &"lock", ValidationResult.new()))
	assert_true(reopened.menu_salvage_pack(&"item_3", reopened.selected_id(), reopened.revision(), true, ValidationResult.new()))


func test_upgrade_price_totals_and_exact_equipped_rolls() -> void:
	var totals := [Vector2i(7700, 660), Vector2i(19250, 1980), Vector2i(23100, 4620)]
	for tier: int in [1, 2, 3]:
		var cost := Vector2i.ZERO
		for n: int in range(1, 11):
			cost += V101ItemInstance.price(tier, n)
			assert_eq(cost.y, V101ItemInstance.cumulative_cogs(tier, n))
		assert_eq(cost, totals[tier - 1])
	var runtime := _fixture("1100", "180")
	var original := runtime.item(&"item_1").main_stats()[0].value
	for level: int in range(1, 6):
		var quote := runtime.gear_quote(&"item_1")
		assert_eq(quote.location, "equipped")
		assert_true(runtime.commit_gear(quote, &"enhance", ValidationResult.new()))
		var owned := runtime.item(&"item_1")
		assert_eq(owned.main_stats()[0].value, original)
		assert_eq(owned.contributions()[0].value, floori(original * (100 + 4 * level) / 100.0))
	assert_eq(runtime.selected_row().wallet, {"gold": "0", "cogs": "0"})
	assert_false(runtime.commit_gear(runtime.gear_quote(&"item_1"), &"enhance", ValidationResult.new()))
	var invalid := runtime.snapshot()
	invalid.item_instances.item_1.spent_cogs = 0
	assert_false(V101ProfileSaveCodec.validate(invalid, _catalog).is_valid())
