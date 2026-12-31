extends GutTest
## Exercises the real launch dispatcher, approved tables, normal combat,
## and existing save writer. Only CLI args and deterministic fixture state
## are supplied to product entry; legacy comparison uses explicit test fixtures.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const OWNER = V101W2PlaytestPolicy.SAVE_DIRECTORY
const V1 = "user://saves/"
const SEED: int = 2
# A disposable before-kill checkpoint whose ordinary W2 draw naturally
# produces Sword Bronze +21 (same family as the equipped starter +20).
const UPGRADE_SEED: int = 1457
const FIRST_SPAWN: StringName = &"w1c0s0"
const CLAIM: String = "char_1|1|w1c0s0"
const WALLET := {"gold": "23", "cogs": "1"} # 3 from the kill, 20 from EXT-72 "First kill: Grunt".
const FROZEN_MASTERY := {"sword": 15, "wand": 12}
const NOTICE := "W2 REWARD PLAYTEST · MASTERY ON"

var _view: SubViewport
var _owns: bool


class ArgsMain extends "res://game/presentation/mvp/mvp_main.gd":
	var user_args: PackedStringArray
	func _launch_user_args() -> PackedStringArray:
		return user_args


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
	for path: String in [V1, W1, OWNER, W2]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing profile directory: " + path)
		if not empty:
			return false
	_owns = true
	DirAccess.remove_absolute("user://pack_slot_layout.cfg")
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
	for path: String in [W1, OWNER, W2]:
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


func _mount_editor_playtest() -> Control:
	# The F5 preset supplies the user argument automatically. Test the
	# user side of the same -- separator through the original main scene.
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var args := String(ProjectSettings.get_setting("editor/run/main_run_args", "")).split(" ", false)
	var separator := args.find("--")
	assert_gt(separator, 0)
	var user_args := args.slice(separator + 1)
	assert_eq(user_args, PackedStringArray([V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG]))
	return _mount(user_args)


func _mount(args: PackedStringArray, fixture: V101ProfileRuntime = null) -> Control:
	var main := MAIN.instantiate() as Control
	if fixture != null:
		main.set_script(Fixture)
		assert_true(bool(main.call("inject_fixture", null, fixture)))
	else:
		main.set_script(ArgsMain)
		main.set("user_args", args)
	_view.add_child(main)
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	if runtime != null and runtime.offline != null:
		# Compare reward and checkpoint state at the same UTC second across scene reloads.
		runtime.offline.utc_now = func(): return 1700000000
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


func _prime(slot: int, full: bool, cap: bool) -> bool:
	var menu := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = menu.get("_game")
	var runtime: V101ProfileRuntime = menu.get("v101_profile_runtime")
	assert_not_null(game)
	assert_not_null(runtime)
	if game == null or runtime == null:
		return false
	var marker := menu.find_child("W2PlaytestNotice", true, false) as Label
	assert_not_null(marker)
	if marker != null:
		assert_eq(marker.text, NOTICE)
	assert_eq(game.get_read_model().w2_reward_mode, "approved_trial")
	assert_eq(game.profile_store.save_directory, W2)
	var starter := runtime.snapshot()
	assert_eq(starter.next_item_counter, 6)
	assert_eq(starter.item_instances.size(), 5)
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
	row.run_seed = UPGRADE_SEED if slot == 1 else SEED
	row.exp = ExpFixtureData.w1_table().exp_to_next(1) - 100
	row.mastery_by_family = FROZEN_MASTERY.duplicate()
	if cap:
		row.wallet = {"gold": str(SaveWireNumbers.MAX_SAFE_INTEGER), "cogs": "0"}
	if full:
		var diag := ValidationResult.new()
		var policy := V101W2PlaytestPolicy.create_reward_kit(diag)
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


