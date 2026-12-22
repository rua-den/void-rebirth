extends GutTest
## Explicit historical scene fixture + typed ordinary death + existing loot stager and publisher.
## This fixture's weights, stat distributions and injury are not owner tuning or CLI defaults.
## All reward observations come from normal game signals; the test never constructs
## a callback packet, calls the reward consumer directly, or replaces its phase order.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Equipment = preload("res://game/domain/rewards/loot/v101_w2_equipment_rewards.gd")
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.SAVE_DIRECTORY
const V1 = "user://saves/"
const QUALITY: Array[StringName] = [&"bronze", &"silver", &"gold"]
const SEED: int = 2
const FIRST_SPAWN: StringName = &"w1c0s0"
const CLAIM: String = "char_1|1|w1c0s0"
const WALLET := {"gold": "3", "cogs": "1"}
const FROZEN_MASTERY := {"sword": 15, "wand": 12}

var _view: SubViewport
var _owns: bool


class OrdinaryFixtureStager extends V101ProfileRuntime.MemoryRewardStager:
	var _pilot: V101ConquestRewards.Pilot
	var count: int = 0

	func _init(pilot: V101ConquestRewards.Pilot) -> void:
		_pilot = pilot

	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		var result := V101ConquestRewards.stage(profile, owner, claims, table, _pilot, draws, diag)
		if result.is_empty() or not diag.is_valid():
			return null
		count += 1
		var batch := V101ProfileRuntime.MemoryRewardBatch.new()
		batch.profile = result.profile
		batch.receipts.assign(result.events)
		draws.state = result.rng_state  # Detached RNG; the real authority commits it only with this batch.
		return batch


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == name
	assert_true(safe, "Refuse all fixture writes outside an isolated bootstrap user root.")
	if not safe:
		return false
	for path: String in [V1, W1, W2]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing profile directory: " + path)
		if not empty:
			return false
	_owns = true
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	add_child(_view)
	return true


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	_view = null
	if not _owns:
		return
	for path: String in [W1, W2]:
		for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
			if FileAccess.file_exists(path + name):
				DirAccess.remove_absolute(path + name)
	_owns = false


func _hashes(directory: String = W2) -> Array[String]:
	var out: Array[String] = []
	for file: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := directory + file
		out.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "")
	return out


func _fixture_catalog() -> V101W2PlaytestPolicy:
	var diag := ValidationResult.new()
	var starters: Array[V101W2PlaytestPolicy.StarterRow] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var stat := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var main: Array[ItemRollRule] = []
		var affixes: Array[ItemRollRule] = []
		for quality: StringName in QUALITY:
			main.append(ItemRollRule.create(quality, &"", stat, StatRegistry.FLAT, 20, 23))
			if quality != &"bronze":
				affixes.append(ItemRollRule.create(quality, &"guard", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 1, 2))
				affixes.append(ItemRollRule.create(quality, &"stamina", StatRegistry.MAX_HP, StatRegistry.FLAT, 2, 3))
		var item := V101W2TrialWeaponDefinitions.compile_schema2_item(family, QUALITY, main, affixes, diag)
		assert_not_null(item, diag.summary())
		if item == null:
			return null
		starters.append(V101W2PlaytestPolicy.StarterRow.create(
			item, [ItemRolledValue.create(&"", stat, StatRegistry.FLAT, 20)]))
	var catalog := V101W2PlaytestPolicy.create(starters, diag)
	assert_not_null(catalog, diag.summary())
	return catalog


func _mount(policy: V101W2PlaytestPolicy = null) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	var diag := ValidationResult.new()
	var runtime := Fixture.make_w1(diag) if policy == null else Fixture.make_legacy_w2(null, diag, policy)
	assert_not_null(runtime, diag.summary())
	assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	_view.add_child(main)
	return main


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(main: Control, name: String) -> void:
	for step: String in PackPopupPlan.click_plan(main, name):
		if step == "PackClose":
			await get_tree().process_frame  # A step may have just rebuilt the modal; let it lay out.
		await _click_step(main, step)


func _click_step(main: Control, name: String) -> void:
	var button := main.find_child(name, true, false) as Button
	assert_not_null(button, name)
	if button == null:
		return
	assert_false(button.disabled, name)
	var point := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_view.push_input(move, true)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		_view.push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame


