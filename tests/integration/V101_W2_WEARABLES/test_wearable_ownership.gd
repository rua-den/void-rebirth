extends GutTest
## W2_WEARABLE_VERTICAL_SLICE: the real rewarded composition, stager, facade and
## save store with wearables. Disposable runner save namespace only.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const Content = preload("res://game/content/definitions/v101_w2_wearable_content.gd")
const E = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const HERO: StringName = &"char_1"
const SLOTS: Array[StringName] = [&"helmet", &"chest", &"pants", &"gloves", &"boots", &"necklace", &"ring"]

var _owns: bool = false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 and suffix.is_valid_hex_number() \
		and expected.is_absolute_path() and actual == expected and actual.get_file() == name
	assert_true(safe, "Use only the pinned runner's disposable save namespace.")
	if not safe:
		return false
	for path: String in [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing save: " + path)
		if not empty:
			return false
	_owns = true
	return true


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
		if FileAccess.file_exists(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


func _open() -> Dictionary:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return {}
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	return {"game": game, "runtime": runtime}


func _catalog() -> Dictionary:
	var diag := ValidationResult.new()
	return V101W2PlaytestPolicy.create_reward_kit(diag).catalog(diag)


func _write_items(profile: Dictionary, items: V101ProfileItems) -> void:
	var diag := ValidationResult.new()
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"][String(HERO)].merge(V101ItemWireCodec.encode_location(items, HERO), true)
	assert_true(diag.is_valid(), diag.summary())


## One Silver copy per wearable slot from real policy offers: item_6 .. item_12.
func _give_wearables(profile: Dictionary) -> void:
	var diag := ValidationResult.new()
	var catalog := _catalog()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var policy := E.create_policy(V101W2TrialRewardContent.family_weights(), catalog, diag,
		Content.slot_weights())
	for slot: StringName in SLOTS:
		for n: int in 4000:
			var offer := policy.roll(E.BOSS, n, RewardEntitlementKey.create(HERO, 1, &"w30c0boss"), false)
			if offer.slot_id == slot and offer.quality_id == E.SILVER:
				items = items.stage_admit(HERO, offer.template_id, offer.quality_id, offer.main, offer.affixes, diag)
				break
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(items.inventory(HERO).size(), 12)
	_write_items(profile, items)


func _seeded() -> Dictionary:
	var built := _open()
	var profile: Dictionary = built.runtime.snapshot()
	_give_wearables(profile)
	assert_true(built.game.profile_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _open()


func _stats(runtime: V101ProfileRuntime) -> Dictionary:
	var diag := ValidationResult.new()
	var block := runtime.menu_stats(diag)
	assert_not_null(block, diag.summary())
	var out := {}
	for id: StringName in StatRegistry.INTEGER_IDS:
		out[id] = block.get_integer(id)
	return out


## Independent sum of the equipped copy's flat rolls.
func _expected(before: Dictionary, runtime: V101ProfileRuntime, id: StringName) -> Dictionary:
	var out := before.duplicate()
	var item := runtime.item(id)
	for row: ItemRolledValue in item.main_stats() + item.affixes():
		out[row.stat_id] += row.value
	return out


func test_equip_all_seven_changes_stats_coexists_with_weapon_gloves_reloads_and_reverts() -> void:
	if not _guard():
		return
	var built := _seeded()
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	assert_true(game.equip("item_4", runtime.revision()).accepted, "Weapon Gloves first.")
	var bare := _stats(runtime)
	var expected := bare.duplicate()
	for index: int in SLOTS.size():
		var id := StringName("item_%d" % (6 + index))
		expected = _expected(expected, runtime, id)
		var result := game.equip(String(id), runtime.revision())
		assert_true(result.accepted, str(result))
		assert_eq(_stats(runtime), expected, String(SLOTS[index]))
	assert_ne(expected[StatRegistry.MAX_HP], bare[StatRegistry.MAX_HP])
	var gear := runtime.equipped_items()
	assert_eq(gear.size(), 8)
	assert_eq(gear[&"weapon"], &"item_4", "Weapon family Gloves and armor gloves are separate slots.")
	assert_eq(gear[&"gloves"], &"item_9")
	assert_eq(runtime.weapon_family(), &"gloves")
	var saved := runtime.snapshot()
	var reopened := _open()
	game = reopened.game
	runtime = reopened.runtime
	assert_eq(runtime.snapshot(), saved, "Cold reload keeps every worn row and roll.")
	assert_eq(_stats(runtime), expected)
	# A live actor carries the same stats. Armor changes commit at a simulation boundary.
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var live: StatBlock = game.session.host().actor_state(game.director.player).final_stats()
	for id: StringName in StatRegistry.INTEGER_IDS:
		assert_eq(live.get_integer(id), expected[id], String(id))
	var during := runtime.snapshot()
	assert_false(game.unequip(&"weapon", runtime.revision()).accepted)
	assert_false(game.equip("item_1", runtime.revision()).accepted)
	assert_false(runtime.can_swap_live_weapon(&"item_9", &"item_6"), "Armor cannot use the weapon swap path.")
	assert_eq(runtime.snapshot(), during)
	for slot: StringName in SLOTS:
		var id := StringName(gear[slot])
		assert_true(game.unequip(slot, runtime.revision()).accepted, String(slot))
		assert_false(game.unequip(slot, runtime.revision()).accepted, "Only one change may be pending.")
		for tick: int in 180:
			game.step()
			if not runtime.equipped_items().has(slot):
				break
		assert_true(runtime.inventory_ids().has(id), String(slot))
		assert_true(game.equip(String(id), runtime.revision()).accepted, String(slot))
		for tick: int in 180:
			game.step()
			if runtime.equipped_items().get(slot) == id:
				break
		assert_eq(runtime.equipped_items(), gear)
		assert_false(runtime.inventory_ids().has(id))
		assert_eq(_stats(runtime), expected)
	assert_true(game.return_to_menu().accepted)
	for slot: StringName in SLOTS:
		var result := game.unequip(slot, runtime.revision())
		assert_true(result.accepted, str(result))
	assert_eq(_stats(runtime), bare)
	assert_eq(runtime.inventory_ids().size(), 11)


func test_stash_round_trip_and_salvage_accept_wearables() -> void:
	if not _guard():
		return
	var built := _seeded()
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	var roll := V101ItemWireCodec.encode_item_fields(V101ItemWireCodec.decode(runtime.snapshot(), _catalog(),
		ValidationResult.new()), ValidationResult.new())
	assert_true(game.transfer_stash(&"item_12", true, runtime.revision()).accepted)
	assert_eq(runtime.stash_ids(), [&"item_12"] as Array[StringName])
	assert_eq(runtime.snapshot().item_instances, roll.item_instances)
	assert_true(game.transfer_stash(&"item_12", false, runtime.revision()).accepted)
	var wallet: Dictionary = runtime.selected_row().wallet.duplicate()
	var diag := ValidationResult.new()
	assert_true(runtime.menu_salvage_pack(&"item_12", HERO, runtime.revision(), true, diag), diag.summary())
	assert_false(runtime.inventory_ids().has(&"item_12"))
	# 2 from the salvage, 20 from the EXT-72 "First salvage" milestone.
	assert_eq(int(runtime.selected_row().wallet.gold), int(wallet.gold) + 2 + 20)
	assert_eq(int(runtime.selected_row().wallet.cogs), int(wallet.cogs) + 2)
	var saved := runtime.snapshot()
	assert_eq(_open().runtime.snapshot(), saved)


func test_weapon_only_profile_from_the_previous_catalog_loads_unchanged() -> void:
	if not _guard():
		return
	var diag := ValidationResult.new()
	var rows: Array[V101W2PlaytestPolicy.StarterRow] = []
	for starter: V101W2TrialRewardContent.Starter in V101W2TrialRewardContent.compile(diag):
		rows.append(V101W2PlaytestPolicy.StarterRow.create(starter.template, [starter.roll]))
	var old := V101W2PlaytestPolicy.create(rows, diag)
	var old_catalog := old.catalog(diag)
	assert_eq(old_catalog.size(), 5)
	var profile := V101ProfileSaveCodec.new_profile()
	profile["characters"][String(HERO)] = V101ProfileSaveCodec.new_character(String(HERO), 71)
	profile["next_character_counter"] = 2
	profile["last_character_id"] = String(HERO)
	_write_items(profile, old.stage_new_starters(V101ItemWireCodec.decode(profile, old_catalog, diag), HERO, diag))
	var store := ProfileSaveStore.create_v101(old_catalog, diag, DIRECTORY)
	store.load_snapshot()
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var on_disk := store.load_snapshot().snapshot.duplicate_data()
	store = null
	var hash := FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME)
	var built := _open()
	assert_eq(built.runtime.snapshot(), on_disk)
	assert_eq(FileAccess.get_sha256(DIRECTORY + ProfileSaveStore.FILE_NAME), hash)
	assert_eq(built.runtime.inventory_ids().size(), 5, "No wearable is granted to an existing profile.")


func test_new_profile_still_grants_exactly_five_weapons_and_owner_kit_is_unchanged() -> void:
	if not _guard():
		return
	var runtime: V101ProfileRuntime = _open().runtime
	assert_eq(runtime.snapshot().item_instances.size(), 5)
	for id: StringName in runtime.inventory_ids():
		assert_true(String(runtime.item(id).template_id()).begins_with("w2_trial_v2_"))
	var diag := ValidationResult.new()
	assert_eq(V101W2PlaytestPolicy.create_owner_kit(diag).catalog(diag).size(), 5)
	assert_eq(_catalog().size(), 12)


## --- Reward stager (the same function the real memory reward bridge calls) ---

func _reward_profile(seed: int, first: String) -> Dictionary:
	var profile := V101ProfileSaveCodec.new_profile()
	var row := V101ProfileSaveCodec.new_character(String(HERO), seed)
	row["attempt_counter"] = 1
	row["first_loot_state"] = first
	profile["characters"][String(HERO)] = row
	profile["next_character_counter"] = 2
	profile["last_character_id"] = String(HERO)
	return profile


func _claim(enemy: String, spawn: String) -> Array[Dictionary]:
	return [{"actor_id": 2, "character_id": String(HERO), "attempt_id": 1, "spawn_id": spawn,
		"profile_id": enemy, "scale_wave": 1, "origin_family": "sword"}]


func _stage(profile: Dictionary, claims: Array[Dictionary]) -> Dictionary:
	var diag := ValidationResult.new()
	var catalog := _catalog()
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, Content.slot_weights())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := V101ConquestRewards.stage(profile, V101ItemWireCodec.decode(profile, catalog, diag), claims,
		ExpFixtureData.w1_table(), pilot, rng, diag)
	assert_true(diag.is_valid(), diag.summary())
	return out


## A run seed whose claim yields a wearable offer for this group.
func _wearable_seed(group: StringName, spawn: StringName, attempt: int = 1) -> int:
	var diag := ValidationResult.new()
	var policy := E.create_policy(V101W2TrialRewardContent.family_weights(), _catalog(), diag,
		Content.slot_weights())
	for n: int in 2000:
		var offer := policy.roll(group, n, RewardEntitlementKey.create(HERO, attempt, spawn), false)
		if offer.dropped() and offer.slot_id != &"weapon":
			return n
	fail_test("No wearable seed found.")
	return 0


func _fill(profile: Dictionary) -> Dictionary:
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(profile, _catalog(), diag)
	for index: int in V101ProfileItems.PACK_CAPACITY:
		items = items.stage_admit(HERO, &"w2_trial_v2_sword", &"bronze",
			[ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20)], [], diag)
	var full := profile.duplicate(true)
	_write_items(full, items)
	return full