func _open(slot: int, full: bool = false, cap: bool = false) -> Dictionary:
	if not await _prime(slot, full, cap):
		return {}
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	assert_not_null(runtime)
	if game == null or runtime == null:
		return {}
	assert_true(runtime.uses_w2_reward_playtest())
	assert_eq(runtime.selected_row().first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	assert_eq(game.leveling_table.base_exp, {"grunt": 100, "swarmer": 100, "brute": 150})
	assert_eq(game.leveling_table.boss_exp, {"hollow_warden": 400})
	assert_eq(game.leveling_table.exp_scale_pct_per_wave, 0)
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var foe := _scheduled_foe(game)
	if foe == null:
		return {}
	return {"main": main, "game": game, "runtime": runtime, "foe": foe}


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
		family: String, full: bool = false, cap: bool = false) -> Dictionary:
	var runtime: V101ProfileRuntime = c.runtime
	assert_eq(rows.size(), 1)
	if rows.is_empty():
		return {}
	var report := rows[0]
	var accepted := runtime.snapshot()
	var hero: Dictionary = accepted.characters.char_1
	assert_eq(report.spawn_id, String(FIRST_SPAWN))
	assert_eq(report.origin_family, family)
	assert_eq(report.exp, 100)
	assert_true(V101ItemTemplate.TRIAL_FAMILIES.has(StringName(report.loot_family_id)))
	assert_eq(report.loot_quality_id, "bronze")
	assert_true(report.loot_first_ordinary_offer)
	assert_eq(report.wallet_credit, {"gold": 0 if cap else 3, "cogs": 1, "capped_gold": 3 if cap else 0, "capped_cogs": 0})
	assert_eq(hero.wallet, {"gold": str(SaveWireNumbers.MAX_SAFE_INTEGER), "cogs": "1"} if cap else WALLET)
	assert_eq(hero.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(hero.reward_claim_ids, [CLAIM])
	var bank := FROZEN_MASTERY.duplicate()
	bank[family] = int(bank.get(family, 0)) + 100
	assert_eq(hero.mastery_by_family, bank, "The actual landed weapon earns the same ordinary 1 XP once.")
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
		if cap:
			assert_true(String(c.main.get("_feedback")).contains("WALLET LIMIT"))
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
			assert_true(item.main_stats()[0].value >= 20 and item.main_stats()[0].value <= 22)
	return accepted


## Superseded by LOOP_SYSTEMS 1 T14: RETURN TO MENU saves the Director state (IDLE_MENU).
## Only that field may differ from the accepted profile.
func _after_menu_exit(runtime: V101ProfileRuntime, accepted: Dictionary) -> Dictionary:
	var expected := accepted.duplicate(true)
	expected["characters"][String(runtime.selected_id())]["loop"]["director"]["last_state"] = "IDLE_MENU"
	return expected


func _reopen(c: Dictionary, accepted: Dictionary) -> Control:
	var main: Control = c.main
	main.set("_quit_checkpointed", true)
	main.queue_free()
	await get_tree().process_frame
	var reopened := _mount_editor_playtest()
	await get_tree().process_frame
	var runtime: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(runtime)
	if runtime != null:
		assert_eq(runtime.snapshot(), accepted)
		assert_true(runtime.uses_w2_reward_playtest(), "The approved mode binds once again on cold launch.")
		assert_eq(runtime.snapshot().next_item_counter, accepted.next_item_counter)
		var marker := reopened.find_child("W2PlaytestNotice", true, false) as Label
		assert_not_null(marker)
		if marker != null:
			assert_eq(marker.text, NOTICE)
	return reopened


func test_reward_flag_real_ordinary_kill_stages_once_and_return_fault_does_not_reroll() -> void:
	if not _guard():
		return
	var c := await _open(1)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var events := _receipt_watcher(game)
	var files := _hashes()
	var before := runtime.snapshot()
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(stage: String) -> bool:
		if stage != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	_target_near(game, c.foe, 24.0)
	assert_not_null(_find_hit(game, c.foe, &"w1_sword_normal", true))
	assert_eq(writes, [0])
	assert_eq(_hashes(), files, "No per-kill disk writes.")
	var accepted := _check_acceptance(c, before, events, "sword")
	if accepted.is_empty():
		return
	assert_true(String(c.main.get("_feedback")).contains("GOLD +3"))
	assert_true(String(c.main.get("_feedback")).contains("COGS +1"))
	await _click(c.main, "ReturnToMenu")
	assert_eq(writes, [1])
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(_hashes(), files)
	game.profile_store.fault_hook = Callable()
	await _click(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	accepted = _after_menu_exit(runtime, accepted)
	assert_eq(runtime.snapshot(), accepted)
	assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), accepted)
	assert_eq(events.size(), 1)
	assert_eq(events[0].loot_family_id, "sword")
	assert_eq(runtime.item(&"item_6").main_stats()[0].value, 21)
	assert_eq(runtime.item(&"item_1").main_stats()[0].value, 20)
	var after_return := _hashes()
	await _click(c.main, "MenuInventory")
	var view_drop := c.main.find_child("Item_item_6", true, false) as Control
	assert_not_null(view_drop)
	if view_drop != null:
		assert_true(c.main.get_viewport_rect().has_point(view_drop.get_global_rect().get_center()),
			"The new drop is a visible Pack cell; no scrolling is needed before clicking.")
	await _click(c.main, "Item_item_6")
	await _click(c.main, "PackShowRolls")
	var selected := c.main.find_child("SelectedItemRolls", true, false) as Label
	var equipped := c.main.find_child("EquippedItemRolls", true, false) as Label
	assert_not_null(selected)
	assert_not_null(equipped)
	if selected != null and equipped != null:
		assert_true(selected.is_visible_in_tree() and equipped.is_visible_in_tree())
		assert_string_contains(selected.text, "+21")
		assert_string_contains(equipped.text, "+20")
	assert_eq(_hashes(), after_return, "Comparing the real upgrade remains read-only.")
	assert_eq(_hashes(W1), ["", ""])
	assert_eq(_hashes(OWNER), ["", ""])
	await _reopen(c, accepted)