func _prime(policy: V101W2PlaytestPolicy, slot: int, full: bool) -> bool:
	var menu := _mount(policy)
	await get_tree().process_frame
	var game: MvpGame = menu.get("_game")
	var runtime: V101ProfileRuntime = menu.get("v101_profile_runtime")
	assert_not_null(game)
	assert_not_null(runtime)
	if game == null or runtime == null:
		return false
	if slot == 1:
		await _click(menu, "MenuInventory")
		await _click(menu, "Equip_item_1")
	else:
		# A valid persisted fixture setup via the same facade used by the
		# scrollable Pack; the actual combat entry still uses the Start button.
		var setup := game.equip("item_%d" % slot, runtime.revision())
		assert_true(setup.get("accepted", false), str(setup))
		if not setup.get("accepted", false):
			return false
	var seed := runtime.snapshot()
	var row: Dictionary = seed.characters.char_1
	row.run_seed = SEED
	row.exp = ExpFixtureData.w1_table().exp_to_next(1) - 100
	row.mastery_by_family = FROZEN_MASTERY.duplicate()
	if full:
		var diag := ValidationResult.new()
		var items := V101ItemWireCodec.decode(seed, policy.catalog(diag), diag)
		while items != null and items.inventory(&"char_1").size() < V101ProfileItems.PACK_CAPACITY:
			items = items.stage_admit(&"char_1", V101W2TrialWeaponDefinitions.schema2_template_id(&"slingshot"), &"bronze",
				[ItemRolledValue.create(&"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20)], [], diag)
		assert_not_null(items, diag.summary())
		if items == null:
			return false
		seed.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
		row.merge(V101ItemWireCodec.encode_location(items, &"char_1"), true)
		assert_true(diag.is_valid(), diag.summary())
	var saved: SaveResult = game.profile_store.save_snapshot(SaveSnapshot.create(seed))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	menu.set("_quit_checkpointed", true)
	menu.queue_free()
	await get_tree().process_frame
	return saved.succeeded()


func _open_ordinary(slot: int, full: bool = false) -> Dictionary:
	var policy := _fixture_catalog()
	if policy == null or not await _prime(policy, slot, full):
		return {}
	var main := _mount(policy)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	if game == null or runtime == null:
		fail_test("Expected actual isolated menu and typed profile.")
		return {}
	assert_eq(game.profile_store.save_directory, W2)
	assert_false(runtime.has_reward_pilot(), "Normal opt-in never installs this test adapter.")
	assert_eq(runtime.selected_row().first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	var diag := ValidationResult.new()
	# The only drop candidate is a labelled fixture. Runtime and this
	# exact existing staged policy share the same detached catalog.
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(
		policy.catalog(diag), [Equipment.FamilyWeight.create(&"slingshot", 1)], diag)
	assert_not_null(pilot, diag.summary())
	if pilot == null:
		return {}
	var stager := OrdinaryFixtureStager.new(pilot)
	assert_true(runtime.bind_playtest_memory_rewards(stager, diag), diag.summary())
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	if game.app_state != MvpGame.AppState.RUNNING:
		return {}
	var foe := _scheduled_foe(game)
	if foe == null:
		return {}
	return {"main": main, "game": game, "runtime": runtime, "policy": policy, "stager": stager, "foe": foe}


func _scheduled_foe(game: MvpGame) -> ActorRef:
	var host := game.session.host()
	for ignored: int in 40:
		if not game.session.is_running():
			break
		_park_all(host)
		for actor: CombatantSnapshot in host.snapshot().actors:
			if actor.team != Combatant.Team.ENEMY:
				continue
			var ref := actor.actor.actor
			var metadata := game.director.reward_metadata(ref)
			if metadata.get("spawn_id", &"") == FIRST_SPAWN:
				assert_eq(metadata.get("profile_id"), &"grunt")
				assert_eq(metadata.get("scale_wave"), 1)
				return ref
		game.step()
	fail_test("No real first scheduled ordinary foe with its authoritative wave metadata.")
	return null


func _park_all(host: SimulationHost) -> void:
	var bodies: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in sources.duplicate():
		if item is EnemyChaseSource:
			sources.erase(item)
	for actor: CombatantSnapshot in host.snapshot().actors:
		if actor.team == Combatant.Team.ENEMY:
			var body: Combatant = bodies[actor.actor.actor.actor_id]
			body.position = Vector2(640.0, 470.0)


func _target_near(game: MvpGame, target: ActorRef, distance: float) -> void:
	var bodies: Dictionary = game.session.host().get("_combatants")
	var hero: Combatant = bodies[game.director.player.actor_id]
	var body: Combatant = bodies[target.actor_id]
	body.position = hero.position + Vector2(distance, 0.0)


func _training_actor(game: MvpGame) -> ActorRef:
	# An ordinary typed training target without SpawnService entitlement.
	# It proves the pointer can trigger a real active and never yields a reward.
	var stats := StatBlock.create(10000, 1, 2)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 1.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"ordinary_training", &"w1", stats, StatBlock.new())
	spawn.team = Combatant.Team.ENEMY
	spawn.definition_id = &"ordinary_training"
	var action := ActionDef.new()
	action.action_id = &"ordinary_training_normal"
	action.origin_family_id = &"ordinary_training"
	action.cooldown_group = &"ordinary_training_lane"
	spawn.normal_action_id = action.action_id
	spawn.action_definitions = [action]
	var diag := ValidationResult.new()
	var actor := game.session.host().register_actor(spawn, diag)
	assert_not_null(actor, diag.summary())
	return actor


func _find_hit(game: MvpGame, victim: ActorRef, action: StringName, lethal: bool) -> SimEvent:
	for ignored: int in 220:
		var result := game.step()
		if result == null:
			break
		for hit: SimEvent in result.events:
			if (hit.type == SimEvent.ATTACK_HIT and hit.other_actor.equals(victim)
					and hit.action_def_id == action and hit.killed == lethal):
				return hit
	fail_test("Missing required real typed hit: %s, lethal=%s" % [action, lethal])
	return null


func _receipt_watcher(game: MvpGame) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			receipts.append(event.duplicate(true))
	)
	return receipts


func _check_acceptance(c: Dictionary, before: Dictionary, rows: Array[Dictionary],
		family: String, full: bool = false) -> Dictionary:
	var runtime: V101ProfileRuntime = c.runtime
	var stager: OrdinaryFixtureStager = c.stager
	assert_eq(stager.count, 1)
	assert_eq(rows.size(), 1)
	if rows.is_empty():
		return {}
	var report := rows[0]
	var accepted := runtime.snapshot()
	var hero: Dictionary = accepted.characters.char_1
	assert_eq(report.spawn_id, String(FIRST_SPAWN))
	assert_eq(report.origin_family, family)
	assert_eq(report.exp, 100)
	assert_eq(report.loot_family_id, "slingshot")
	assert_eq(report.loot_quality_id, "bronze")
	assert_true(report.loot_first_ordinary_offer)
	assert_eq(report.wallet_credit, {"gold": 3, "cogs": 1, "capped_gold": 0, "capped_cogs": 0})
	assert_eq(hero.wallet, WALLET)
	assert_eq(hero.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(hero.reward_claim_ids, [CLAIM])
	assert_eq(hero.mastery_by_family, FROZEN_MASTERY, "This existing adapter has no mastery binding.")
	assert_eq(hero.level, 2)
	assert_eq(hero.exp, 0)
	assert_eq(hero.earned_attribute_points, 5)
	assert_eq(hero.unspent_attribute_points, 5)
	if full:
		assert_eq(report.loot_status, LootDelivery.STATUS_REJECTED)
		assert_eq(report.loot_rejection_reason, "inventory_full")
		assert_false(report.has("loot_item_instance_id"))
		assert_eq(hero.inventory.size(), V101ProfileItems.PACK_CAPACITY)
		assert_eq(accepted.item_instances, before.item_instances)
		assert_eq(accepted.next_item_counter, before.next_item_counter)
		assert_true(String(c.main.get("_feedback")).contains("INVENTORY FULL"))
	else:
		assert_eq(report.loot_status, LootDelivery.STATUS_ADMITTED)
		assert_eq(report.loot_item_instance_id, "item_6")
		assert_eq(hero.inventory.back(), "item_6")
		assert_eq(accepted.next_item_counter, 7)
		var item := runtime.item(&"item_6")
		assert_not_null(item)
		if item != null:
			assert_eq(item.roll_schema_version(), V101ItemTemplate.ROLL_SCHEMA_V2)
			assert_eq(item.affixes().size(), 0)
			assert_eq(item.main_stats()[0].value, 21)
	return accepted


func _reopen(c: Dictionary, accepted: Dictionary) -> void:
	var main: Control = c.main
	main.set("_quit_checkpointed", true)
	main.queue_free()
	await get_tree().process_frame
	var reopened := _mount(c.policy)
	await get_tree().process_frame
	var runtime: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(runtime)
	if runtime != null:
		assert_eq(runtime.snapshot(), accepted)
		assert_false(runtime.has_reward_pilot(), "The ordinary fixture dependency is never restored from save bytes.")


func test_real_ordinary_gear_wallet_xp_after_swapping_and_casting_fixed_tick_memory_then_retry_return() -> void:
	if not _guard():
		return
	var c := await _open_ordinary(1)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var main: Control = c.main
	var host := game.session.host()
	var hero := game.director.player
	var events := _receipt_watcher(game)
	await _click(main, "CombatInventory")
	await _click(main, "Equip_item_4")
	for step: int in 60:
		if runtime.weapon_family() == &"gloves":
			break
		game.step()
	assert_eq(runtime.weapon_family(), &"gloves")
	assert_true(game.director.player.equals(hero), "Live swap does not respawn the player.")
	if bool(main.get("_inventory_open")):
		await _click(main, "CombatInventory")
	var target := _training_actor(game)
	if target == null:
		return
	_target_near(game, target, 24.0)
	for step: int in 90:
		if game.get_read_model().w2_weapon_active.get("ready", false):
			break
		game.step()
	main.call("_refresh", game.get_read_model())
	await get_tree().process_frame
	await _click(main, "W2WeaponActive")
	assert_not_null(_find_hit(game, target, &"w2_gloves_active", false))
	assert_true(events.is_empty(), "Training target never owned a wave entitlement.")
	assert_true(host.remove_actor(target))
	_park_all(host)
	_target_near(game, c.foe, 24.0)
	var before := runtime.snapshot()
	var files := _hashes()
	assert_ne(files[0], "")
	assert_ne(files[1], "")
	var previous_revision := runtime.revision()
	var actor := host.actor_state(hero)
	var previous_hp := actor.hp()
	var previous_max := actor.max_hp()
	var draws: RandomNumberGenerator = game.get("_loot_rng")
	var previous_rng := draws.state
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(stage: String) -> bool:
		if stage != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	var hit := _find_hit(game, c.foe, &"w2_gloves_normal", true)
	assert_not_null(hit)
	if hit == null:
		return
	assert_eq(writes, [0])
	assert_eq(_hashes(), files)
	assert_eq(draws.state, previous_rng)
	assert_eq(runtime.revision(), previous_revision + 1)
	assert_eq(runtime.durable_revision(), previous_revision)
	assert_eq(actor.level(), 2)
	assert_eq(actor.hp() - previous_hp, actor.max_hp() - previous_max)
	assert_eq(actor.effective_primary_snapshot().family_id(), &"gloves")
	var accepted := _check_acceptance(c, before, events, "gloves")
	if accepted.is_empty():
		return
	await _click(main, "ReturnToMenu")
	assert_eq(writes, [1])
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(_hashes(), files)
	game.profile_store.fault_hook = Callable()
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), accepted)
	assert_eq(c.stager.count, 1)
	assert_eq(events.size(), 1)
	assert_eq(_hashes(W1), ["", ""])
	assert_eq(_hashes(V1), ["", ""])
	await _reopen(c, accepted)


func test_real_full_pack_keeps_xp_currency_and_offer_consumption_on_periodic_retry() -> void:
	if not _guard():
		return
	var c := await _open_ordinary(4, true)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var files := _hashes()
	var before := runtime.snapshot()
	var events := _receipt_watcher(game)
	var milliseconds: Array[int] = [700_000]
	game.set("_v101_autosave_time_source", func() -> int: return milliseconds[0])
	_target_near(game, c.foe, 24.0)
	assert_not_null(_find_hit(game, c.foe, &"w2_gloves_normal", true))
	assert_eq(_hashes(), files)
	var accepted := _check_acceptance(c, before, events, "gloves", true)
	if accepted.is_empty():
		return
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(stage: String) -> bool:
		if stage != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	game.clock().process_window_frame(0.0, false)
	milliseconds[0] += 9_999
	game.clock().process_window_frame(0.0, false)
	assert_eq(writes, [0])
	milliseconds[0] += 1
	game.clock().process_window_frame(0.0, false)
	assert_eq(writes, [1])
	assert_eq(_hashes(), files)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(c.stager.count, 1)
	game.profile_store.fault_hook = Callable()
	milliseconds[0] += 10_000
	game.clock().process_window_frame(0.0, false)
	assert_false(runtime.has_checkpoint_changes())
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), accepted)
	assert_eq(c.stager.count, 1)
	assert_eq(events.size(), 1)