func test_admitted_wearable_receipt_and_retry_dedupe() -> void:
	for row: Array in [[E.SMALL, "grunt", "w1c0s0"], [E.BOSS, "hollow_warden", "w30c0boss"]]:
		var seed := _wearable_seed(row[0], StringName(row[2]))
		var source := _reward_profile(seed, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
		var out := _stage(source, _claim(row[1], row[2]))
		var event: Dictionary = out.events[0]
		assert_eq(event.loot_status, LootDelivery.STATUS_ADMITTED)
		assert_eq(event.loot_family_id, "")
		assert_true(SLOTS.has(StringName(event.loot_slot_id)))
		assert_eq(event.loot_template_id, "w2_wear_t1_%s" % event.loot_slot_id)
		assert_eq(out.profile.characters.char_1.inventory, ["item_1"])
		assert_eq(out.profile.next_item_counter, 2)
		var again := _stage(source, _claim(row[1], row[2]))
		assert_eq([again.profile, again.events], [out.profile, out.events], "Same claim, same offer.")
		assert_true(_stage(out.profile, _claim(row[1], row[2])).is_empty(), "A settled claim grants nothing again.")


func test_full_pack_on_normal_first_and_boss_offers_credits_once_and_keeps_counter() -> void:
	var cases := [
		[V101ProfileSaveCodec.FIRST_LOOT_CONSUMED, E.SMALL, "grunt", "w1c0s0", false],
		[V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE, E.SMALL, "grunt", "w1c0s0", true],
		[V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE, E.BOSS, "hollow_warden", "w30c0boss", false],
	]
	for row: Array in cases:
		var seed := _wearable_seed(row[1], StringName(row[3]))
		var source := _reward_profile(seed, row[0])
		var full := _fill(source)
		var room := _stage(source, _claim(row[2], row[3]))
		var lost := _stage(full, _claim(row[2], row[3]))
		var event: Dictionary = lost.events[0]
		assert_eq(event.loot_status, LootDelivery.STATUS_REJECTED)
		assert_eq(event.loot_rejection_reason, "inventory_full")
		assert_eq(event.loot_first_ordinary_offer, row[4])
		assert_eq(event.loot_template_id, room.events[0].loot_template_id)
		assert_eq(event.wallet_credit, room.events[0].wallet_credit)
		assert_eq(event.exp, room.events[0].exp)
		assert_false(event.has("loot_item_instance_id"))
		assert_eq(lost.profile.item_instances, full.item_instances)
		assert_eq(lost.profile.next_item_counter, full.next_item_counter)
		var after: Dictionary = lost.profile.characters.char_1
		assert_eq(after.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED if row[4] else row[0])
		assert_eq(after.wallet, room.profile.characters.char_1.wallet)
		assert_eq([after.exp, after.level], [room.profile.characters.char_1.exp, room.profile.characters.char_1.level])
		assert_true(_stage(lost.profile, _claim(row[2], row[3])).is_empty())


## --- One real kill through the composed game ---

func test_real_monster_kill_drops_a_wearable_that_equips_and_survives_reload() -> void:
	if not _guard():
		return
	var built := _open()
	var game: MvpGame = built.game
	var runtime: V101ProfileRuntime = built.runtime
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	var profile := runtime.snapshot()
	var row: Dictionary = profile.characters.char_1
	row.attempt_counter = 1
	row.first_loot_state = V101ProfileSaveCodec.FIRST_LOOT_CONSUMED
	row.run_seed = _wearable_seed(E.SMALL, &"w1c0s0", 2)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	built = _open()
	game = built.game
	runtime = built.runtime
	var events: Array[Dictionary] = []
	game.event_published.connect(func(data: Dictionary) -> void:
		if data.type == "enemy_reward":
			events.append(data.duplicate(true)))
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var host := game.session.host()
	for ignored: int in 1200:
		if not events.is_empty() or not game.session.is_running():
			break
		var bodies: Dictionary = host.get("_combatants")
		var sources: Array[IntentSource] = host.get("_sources")
		for source: IntentSource in sources.duplicate():
			if source is EnemyChaseSource:
				sources.erase(source)
		var hero: Combatant = bodies[game.director.player.actor_id]
		for actor: CombatantSnapshot in host.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY:
				var ref := actor.actor.actor
				var body: Combatant = bodies[ref.actor_id]
				var first: bool = game.director.reward_metadata(ref).get("spawn_id", &"") == &"w1c0s0"
				body.position = hero.position + (Vector2(24.0, 0.0) if first else Vector2(600.0, 0.0))
		game.step()
	assert_eq(events.size(), 1)
	if events.is_empty():
		return
	var event := events[0]
	assert_eq(event.spawn_id, "w1c0s0")
	assert_eq(event.loot_status, LootDelivery.STATUS_ADMITTED)
	assert_eq(event.loot_family_id, "")
	assert_true(SLOTS.has(StringName(event.loot_slot_id)))
	assert_eq(event.loot_item_instance_id, "item_6")
	assert_true(game.return_to_menu().accepted)
	var bare := _stats(runtime)
	var expected := _expected(bare, runtime, &"item_6")
	assert_true(game.equip("item_6", runtime.revision()).accepted)
	assert_eq(_stats(runtime), expected)
	var saved := runtime.snapshot()
	var reopened := _open()
	assert_eq(reopened.runtime.snapshot(), saved)
	assert_eq(reopened.runtime.equipped_items().get(StringName(event.loot_slot_id)), &"item_6")