func test_reward_flag_full_pack_and_capped_gold_keep_xp_cogs_and_first_offer_receipt() -> void:
	if not _guard():
		return
	var c := await _open(4, true, true)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	var events := _receipt_watcher(game)
	var files := _hashes()
	var before := runtime.snapshot()
	_target_near(game, c.foe, 24.0)
	assert_not_null(_find_hit(game, c.foe, &"w2_gloves_normal", true))
	assert_eq(_hashes(), files)
	var accepted := _check_acceptance(c, before, events, "gloves", true, true)
	if accepted.is_empty():
		return
	await _click(c.main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	accepted = _after_menu_exit(runtime, accepted)
	assert_eq(runtime.snapshot(), accepted)
	await _reopen(c, accepted)


func test_actual_projectile_and_player_retire_same_step_ordinary_award_no_revive_or_clear() -> void:
	if not _guard():
		return
	var c := await _open(3)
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
	assert_eq(events.size(), 1)
	await _reopen(c, runtime.snapshot())


func test_mode_conflict_bad_option_and_unbound_reward_store_refuse_before_save_io() -> void:
	if not _guard():
		return
	var dir_existed := DirAccess.dir_exists_absolute(W2)
	var diag := ValidationResult.new()
	var kit := V101W2PlaytestPolicy.create_reward_kit(diag)
	var bare := V101ProfileRuntime.create_playtest(kit, diag)
	assert_not_null(bare, diag.summary())
	if bare == null:
		return
	assert_false(bare.initialize(2).has_profile(), "Refuse the reserved reward store without its composer.")
	var old := V101W2PlaytestPolicy.create_owner_kit(diag)
	assert_false(V101ProfileBootstrap.initialize(old.create_store(diag), 2, {}, kit).has_profile(),
		"A reward catalog cannot open the narrower old owner save.")
	assert_false(V101ProfileBootstrap.initialize(kit.create_store(diag), 2, {}, old).has_profile(),
		"An old owner catalog cannot open the reward save.")
	assert_false(V101ProfileBootstrap.initialize(kit.create_store(diag), 2).has_profile(),
		"The reserved reward save cannot be opened without its paired policy.")
	var controls := [[V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG, V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG],
		[V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG, V101W2PlaytestPolicy.LAUNCH_FLAG],
		[V101W2PlaytestPolicy.LAUNCH_FLAG, V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG],
		[V101W2PlaytestPolicy.LAUNCH_FLAG],
		[V101W2PlaytestPolicy.REWARD_LAUNCH_FLAG + "=wrong"], ["--w2-reward-playtes"]]
	for args: Array in controls:
		var refused := _mount(PackedStringArray(args))
		await get_tree().process_frame
		assert_null(refused.get("_game"))
		assert_false(refused.get("_profile_ready"))
		var start := refused.find_child("StartRun", true, false) as Button
		assert_not_null(start)
		if start != null:
			assert_true(start.disabled)
		refused.free()
	assert_eq(_hashes(W1), ["", ""])
	assert_eq(_hashes(OWNER), ["", ""])
	assert_eq(_hashes(W2), ["", ""])
	assert_eq(DirAccess.dir_exists_absolute(W2), dir_existed)


func test_historical_fixtures_keep_their_catalogs_and_no_args_product_opens_only_reward_store() -> void:
	if not _guard():
		return
	for old_opt_in: bool in [false, true]:
		var diag := ValidationResult.new()
		var fixture := Fixture.make_legacy_w2(null, diag) if old_opt_in else Fixture.make_w1(diag)
		assert_not_null(fixture, diag.summary())
		if fixture == null:
			return
		var main := _mount(PackedStringArray(), fixture)
		await get_tree().process_frame
		var game: MvpGame = main.get("_game")
		var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
		assert_not_null(game)
		assert_not_null(runtime)
		if game == null or runtime == null:
			return
		assert_eq(game.profile_store.save_directory, OWNER if old_opt_in else W1)
		assert_false(runtime.uses_w2_reward_playtest())
		assert_eq(runtime.snapshot().item_instances.size(), 5 if old_opt_in else 2)
		var marker := main.find_child("W2PlaytestNotice", true, false) as Label
		if old_opt_in:
			assert_not_null(marker)
			if marker != null:
				assert_eq(marker.text, "W2 PLAYTEST · NO LOOT / XP")
		else:
			assert_null(marker)
		# A legitimate equip persists a second copy in the old namespace.
		await _click(main, "MenuInventory")
		await _click(main, "Equip_item_1")
		main.set("_quit_checkpointed", true)
		main.free()
	var old_files := _hashes(OWNER)
	var w1_files := _hashes(W1)
	for files: Array in [old_files, w1_files]:
		assert_ne(files[0], "")
		assert_ne(files[1], "")
	assert_eq(_hashes(W2), ["", ""], "Explicit historical fixtures do not open the earned save.")
	var reward := _mount(PackedStringArray())
	await get_tree().process_frame
	assert_true(reward.get("_profile_ready"))
	var rewarded: V101ProfileRuntime = reward.get("v101_profile_runtime")
	assert_not_null(rewarded)
	if rewarded != null:
		assert_true(rewarded.uses_reward_playtest_rank1())
		assert_eq(rewarded.bound_store().save_directory, W2)
		assert_eq(rewarded.snapshot().item_instances.size(), 5)
	assert_eq(_hashes(OWNER), old_files)
	assert_eq(_hashes(W1), w1_files)
	assert_ne(_hashes(W2)[0], "")


func test_earned_base_point_commits_from_the_menu_and_survives_cold_launch() -> void:
	if not _guard():
		return
	var c := await _open(1)
	if c.is_empty():
		return
	var game: MvpGame = c.game
	var runtime: V101ProfileRuntime = c.runtime
	_target_near(game, c.foe, 24.0)
	assert_not_null(_find_hit(game, c.foe, &"w1_sword_normal", true))
	assert_eq(runtime.selected_row().unspent_attribute_points, 5)
	var in_combat := game.allocate_base_attribute(&"str", runtime.selected_id(), runtime.revision())
	assert_false(in_combat.accepted)
	await _click(c.main, "ReturnToMenu")
	var revision := runtime.revision()
	var before := runtime.snapshot()
	var files := _hashes()
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	await _click(c.main, "Allocate_str")
	assert_eq(runtime.snapshot(), before)
	assert_eq(runtime.revision(), revision)
	assert_eq(_hashes(), files)
	game.profile_store.fault_hook = Callable()
	await _click(c.main, "Allocate_str")
	var expected := before.duplicate(true)
	expected.characters.char_1.attribute_allocations.str = 1
	expected.characters.char_1.unspent_attribute_points = 4
	assert_eq(runtime.snapshot(), expected)
	assert_eq(runtime.revision(), revision + 1)
	var label := c.main.find_child("UnspentAttributePoints", true, false) as Label
	assert_not_null(label)
	if label != null:
		assert_string_contains(label.text, "4")
	assert_false(game.allocate_base_attribute(&"agi", runtime.selected_id(), revision).accepted)
	assert_false(game.allocate_base_attribute(&"agi", &"char_2", runtime.revision()).accepted)
	assert_eq(runtime.snapshot(), expected)
	var reopened := await _reopen(c, expected)
	var cold_game: MvpGame = reopened.get("_game")
	var cold_runtime: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	if cold_game == null or cold_runtime == null:
		return
	# Gloves applies its existing +3% STR to the allocated point on actual entry.
	assert_true(cold_game.equip("item_4", cold_runtime.revision()).accepted)
	await _click(reopened, "StartRun")
	assert_eq(cold_game.app_state, MvpGame.AppState.RUNNING)
	var actor := cold_game.session.host().actor_state(cold_game.get("_player"))
	assert_not_null(actor)
	if actor == null:
		return
	var primary := actor.effective_primary_snapshot()
	assert_not_null(primary)
	if primary != null:
		assert_eq(primary.family_id(), &"gloves")
		assert_eq(primary.value_q(AttributeAllocation.STR), 10300)


func _send_keyboard_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		_view.push_input(event)
		await get_tree().process_frame
	await get_tree().process_frame


func _tab_to(button_name: String, max_tabs: int = 12) -> bool:
	var visited: Array[String] = []
	for step: int in range(max_tabs + 1):
		var focused := _view.gui_get_focus_owner()
		visited.append(String(focused.name) if focused != null else "<none>")
		if focused is Button and focused.name == button_name and not focused.disabled:
			return true
		if step < max_tabs:
			await _send_keyboard_key(KEY_TAB)
	assert_true(false, "Tab did not reach %s; visited %s" % [button_name, str(visited)])
	return false


func test_keyboard_only_pack_equip_start_four_times_and_return() -> void:
	if not _guard():
		return
	var main := _mount(PackedStringArray())
	await get_tree().process_frame
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	if game == null:
		return
	assert_eq(game.get_read_model().w2_reward_mode, "approved_trial")
	assert_true(game.get_read_model().equipment.is_empty(), "Start with the actual unequipped Base profile.")
	assert_false(game.get_read_model().can_start)
	if not await _tab_to("MenuInventory"):
		return
	await _send_keyboard_key(KEY_ENTER)
	assert_not_null(main.find_child("PackAndEquipment", true, false))
	assert_eq(_view.gui_get_focus_owner(), main.find_child("PackClose", true, false),
		"Opening the Pack puts keyboard focus inside the modal.")
	if not await _tab_to("Item_item_1"):
		return
	await _send_keyboard_key(KEY_ENTER)
	if not await _tab_to("Equip_item_1"):
		return
	await _send_keyboard_key(KEY_ENTER)
	var equipped: Dictionary = game.get_read_model().equipment.get("weapon", {})
	assert_eq(equipped.get("item_instance_id"), "item_1")
	assert_true(game.get_read_model().can_start)
	assert_true(main.find_child("PackPopup", true, false).is_ancestor_of(_view.gui_get_focus_owner()),
		"Equipping keeps a live focus inside the open modal.")
	await _send_keyboard_key(KEY_ESCAPE)
	assert_not_null(main.find_child("PackAndEquipment", true, false), "Escape dismisses the pinned card first.")
	await _send_keyboard_key(KEY_ESCAPE)
	assert_null(main.find_child("PackAndEquipment", true, false))
	assert_eq(_view.gui_get_focus_owner(), main.find_child("MenuInventory", true, false),
		"Escape returns focus to the control that opened the Pack.")
	# M2.1: the four empty roster slots are four more stops between the Pack entry and Start.
	if not await _tab_to("StartRun", 16):
		return
	await _send_keyboard_key(KEY_ENTER)
	assert_eq(game.get_read_model().app_state, "RUNNING")
	assert_eq(int(game.get_read_model().time_scale), 1)
	if not await _tab_to("CycleSpeed"):
		return
	for scale: int in [2, 3, 4, 1]:
		await _send_keyboard_key(KEY_ENTER)
		assert_eq(int(game.get_read_model().time_scale), scale)
	if not await _tab_to("ReturnToMenu"):
		return
	await _send_keyboard_key(KEY_ENTER)
	assert_eq(game.get_read_model().app_state, "MENU")
	assert_eq(game.get_read_model().equipment.get("weapon", {}).get("item_instance_id"), "item_1")