func test_actual_projectile_and_player_retire_same_step_ordinary_award_no_revive_or_clear() -> void:
	if not _guard():
		return
	var c := await _open_ordinary(3)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var host := game.session.host()
	var player := game.director.player
	var foe: ActorRef = c.foe
	var body := host.actor_state(player)
	var before := runtime.snapshot()
	var files := _hashes()
	var events := _receipt_watcher(game)
	var sources: Array[IntentSource] = host.get("_sources")
	sources.clear() # Deterministic setup, not a separate gameplay path.
	_target_near(game, foe, 30.0)
	for ignored: int in 42:
		if host.tick() >= 42:
			break
		if game.step() == null:
			fail_test("Expected a running fixed-step arena before launch.")
			return
	assert_eq(host.tick(), 42)
	var seq: Dictionary = host.get("_last_sequence")
	assert_eq(host.submit_attack(AttackIntent.create(int(seq.get(player.actor_id, 0)) + 1, player, foe)), &"")
	var arrival := -1
	while host.tick() < 59:
		var frame := game.step()
		if frame == null:
			fail_test("The real authored Wand projectile did not reach the test tick.")
			return
		for event: SimEvent in frame.events:
			if event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(player):
				arrival = int(event.trajectory["arrival_tick"])
	assert_eq(arrival, 60)
	if arrival != 60:
		return
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(stage: String) -> bool:
		if stage != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	# The isolated injury just arranges the player's lethal state. Actual
	# Wand contact on the enemy, typed deaths, spawns and reward receipt use
	# normal synchronous runtime events; no reward callback is injected.
	var lethal := StatBlock.create(1, body.hp() + body.final_stats().physical_def, 0)
	assert_true(body.apply_damage(DamageRequest.create_v101(
		player, player, lethal, DamageRequest.PHYSICAL, StatRegistry.BPS)).killed)
	var finished := game.step()
	assert_not_null(finished)
	if finished == null:
		return
	var deaths: Array[int] = []
	for event: SimEvent in finished.events:
		if event.type == SimEvent.ACTOR_DIED:
			deaths.append(event.actor.actor_id)
	assert_eq(deaths, [player.actor_id, foe.actor_id])
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_null(host.actor_state(player))
	assert_eq(body.level(), 1, "The retired body was not reconciled or revived.")
	assert_eq(body.hp(), 0)
	assert_false(game.director.run.conquered())
	assert_eq(writes, [1], "Only the normal death checkpoint tried a disk write.")
	assert_eq(_hashes(), files)
	var accepted := _check_acceptance(c, before, events, "wand")
	if accepted.is_empty():
		return
	assert_eq(accepted.characters.char_1.world_progress, before.characters.char_1.world_progress)
	assert_false(accepted.characters.char_1.world_progress.foundation_complete)  # EXT-60
	game.profile_store.fault_hook = Callable()
	await get_tree().process_frame
	await _click(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(runtime.snapshot().item_instances, accepted.item_instances)
	assert_eq(runtime.snapshot().characters.char_1.wallet, WALLET)
	assert_eq(runtime.snapshot().characters.char_1.level, 2)
	assert_eq(c.stager.count, 1)
	assert_eq(events.size(), 1)
	await _reopen(c, runtime.snapshot())


func test_explicit_w1_fixture_still_awards_legacy_item_mastery_zero_w2_wallet() -> void:
	if not _guard():
		return
	var main := _mount()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return
	assert_eq(game.profile_store.save_directory, W1)
	assert_false(runtime.uses_w2_playtest())
	await _click(main, "MenuInventory")
	await _click(main, "Equip_item_1")
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var foe := _scheduled_foe(game)
	if foe == null:
		return
	var received := _receipt_watcher(game)
	_target_near(game, foe, 24.0)
	assert_not_null(_find_hit(game, foe, &"w1_sword_normal", true))
	assert_eq(received.size(), 1)
	if received.is_empty():
		return
	assert_eq(received[0].loot_status, LootDelivery.STATUS_ADMITTED)
	assert_false(received[0].has("wallet_credit"))
	assert_false(received[0].has("loot_quality_id"))
	var row := runtime.selected_row()
	assert_eq(row.exp, 100)
	@warning_ignore("integer_division")
	var legacy_mastery: int = 100 * ExpFixtureData.W1_MASTERY_RATIO_BPS / StatRegistry.BPS
	assert_eq(row.mastery_by_family, {"sword": legacy_mastery})
	assert_eq(row.wallet, {"gold": "0", "cogs": "0"})
	assert_eq(_hashes(W2), ["", ""])
	assert_eq(_hashes(V1), ["", ""])
