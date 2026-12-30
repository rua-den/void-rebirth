extends "res://tests/integration/V101_W1_ACTIONS/v101_entry_case.gd"
## The actual default scene, including zero-override startup in a guarded canonical scratch profile.
## No new scene, public launch flag, or real player save.
## EXT-60: v4 world records; new profiles are save version 4, v2 is an upgrade input.


func test_real_main_scene_binds_base_menu_both_weapons_and_reopened_progress() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var main := _open(_store())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_eq(game.get_read_model()["selected_character_id"], "char_1")
	assert_true(_has_heading(main, "Kane"), "The actual unequipped protagonist is named in the menu.")
	var supplied := game.get_read_model()
	supplied["player_display_name"] = "  Explicit Name  "
	assert_eq(PICKER.player_display_name(supplied), "  Explicit Name  ", "Keep a provided name unchanged.")
	supplied["player_display_name"] = "   "
	assert_eq(PICKER.player_display_name(supplied), "Kane", "Blank display text does not mask the fallback.")
	assert_true(_button(main, "StartRun").disabled)
	assert_false(_button(main, "Select_char_1").disabled)
	assert_true(_button(main, "Select_char_1").text.begins_with("BASE"), "The class chooser still says BASE.")
	_press(main, "MenuInventory")
	await get_tree().process_frame
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		assert_not_null(main.find_child("Slot_%s" % slot, true, false))
	var old_revision: int = game.get_read_model()["profile_revision"]
	_press(main, "Equip_item_1")
	await get_tree().process_frame
	assert_eq(game.get_read_model()["weapon_family"], "sword")
	assert_eq(game.get_read_model()["stats"]["physical_atk"], 125)
	assert_false(game.equip("item_2", old_revision).accepted, "Stale rendered revision.")
	_press(main, "StartRun")
	game.clock().set_process(false)
	await get_tree().process_frame
	assert_true(_has_heading(main, "Kane"), "The existing Sword combat HP plate names the protagonist.")
	assert_eq(game.get_read_model()["selected_character_id"], "char_1")
	assert_false(game.equip("item_2", game.get_read_model()["profile_revision"]).accepted, "No live equip.")
	_test_contact(game, &"sword")
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame

	_press(main, "MenuInventory")
	await get_tree().process_frame
	_press(main, "Equip_item_2")
	await get_tree().process_frame
	assert_eq(game.get_read_model()["weapon_family"], "wand")
	assert_eq(game.get_read_model()["stats"]["magic_atk"], 105)
	_press(main, "StartRun")
	game.clock().set_process(false)
	await get_tree().process_frame
	assert_true(_has_heading(main, "Kane"), "Wand does not replace the protagonist with the class or gear name.")
	_test_contact(game, &"wand")
	assert_true(game.stop_run().accepted)
	assert_true(game.request_quit_checkpoint().succeeded())
	var context: V101ProfileRuntime = main.get("v101_profile_runtime")
	var saved := context.snapshot()
	main.queue_free()
	await get_tree().process_frame
	var saved_hashes := _hashes()

	var reopened := _open(_store())
	await get_tree().process_frame
	var reopened_game: MvpGame = reopened.get("_game")
	var reopened_context: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(reopened_game.get_read_model()["selected_character_id"], "char_1")
	assert_eq(reopened_game.get_read_model()["weapon_family"], "wand")
	assert_eq(reopened_context.snapshot(), saved)
	assert_eq(reopened_context.selected_row()["attempt_counter"], 2)
	assert_eq(_hashes(), saved_hashes, "A name on a reopened heading cannot rewrite either save copy.")
	assert_true(_has_heading(reopened, "Kane"), "Cold mount of the same scene resolves the same display-only name.")


func test_real_main_preserves_valid_empty_profile_without_playable_base() -> void:
	var store := _store()
	assert_true(store.save_snapshot(SaveSnapshot.create(V101ProfileSaveCodec.new_profile())).succeeded())
	var hashes := _hashes()
	var main := _open(store)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_true(_button(main, "StartRun").disabled)
	assert_true(String(game.get_read_model()["last_message"]).contains("No playable Base"))
	assert_false(game.start_run(game.get_read_model()["profile_revision"]).accepted)
	assert_false(game.equip("item_1", game.get_read_model()["profile_revision"]).accepted)
	assert_true(game.request_focus_checkpoint().succeeded(), "No-write preservation result.")
	main.queue_free()
	await get_tree().process_frame
	assert_eq(_hashes(), hashes)


func test_real_main_requires_explicit_base_choice_when_another_rank_is_selected() -> void:
	var store := _store()
	var profile := V101ProfileSaveCodec.new_profile()
	var rank_one := V101ProfileSaveCodec.new_character("char_1", 123)
	rank_one.merge({"class_id": "warrior", "rank_id": "rank_1", "level": 30,
		"earned_attribute_points": 145, "unspent_attribute_points": 145}, true)
	profile["characters"] = {"char_1": rank_one, "char_2": V101ProfileSaveCodec.new_character("char_2", 456)}
	profile["last_character_id"] = "char_1"
	profile["next_character_counter"] = 3
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(profile, V101W1BattleContent.item_catalog(), diag)
	items = items.stage_admit(&"char_2", &"w1_starter_sword", &"bronze",
		V101W1BattleContent.starter_main_rolls(&"sword"), V101W1BattleContent.starter_affix_rolls(), diag)
	assert_not_null(items, diag.summary())
	if items == null:
		return
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"]["char_2"].merge(V101ItemWireCodec.encode_location(items, &"char_2"), true)
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var hashes := _hashes()
	var main := _open(store)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_true(_button(main, "StartRun").disabled)
	assert_false(game.start_run(game.get_read_model()["profile_revision"]).accepted)
	assert_false(_has_heading(main, "Kane"), "Incompatible char_1 is not the actual playable Base.")
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(_hashes(), hashes, "Boot did not replace the prior selection or save.")
	_press(main, "Select_char_2")
	await get_tree().process_frame
	assert_eq(game.get_read_model()["selected_character_id"], "char_2")
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["last_character_id"], "char_2")
	assert_true(_button(main, "StartRun").disabled, "Base is selected, but there is still no equipped weapon.")
	assert_true(_has_heading(main, "BASE"))
	assert_false(_has_heading(main, "Kane"), "The second Base does not inherit the protagonist name.")
	assert_true(game.equip("item_1", game.get_read_model()["profile_revision"]).accepted)
	await get_tree().process_frame
	_press(main, "StartRun")
	game.clock().set_process(false)
	await get_tree().process_frame
	assert_eq(game.get_read_model()["selected_character_id"], "char_2")
	assert_true(_has_heading(main, "BASE"), "The actual second Base HP plate remains BASE.")
	assert_false(_has_heading(main, "Kane"))
	assert_true(game.stop_run().accepted)


func test_real_main_never_starts_until_both_attempt_reservation_copies_commit() -> void:
	var store := _store()
	var main := _open(store)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_true(game.equip("item_1", game.get_read_model()["profile_revision"]).accepted)
	var writes: Array[int] = [0]
	store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return writes[0] == 2
	assert_false(game.start_run(game.get_read_model()["profile_revision"]).accepted)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(game.session.is_running())
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]["attempt_counter"], 1)
	var failed_wall: Array[int] = [0]
	_bind_autosave_wall(game, failed_wall)
	_auto_frame(game, failed_wall, 60_000)
	assert_eq(writes, [2], "A failed backup reservation never starts periodic writes from the menu.")
	store.fault_hook = Callable()
	assert_true(game.start_run(game.get_read_model()["profile_revision"]).accepted)
	game.clock().set_process(false)
	assert_eq(game.session.attempt_id(), 2)
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var wire: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + name))
		assert_eq(int(wire["characters"]["char_1"]["attempt_counter"]), 2)
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame


func test_real_main_stale_start_callback_cannot_reserve_an_attempt() -> void:
	var main := _open(_store())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	var initial_revision := runtime.revision()
	var old_actions: Dictionary = main.call("_screen_actions")
	var stale_start: Callable = old_actions["start"]
	assert_true(game.equip("item_2", initial_revision).accepted)
	var hashes := _hashes()
	var frozen := runtime.snapshot()
	var rejected: Array[StringName] = []
	game.action_rejected.connect(func(_id: int, command: StringName, reason: StringName) -> void:
		if command == &"start_run":
			rejected.append(reason))
	stale_start.call()
	assert_eq(rejected, [&"stale_profile_revision"])
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(game.session.is_running())
	assert_eq(runtime.selected_row()["attempt_counter"], 0)
	assert_eq(runtime.snapshot(), frozen)
	assert_eq(_hashes(), hashes)


func test_failed_binding_cannot_checkpoint_even_with_a_ready_v2_authority() -> void:
	var real_store := _store()
	var other_store := _store(OTHER_DIRECTORY)
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	var runtime := V101ProfileRuntime.create(real_store, catalog, diag)
	assert_true(runtime.initialize(123).has_profile())
	assert_true(runtime.menu_loadout(&"equip", &"item_1", runtime.revision(), true, diag))
	assert_true(runtime.can_start_conquest())
	var other := V101ProfileBootstrap.initialize(other_store, 999, catalog)
	assert_true(other.has_profile())
	assert_true(other_store.save_snapshot(other.snapshot).succeeded())
	var real_hashes := _hashes()
	var other_hashes := _hashes(OTHER_DIRECTORY)
	assert_eq(real_hashes.size(), 2)
	assert_eq(other_hashes.size(), 2)

	var game := MvpGame.new(other_store, null, null, Callable(), runtime)
	assert_eq(game.initialize().status, SaveLoadResult.STATUS_FAILED)
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_false(game.request_quit_checkpoint().succeeded())
	assert_eq(_hashes(), real_hashes, "No rotation or staging in the ready profile.")
	assert_eq(_hashes(OTHER_DIRECTORY), other_hashes, "No mutation in the conflicting store.")
	game.session.dispose()


func test_real_typed_base_maps_sword_and_wand_to_stock_grip_and_exact_contact_pose() -> void:
	var main := _open(_store(), 123)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var seen_rows: Array[Dictionary] = []
	game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void: seen_rows.append_array(rows))
	var old_start: Dictionary = {}
	for case: Array in [[&"sword", "item_1", "sword", "slash_1", 0.225], [&"wand", "item_2", "staff", "cast", 0.32]]:
		assert_true(game.equip(case[1], runtime.revision()).accepted)
		assert_true(game.start_run(runtime.revision()).accepted)
		game.clock().set_process(false)
		var rig := _base_rig(main)
		if rig == null:
			return
		assert_eq(rig.class_id, &"base", "Presentation must not substitute the real class ID.")
		assert_eq(game.get_read_model()["class_id"], "base")
		assert_eq(rig.body_renderer().get_equipment(), case[2])
		if not old_start.is_empty():
			var stale_rows: Array[Dictionary] = [old_start]
			main.call("_on_combat_events_resolved", stale_rows)
			assert_eq(rig.resolved_action_pose_time(), -1.0, "Stale prior generation did not restart a pose.")
		var start := _first_typed_start(game, case[0])
		assert_not_null(start)
		if start == null:
			return
		assert_eq(rig.rendered_motion_id(), case[3], "The real rig begins the clip on the START event, not on HIT.")
		assert_eq(rig.resolved_action_pose_time(), 0.0)
		assert_eq(start.tick, start.start_tick)
		var marker := false
		while game.session.host().tick() <= start.release_tick:
			var step := game.step()
			if step == null:
				break
			for event: SimEvent in step.events:
				if (event.action_sequence == start.action_sequence and event.actor.equals(start.actor)
						and event.type in [SimEvent.ATTACK_HIT, SimEvent.PROJECTILE_RELEASED]):
					marker = true
		assert_true(marker, "The unmodified host must confirm the real release/contact.")
		assert_eq(game.session.host().tick(), start.release_tick + 1)
		assert_eq(rig.rendered_motion_id(), case[3])
		assert_almost_eq(rig.resolved_action_pose_time(), float(case[4]), 0.00001)
		var weapon := rig.anchor(&"WeaponAnchor")
		var hand := rig.anchor(&"FrontHand")
		assert_not_null(weapon)
		assert_not_null(hand)
		if weapon != null and hand != null:
			assert_lt(weapon.global_position.distance_to(hand.global_position), 0.5,
				"Sampled stock weapon is attached to the main-hand grip.")
		for row: Dictionary in seen_rows:
			if (row.type == SimEvent.ACTION_STARTED and row.actor_id == start.actor.actor_id
					and row.generation == start.actor.generation and row.action_instance_id == start.action_sequence):
				old_start = row
		assert_false(old_start.is_empty())
		assert_true(game.stop_run().accepted)
		await get_tree().process_frame


func test_real_typed_cancel_retires_pose_and_terminal_path_cannot_restart_it() -> void:
	var main := _open(_store(), 123)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var rig := _base_rig(main)
	var start := _first_typed_start(game, &"sword")
	assert_not_null(start)
	if rig == null or start == null:
		return
	var host := game.session.host()
	var target := host.actor_state(start.other_actor)
	assert_not_null(target)
	if target == null:
		return
	var before_hp := target.hp()
	while host.tick() < start.start_tick + 5:
		game.step()
	assert_eq(host.cancel_action(start.actor), &"")
	var cancelled := game.step()
	assert_true(cancelled.events.any(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_CANCELLED and event.action_sequence == start.action_sequence))
	assert_eq(rig.resolved_action_pose_time(), -1.0)
	assert_ne(rig.rendered_motion_id(), "slash_1")
	while host.tick() <= start.release_tick:
		var step := game.step()
		assert_false(step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ATTACK_HIT and event.action_sequence == start.action_sequence))
	assert_eq(target.hp(), before_hp, "Presentation never delivers or replays a hit.")
	var lethal := DamageRequest.create_v101(start.other_actor, start.actor, StatBlock.create(1, 10000, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(host.actor_state(start.actor).apply_damage(lethal).killed)
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_true(rig.is_dead())
	assert_eq(rig.rendered_motion_id(), "death")
	assert_eq(rig.resolved_action_pose_time(), -1.0)
	assert_true(game.retry().accepted)
	game.clock().set_process(false)
	var retry_rig := _base_rig(main)
	assert_ne(retry_rig, rig)
	assert_eq(retry_rig.resolved_action_pose_time(), -1.0)
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame


func test_w1_actual_scene_observer_does_not_change_wand_trace_or_applied_hp() -> void:
	var traces: Array[Array] = []
	for with_observer: bool in [false, true]:
		var main := _open(_store(), 123)
		await get_tree().process_frame
		var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
		var game: MvpGame = main.get("_game")
		if not with_observer:
			game.combat_events_resolved.disconnect(Callable(main, "_on_combat_events_resolved"))
			game.simulation_advanced.disconnect(Callable(main, "_on_simulation_advanced"))
		assert_true(game.equip("item_2", runtime.revision()).accepted)
		assert_true(game.start_run(runtime.revision()).accepted)
		game.clock().set_process(false)
		var trace: Array = []
		var hit := false
		for tick: int in 1400:
			var step := game.step()
			if step == null:
				break
			for event: SimEvent in step.events:
				trace.append([event.type, event.tick, event.action_sequence, event.amount, event.applied_damage, event.killed])
				if event.type == SimEvent.ATTACK_HIT and event.origin_family_id == &"wand":
					hit = true
					var target := game.session.host().actor_state(event.other_actor)
					trace.append(["victim_hp", 0 if target == null else target.hp()])
			if hit:
				break
		assert_true(hit, "Both real scene runs must reach Wand damage.")
		traces.append(trace)
		assert_true(game.stop_run().accepted)
		main.queue_free()
		await get_tree().process_frame
		_clear_fixture(DIRECTORY)
	assert_eq(traces[0], traces[1])


func test_real_stock_menu_and_combat_keep_warrior_and_mage_labels() -> void:
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	assert_true(main.call("inject_fixture", ProfileSaveStore.create(STOCK_DISPLAY_DIRECTORY), null))
	add_child_autofree(main)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	for class_id: String in ["warrior", "mage"]:
		_press(main, "Select_" + class_id)
		await get_tree().process_frame
		var expected := class_id.to_upper()
		var character_id := V1Roster.character_id_for_class(StringName(class_id))
		assert_true(_has_heading(main, expected), "Legacy menu retains " + expected)
		assert_false(_has_heading(main, "Kane"))
		var legacy_model := game.get_read_model()
		legacy_model["player_display_name"] = "Not a V1 field"
		assert_eq(PICKER.player_display_name(legacy_model), expected)
		_press(main, "StartRun")
		game.clock().set_process(false)
		await get_tree().process_frame
		assert_eq(game.app_state, MvpGame.AppState.RUNNING)
		assert_eq(game.get_read_model()["selected_character_id"], String(character_id))
		assert_true(_has_heading(main, expected), "Legacy HP plate retains " + expected)
		assert_false(_has_heading(main, "Kane"))
		assert_not_null(main.find_child("CycleSpeed", true, false))
		assert_null(main.find_child("RenderFps", true, false), "Stock HUD does not gain the V2 render readout.")
		for control_name: String in ["PauseResume", "StopRun", "QuitButton"]:
			assert_not_null(main.find_child(control_name, true, false), "The stock HUD keeps " + control_name)
		assert_null(main.find_child("ReturnToMenu", true, false))
		assert_false(game.set_time_scale(3).accepted)
		assert_eq(game.clock().time_scale(), 1)
		var stock_hashes := _hashes(STOCK_DISPLAY_DIRECTORY)
		var wall: Array[int] = [0]
		_bind_autosave_wall(game, wall)
		_auto_frame(game, wall, 100)
		_auto_frame(game, wall, 30_100)
		assert_eq(_hashes(STOCK_DISPLAY_DIRECTORY), stock_hashes, "Stock V1 never runs the V2 periodic writer.")
		assert_true(game.stop_run().accepted)
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame


func test_explicit_w1_fixture_plays_both_weapons_and_reopens_exact_profile() -> void:
	if not _prepare_default_test():
		return
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var stock_hashes := _hashes(DEFAULT_V1)
	var main := _open_default()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var context: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(context, "The explicit fixture must bind the authored W1 runtime, not stock V1.")
	if context == null:
		return
	assert_true(context.is_ready())
	assert_eq(game.profile_store.save_directory, DEFAULT_V2)
	assert_eq(game.get_read_model()["selected_character_id"], "char_1")
	assert_true(_has_heading(main, "Kane"))
	assert_eq(context.selected_row()["inventory"], ["item_1", "item_2"])
	assert_eq(context.selected_row()["first_loot_state"], V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE)
	assert_true(_button(main, "StartRun").disabled)
	_press(main, "MenuInventory")
	await get_tree().process_frame
	_press(main, "Equip_item_1")
	await get_tree().process_frame
	_press(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.get_read_model()["run_mode"], "CONQUEST")
	assert_eq(game.get_read_model()["weapon_family"], "sword")
	var sword := _drive_default_reward(game, &"sword", true)
	assert_false(sword.is_empty())
	if sword.is_empty():
		return
	assert_eq(sword["origin_family"], "sword")
	assert_eq(sword["exp"], 100)
	assert_eq(sword["exp_scale"], 100)
	assert_eq(sword["loot_status"], LootDelivery.STATUS_ADMITTED, "Authored W1 guarantees the first valid normal pick.")
	assert_has(["w1_starter_sword", "w1_starter_wand"], sword["loot_template_id"])
	assert_eq(context.selected_row()["first_loot_state"], V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(context.selected_row()["mastery_by_family"], {"sword": 10})
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame
	_press(main, "MenuInventory")
	await get_tree().process_frame
	_press(main, "Equip_item_2")
	await get_tree().process_frame
	_press(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.get_read_model()["weapon_family"], "wand")
	var wand := _drive_default_reward(game, &"wand", false)
	assert_false(wand.is_empty())
	if wand.is_empty():
		return
	assert_eq(wand["origin_family"], "wand")
	assert_eq(wand["exp"], 100)
	assert_eq(context.selected_row()["exp"], 200)
	assert_eq(context.selected_row()["mastery_by_family"], {"sword": 10, "wand": 10})
	assert_true(game.stop_run().accepted)
	var saved := context.snapshot()
	var loot: Dictionary = saved["item_instances"]["item_3"]
	assert_eq(loot["template_id"], sword["loot_template_id"])
	assert_eq(loot["quality_id"], "bronze")
	main.queue_free()
	await get_tree().process_frame
	var typed_hashes := _hashes(DEFAULT_V2)
	assert_has(typed_hashes, ProfileSaveStore.FILE_NAME)
	assert_has(typed_hashes, ProfileSaveStore.BACKUP_NAME)
	assert_eq(_hashes(DEFAULT_V1), stock_hashes)
	var reopened := _open_default()
	await get_tree().process_frame
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(loaded)
	if loaded == null:
		return
	assert_eq(loaded.snapshot(), saved, "Reopen the identical rolls, progression, ownership and equipped instance.")
	assert_eq(loaded.selected_row()["equipment"], {"weapon": "item_2"})
	assert_eq(loaded.selected_row()["attempt_counter"], 2)
	assert_eq(_hashes(DEFAULT_V2), typed_hashes, "Read does not checkpoint before the quit hook.")
	assert_eq(_hashes(DEFAULT_V1), stock_hashes, "Old snapshots stay byte identical.")


func test_normal_entry_rejects_incompatible_backup_without_touching_both_namespaces() -> void:
	if not _prepare_default_test():
		return
	var valid := V101ProfileSaveCodec.new_profile()
	valid["characters"]["char_1"] = V101ProfileSaveCodec.new_character("char_1", 19)
	valid["last_character_id"] = "char_1"
	valid["next_character_counter"] = 2
	var incompatible := valid.duplicate(true)
	incompatible["settings"]["first_loot_policy"] = "future_policy"
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.FILE_NAME,
		JSON.stringify(valid, "\t", false)))
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.BACKUP_NAME,
		JSON.stringify(incompatible, "\t", false)))
	var stock_hashes := _hashes(DEFAULT_V1)
	var typed_hashes := _hashes(DEFAULT_V2)
	var main := _open_default()
	await get_tree().process_frame
	assert_false(main.get("_profile_ready"), "Do not fallback from an incompatible V2 backup to a playable V1 or V2 profile.")
	assert_true(main.get("_startup_load_failed"))
	assert_not_null(main.get("v101_profile_runtime"), "This case bound dependencies but the strict save refused.")
	assert_null(main.get("_game"), "Dispose the refused facade and never attach its clock.")
	assert_true(String(main.get("_feedback")).contains("first_loot_policy"))
	assert_true(main.get("_last_model").get("v101", false), "Blocked is a typed menu, not a stock profile.")
	assert_eq(main.get("_last_model").get("selected_character_id"), "")
	assert_true(_button(main, "StartRun").disabled)
	assert_true(_button(main, "MenuInventory").disabled)
	assert_eq(main.get("_quit_button").text, "QUIT WITHOUT SAVING")
	assert_false(_has_heading(main, "WARRIOR"))
	main.queue_free()
	await get_tree().process_frame
	assert_eq(_hashes(DEFAULT_V2), typed_hashes, "No archive/temp/rotation even during the blocked exit.")
	assert_eq(_hashes(DEFAULT_V1), stock_hashes, "No stock fallback or save on exit.")


func test_normal_entry_refuses_invalid_dependencies_and_allows_no_save_close() -> void:
	if not _prepare_default_test():
		return
	var wire := JSON.stringify(V101ProfileSaveCodec.new_profile(), "\t", false)
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.FILE_NAME, wire))
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.BACKUP_NAME, wire + "\n"))
	var stock_hashes := _hashes(DEFAULT_V1)
	var typed_hashes := _hashes(DEFAULT_V2)
	var main := RefusedDefault.new()
	_default_mains.append(main)
	add_child(main)
	await get_tree().process_frame
	assert_null(main.get("v101_profile_runtime"))
	assert_null(main.get("_game"), "Do not construct a fallback facade after failed dependency binding.")
	if main.get("_game") != null:
		return
	assert_false(main.get("_profile_ready"))
	assert_true(main.get("_startup_load_failed"))
	var banner := main.find_child("ProfileBanner", true, false) as Control
	assert_not_null(banner)
	if banner != null:
		assert_true(banner.is_visible_in_tree())
	assert_true(String(main.get("_status").text).contains("W1 test catalog refused"))
	assert_true(_button(main, "StartRun").disabled)
	var quit := _button(main, "QuitButton")
	assert_eq(quit.text, "QUIT WITHOUT SAVING")
	_press(main, "QuitButton")
	assert_eq(main.quit_requests, 1, "The actual button takes the no-save terminal route.")
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(main.quit_requests, 2, "Window close takes that route even without a facade.")
	assert_true(main.get("_quit_checkpointed"))
	main.queue_free()
	await get_tree().process_frame
	assert_eq(_hashes(DEFAULT_V1), stock_hashes)
	assert_eq(_hashes(DEFAULT_V2), typed_hashes)


func test_normal_entry_play_speed_pointer_uses_exact_fixed_tick_scales() -> void:
	if not _prepare_default_test():
		return
	var input_view := SubViewport.new()
	input_view.size = Vector2i(1920, 1080)
	add_child_autofree(input_view)
	var main := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	await _mouse_click(main, "MenuInventory")
	await _mouse_click(main, "Equip_item_1")
	await _mouse_click(main, "StartRun")
	game.clock().set_process(false)
	# The headless window may otherwise report minimized while testing real input.
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var actual_fps := main.find_child("RenderFps", true, false) as Label
	assert_not_null(actual_fps)
	if actual_fps != null and DisplayServer.get_name() == "headless":
		assert_eq(actual_fps.text, "FPS —", "Production provider reports no rendered FPS in true headless.")
	var start_scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave]
	var committed := _hashes(DEFAULT_V2)
	var button := main.find_child("CycleSpeed", true, false) as Button
	assert_not_null(button)
	if button == null:
		return
	assert_eq(button.text, "1×")
	for scale: int in [2, 3, 4, 1]:
		await _mouse_click(main, "CycleSpeed")
		assert_eq(game.get_read_model()["time_scale"], scale)
		assert_eq(game.clock().time_scale(), scale)
		assert_eq(button.text, "%d×" % scale)
		var before := game.snapshot().tick
		assert_eq(game.clock().advance_frame(CombatConstants.DT), scale)
		assert_eq(game.snapshot().tick, before + scale, "Speed schedules existing 60 Hz steps.")
	assert_true(game.set_time_scale(3).accepted)
	for invalid: int in [0, 5]:
		assert_false(game.set_time_scale(invalid).accepted)
		assert_eq(game.get_read_model()["time_scale"], 3)
		assert_eq(game.clock().time_scale(), 3)
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave], start_scope)
	var cap_start_tick := game.snapshot().tick
	assert_eq(game.clock().advance_frame(0.25), 15, "3× retains the existing bounded five-step budget per scale.")
	assert_eq(game.snapshot().tick, cap_start_tick + 15)
	assert_eq(_hashes(DEFAULT_V2), committed, "Rate changes are not progress writes.")
	assert_true(game.stop_run().accepted)
	main.queue_free()
	await get_tree().process_frame


func test_v2_running_render_fps_is_bounded_and_independent_of_combat_speed() -> void:
	if not _prepare_default_test():
		return
	var input_view := _live_pack_viewport(Vector2i(1280, 720))
	var main := _open_default(input_view, RenderFpsSample)
	# Godot enables _process on tree entry; drive only our fake presentation frames.
	main.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(main.find_child("RenderFps", true, false))
	main.call("_process", 0.30)
	assert_eq(main.get("samples"), 0, "No polling in the menu.")
	await _mouse_click(main, "MenuInventory")
	await _mouse_click(main, "Equip_item_1")
	await _mouse_click(main, "StartRun")
	var game: MvpGame = main.get("_game")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var fps := main.find_child("RenderFps", true, false) as Label
	assert_not_null(fps, "V2 running HUD exposes the render FPS readout with --debug-hud.")
	if fps == null:
		return
	assert_eq(fps.text, "FPS —")
	assert_true(fps.is_visible_in_tree())
	assert_eq(fps.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var placeholder_bounds := fps.get_global_rect()
	var stock := _hashes(DEFAULT_V1)
	var saved := _hashes(DEFAULT_V2)
	var tick := game.snapshot().tick
	main.set("sample", 59)
	main.call("_process", 0.249)
	assert_eq(main.get("samples"), 0)
	assert_eq(fps.text, "FPS —")
	main.call("_process", 0.002)
	assert_eq(main.get("samples"), 1)
	assert_eq(fps.text, "FPS 59")
	assert_true(main.find_child("RenderFps", true, false) == fps, "Sampling the label cannot rebuild the layout.")
	assert_true(game.set_time_scale(4).accepted)
	main.set("sample", 1000)
	main.call("_process", 0.25)
	await get_tree().process_frame
	assert_eq(main.get("samples"), 2)
	assert_eq(fps.text, "FPS 1000", "Display render rate, not fixed ticks or a multiple of combat speed.")
	assert_eq(fps.get_global_rect(), placeholder_bounds, "A changing number does not resize the HUD.")
	assert_eq(game.snapshot().tick, tick)
	assert_eq(_hashes(DEFAULT_V2), saved)
	var draws := int(main.get("samples"))
	await _mouse_click(main, "CombatInventory")
	await get_tree().process_frame
	await get_tree().process_frame
	fps = main.find_child("RenderFps", true, false) as Label
	assert_not_null(fps)
	if fps == null:
		return
	assert_eq(fps.text, "FPS 1000")
	assert_eq(main.get("samples"), draws, "Rebuilding Pack does not pull a new FPS sample.")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		input_view.size = size
		await get_tree().process_frame
		await get_tree().process_frame
		var bounds := fps.get_global_rect()
		assert_true(main.get_viewport_rect().encloses(bounds))
		assert_false(bounds.intersects(_button(main, "CombatInventory").get_global_rect()))
		# The Pack popup is a modal that covers 85-90% of the screen by owner request (it supersedes
		# the older small popup), so it now sits above this HUD readout by design: the readout stays
		# mounted, unchanged and on screen, and the scrim dims it with the rest of the HUD.
		var pack := main.find_child("PackAndEquipment", true, false) as Control
		assert_not_null(pack)
		if pack != null:
			assert_true(main.get_viewport_rect().encloses(pack.get_global_rect()))
	main.set("sample", -1)
	main.call("_process", 0.25)
	assert_eq(fps.text, "FPS —", "Unavailable data is not presented as measured zero or a stale number.")
	assert_eq(_hashes(DEFAULT_V1), stock)
	await _mouse_click(main, "ReturnToMenu")
	await get_tree().process_frame
	assert_null(main.find_child("RenderFps", true, false))
	main.call("_process", 1.0)
	assert_eq(main.get("samples"), draws + 1, "No sampling after leaving battle.")


func test_normal_entry_pack_uses_return_and_escape_only_closes_open_pack() -> void:
	if not _prepare_default_test():
		return
	# The GUT overlay lives on the root viewport and can consume pointer input.
	# Use the real main scene at gameplay layout in its own input viewport.
	var input_view := SubViewport.new()
	input_view.size = Vector2i(1920, 1080)
	add_child_autofree(input_view)
	var main := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	await _mouse_click(main, "MenuInventory")
	await _mouse_click(main, "Equip_item_1")
	assert_eq(runtime.weapon_family(), &"sword", "Initial Sword button receives the actual click.")
	# W12 retains the committed instance. Inspect the other weapon before swapping.
	await _pin_pack_cell(main, "Item_item_2")
	var menu_swap := _button(main, "Equip_item_2")
	if menu_swap == null:
		return
	assert_eq(menu_swap.text, "SWAP")
	var stale: Callable = main.call("_screen_actions")["equip"]
	await _mouse_click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	_assert_typed_exit_controls(main)
	await _mouse_click(main, "CombatInventory")
	var after_start := _hashes(DEFAULT_V2)
	await _pin_pack_cell(main, "Item_item_2")
	var live_swap := _button(main, "Equip_item_2")
	if live_swap == null:
		return
	# The historical W1 fixture permits replacement but requires a weapon in combat.
	assert_false(live_swap.disabled)
	assert_true(live_swap.tooltip_text.contains("current action"))
	await _pin_pack_cell(main, "Slot_weapon")
	var remove := _button(main, "Unequip_weapon")
	if remove == null:
		return
	assert_true(remove.disabled)
	assert_eq(remove.tooltip_text, "Swap weapons in battle.")
	await _pin_pack_cell(main, "Item_item_2")
	assert_false(_button(main, "Equip_item_2").disabled)
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(_hashes(DEFAULT_V2), after_start)
	await _push_escape(main)
	assert_true(bool(main.get("_inventory_open")), "Escape dismisses the pinned card first.")
	assert_eq(PackPopup.focus_anchor(main.get("_pack_popup")).get("pinned_id"), "")
	await _push_escape(main)
	assert_false(bool(main.get("_inventory_open")), "Escape closes the active Pack.")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	await _push_escape(main)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "Escape without a Pack is not pause or leave.")
	assert_false(game.clock().is_paused())
	assert_eq(_hashes(DEFAULT_V2), after_start)
	if main.find_child("ReturnToMenu", true, false) == null:
		return
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	await _mouse_click(main, "MenuInventory")
	await _mouse_click(main, "Equip_item_2")
	assert_eq(runtime.weapon_family(), &"wand", "A legal pointer swap needs no separate unequip.")
	assert_eq(runtime.selected_row()["equipment"], {"weapon": "item_2"})
	assert_eq(runtime.selected_row()["inventory"], ["item_1"])
	var swapped := runtime.snapshot()
	var committed := _hashes(DEFAULT_V2)
	stale.call("item_1")
	assert_eq(runtime.snapshot(), swapped)
	assert_eq(_hashes(DEFAULT_V2), committed)
	var feedback := main.find_child("PackLoadoutFeedback", true, false) as Label
	assert_not_null(feedback)
	if feedback != null:
		assert_true(feedback.is_visible_in_tree() and feedback.text.contains("Pack changed"))
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open_default()
	await get_tree().process_frame
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(loaded.snapshot(), swapped, "Exact instance IDs, rolls and weapon selection survive reopen.")


func test_return_retains_active_battle_after_verified_temp_failure() -> void:
	await _test_return_after_interruption("after_temp_verify")


func test_return_keeps_active_battle_and_recoverable_backup_after_rotation_failure() -> void:
	await _test_return_after_interruption("after_primary_to_backup")


func test_defeated_typed_scene_keeps_retry_and_has_one_autosaving_return() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	_force_return_scene_defeat(game)
	await get_tree().process_frame
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	_assert_typed_exit_controls(main, true)
	await _push_escape(main)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	if main.find_child("ReturnToMenu", true, false) == null:
		return
	var persisted := runtime.snapshot()
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(game.session.is_running())
	assert_not_null(main.find_child("QuitButton", true, false), "Normal quit remains available from the menu.")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), persisted)


func test_return_rejects_reentry_before_wave_completion_is_committed() -> void:
	await _test_return_from_progress_event(ConquestEvent.WAVE_COMPLETED)


func test_return_rejects_reentry_from_a_synchronous_reward_observer() -> void:
	await _test_return_from_progress_event(&"enemy_reward")


func test_return_rejects_reentry_from_initial_and_retry_wave_started() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene(false)
	var game: MvpGame = main.get("_game")
	var observations: Array[Dictionary] = []
	_watch_return_during(game, ConquestEvent.WAVE_STARTED, observations, 2)
	await _mouse_click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	_force_return_scene_defeat(game)
	await get_tree().process_frame
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	await _mouse_click(main, "RetryWave")
	game.clock().set_process(false)
	assert_eq(observations.size(), 2)
	for observed: Dictionary in observations:
		_assert_blocked_return(observed)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_true(game.session.is_running())
	assert_eq(game.session.attempt_id(), 2)


func test_return_holds_latch_through_save_stop_callbacks_and_publication() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var facade: WeakRef = weakref(game)
	var responses: Dictionary = {}
	var saves: Array[int] = [0]
	var rejection_signals: Array[StringName] = []
	game.action_rejected.connect(func(_id: int, command: StringName, reason: StringName) -> void:
		if command == &"return_to_menu" and reason == &"run_transition_busy":
			rejection_signals.append(reason))
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			saves[0] += 1
			if saves[0] == 1:
				responses["store"] = (facade.get_ref() as MvpGame).return_to_menu()
		return false
	var host := game.session.host()
	assert_eq(host.queue_boundary_action(game.director.player, 10001, func(): return null), &"")
	host.boundary_action_completed.connect(func(id: int, _value: Variant) -> void:
		if id == 10001 and not responses.has("stop"):
			responses["stop"] = {}
			responses["stop"] = (facade.get_ref() as MvpGame).return_to_menu())
	game.state_changed.connect(func(model: Dictionary) -> void:
		if String(model.app_state) == "MENU" and not responses.has("published"):
			responses["published"] = {}
			responses["published"] = (facade.get_ref() as MvpGame).return_to_menu())
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(game.session.is_running())
	assert_eq(saves, [1], "The outer Return makes the sole checkpoint attempt.")
	assert_true(rejection_signals.is_empty(), "Busy callbacks must not publish a new rejection signal.")
	for key: String in ["store", "stop", "published"]:
		assert_has(responses, key)
		if responses.has(key):
			assert_false(bool(responses[key].get("accepted", true)))
			assert_eq(responses[key].get("reason"), &"run_transition_busy")
	game.profile_store.fault_hook = Callable()


func test_return_and_nested_saves_are_busy_during_standalone_checkpoint() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var facade: WeakRef = weakref(game)
	var entered: Array[Dictionary] = []
	var attempts: Array[int] = [0]
	var in_hook: Array[bool] = [false]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		attempts[0] += 1
		if not in_hook[0]:
			in_hook[0] = true
			var live: MvpGame = facade.get_ref()
			var notice := live.save_notice
			# Insert before trying nested actions so the red run cannot recurse forever.
			var call := {"before_notice": notice}
			entered.append(call)
			call["return"] = live.return_to_menu()
			call["focus"] = live.request_focus_checkpoint()
			call["quit"] = live.request_quit_checkpoint()
			call.after_notice = live.save_notice
			in_hook[0] = false
		return attempts[0] == 1
	var baseline := _hashes(DEFAULT_V2)
	assert_false(game.request_focus_checkpoint().succeeded())
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	for key: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		assert_eq(_hashes(DEFAULT_V2).get(key), baseline[key], "The previous checkpoint copy remains recoverable: " + key)
	assert_true(game.save_notice.contains("Injected interruption"))
	assert_true(game.request_focus_checkpoint().succeeded(), "Failure releases the checkpoint guard for a later attempt.")
	assert_eq(game.save_notice, "")
	assert_eq(attempts, [2], "Only the two outer focus checkpoints entered the writer.")
	assert_eq(entered.size(), 2)
	for call: Dictionary in entered:
		assert_has(call, "return")
		if not call.has("return"):
			continue
		assert_eq(call["return"].reason, &"run_transition_busy")
		assert_eq(call["return"].action_id, 0)
		for request: String in ["focus", "quit"]:
			var blocked: SaveResult = call[request]
			assert_false(blocked.succeeded())
			assert_true(blocked.diagnostics.has_code(&"checkpoint_busy"))
		assert_eq(call.after_notice, call.before_notice)
	game.profile_store.fault_hook = Callable()
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)


func test_public_focus_and_quit_wait_until_wave_completion_unwinds() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var facade: WeakRef = weakref(game)
	var observations: Dictionary = {}
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			writes[0] += 1
		return false
	game.event_published.connect(func(event: Dictionary) -> void:
		if StringName(event.type) != ConquestEvent.WAVE_COMPLETED or not observations.is_empty():
			return
		var live: MvpGame = facade.get_ref()
		var primary := DEFAULT_V2 + ProfileSaveStore.FILE_NAME
		var backup := DEFAULT_V2 + ProfileSaveStore.BACKUP_NAME
		observations.frame = Engine.get_process_frames()
		observations.before = [writes[0], live.get("_quit_checkpoint_frame"), live.get("_quit_checkpoint_result"),
			FileAccess.get_sha256(primary), FileAccess.get_sha256(backup), live.save_notice]
		observations.focus = live.request_focus_checkpoint()
		observations.quit = live.request_quit_checkpoint()
		live.clock().checkpoint_requested.emit(SimulationClockAdapter.REASON_FOCUS_LOST)
		live.clock().checkpoint_requested.emit(SimulationClockAdapter.REASON_QUIT_REQUESTED)
		observations.after = [writes[0], live.get("_quit_checkpoint_frame"), live.get("_quit_checkpoint_result"),
			FileAccess.get_sha256(primary), FileAccess.get_sha256(backup), live.save_notice])
	for _tick: int in 3000:
		if not observations.is_empty() or not game.session.is_running():
			break
		game.clock().advance_frame(CombatConstants.DT)
	assert_false(observations.is_empty())
	if observations.is_empty():
		return
	assert_eq(observations.after, observations.before, "No external midstep write, notice, or quit memo mutation.")
	for key: String in ["focus", "quit"]:
		var result: SaveResult = observations[key]
		assert_false(result.succeeded())
		assert_true(result.diagnostics.has_code(&"checkpoint_busy"))
	assert_eq(writes[0], int(observations.before[0]) + 1, "Internal completed-wave save still runs.")
	var durable := _store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data()
	assert_eq(int(durable.characters.char_1.world_progress.areas.area_01.next_wave), 2)
	assert_eq(Engine.get_process_frames(), int(observations.frame), "Exercise the potentially poisoned quit cache in the very same frame.")
	var post_step_writes := writes[0]
	assert_true(game.request_focus_checkpoint().succeeded())
	var quit := game.request_quit_checkpoint()
	assert_true(quit.succeeded())
	assert_eq(writes[0], post_step_writes + 2, "Both complete-step requests can now save.")
	assert_true(game.request_quit_checkpoint() == quit)
	assert_eq(writes[0], post_step_writes + 2, "Only the real same-frame quit is memoized.")
	await get_tree().process_frame
	assert_true(game.request_quit_checkpoint().succeeded())
	assert_eq(writes[0], post_step_writes + 3, "A new frame may checkpoint again.")
	assert_true(game.session.is_running())
	game.profile_store.fault_hook = Callable()


func test_timed_autosave_is_dirty_only_wall_time_and_retries_at_bounded_deadline() -> void:
	if not _prepare_default_test():
		return
	var stock := _hashes(DEFAULT_V1)
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	var attempts: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		attempts[0] += 1
		if attempts[0] <= 2:
			wall[0] += 12_000  # A synchronous storage operation overruns the whole normal interval.
		return attempts[0] == 1
	var before := _hashes(DEFAULT_V2)
	_auto_frame(game, wall, 100)
	_auto_frame(game, wall, 50_100)
	assert_eq(attempts, [0], "Even a long clean interval cannot enter the writer.")
	assert_eq(_hashes(DEFAULT_V2), before)
	var reward := _drive_default_reward(game, &"sword", false)
	assert_false(reward.is_empty())
	assert_eq(attempts, [0], "The authoritative kill tick does not save.")
	_auto_frame(game, wall, 50_200)
	assert_true(game.set_time_scale(3).accepted)
	var prior_tick := game.snapshot().tick
	_auto_frame(game, wall, 60_199, CombatConstants.DT)
	assert_eq(game.snapshot().tick, prior_tick + 3)
	assert_eq(attempts, [0], "3× does not accelerate ten real seconds.")
	var earned := runtime.snapshot()
	var attempt := game.session.attempt_id()
	_auto_frame(game, wall, 60_200)
	assert_eq(attempts, [1])
	assert_true(game.save_notice.contains("Injected interruption"))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(runtime.snapshot(), earned)
	for key: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		assert_eq(_hashes(DEFAULT_V2).get(key), before[key])
	assert_eq(wall[0], 72_200)
	_auto_frame(game, wall, 72_200)
	assert_eq(attempts, [1], "A failed writer must not retry immediately after slow I/O.")
	_auto_frame(game, wall, 71_200)
	assert_eq(attempts, [1], "A backward clock sample must not shorten the current retry window.")
	_auto_frame(game, wall, 82_199)
	assert_eq(attempts, [1], "Wait through the entire interval after failure completion.")
	_auto_frame(game, wall, 82_200)
	assert_eq(attempts, [2])
	assert_eq(game.save_notice, "")
	assert_eq(game.session.attempt_id(), attempt)
	assert_eq(game.snapshot().tick, prior_tick + 3)
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), earned)
	assert_eq(wall[0], 94_200)
	var settled := _hashes(DEFAULT_V2)
	_auto_frame(game, wall, 94_200)
	assert_eq(attempts, [2], "Even a slow successful write settles the timer until genuinely dirty again.")
	assert_eq(_hashes(DEFAULT_V2), settled)
	assert_false(_drive_default_reward(game, &"sword", false).is_empty())
	var fresh := runtime.snapshot()
	assert_gt(int(fresh.characters.char_1.exp), int(earned.characters.char_1.exp))
	assert_eq(_hashes(DEFAULT_V2), settled, "Fresh gameplay dirties the graph but does not write on the kill tick.")
	_auto_frame(game, wall, 94_250)
	_auto_frame(game, wall, 104_249)
	assert_eq(attempts, [2], "Fresh progress after slow success gets its own complete interval.")
	_auto_frame(game, wall, 104_250)
	assert_eq(attempts, [3])
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), fresh)
	assert_eq(_hashes(DEFAULT_V1), stock)
	game.profile_store.fault_hook = Callable()


func test_timed_autosave_coalesces_existing_focus_and_wave_checkpoints() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			writes[0] += 1
		return false
	assert_false(_drive_default_reward(game, &"sword", false).is_empty())
	_auto_frame(game, wall, 1000)
	_auto_frame(game, wall, 6000)
	assert_true(game.request_focus_checkpoint().succeeded())
	_auto_frame(game, wall, 25_000)
	assert_eq(writes, [1], "Accepted focus save consumes all pending progress.")
	for _tick: int in 2400:
		if game.director.run.wave == 2 and game.director.run.phase == ConquestRun.Phase.WAVE:
			break
		if game.step() == null:
			break
	assert_eq(game.director.run.wave, 2)
	assert_eq(writes, [2], "Existing immediate Wave 1 completion checkpoint still runs once.")
	_auto_frame(game, wall, 50_000)
	assert_eq(writes, [2], "No duplicate timed save after the wave checkpoint.")
	assert_false(_drive_default_reward(game, &"sword", false).is_empty())
	_auto_frame(game, wall, 50_100)
	_auto_frame(game, wall, 60_099)
	assert_eq(writes, [2])
	_auto_frame(game, wall, 60_100)
	assert_eq(writes, [3], "New Wave 2 progress starts its own window.")
	game.profile_store.fault_hook = Callable()


func test_failed_death_checkpoint_is_retried_only_while_its_progress_is_dirty() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	assert_false(_drive_default_reward(game, &"sword", false).is_empty())
	var earned := runtime.snapshot()
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return writes[0] == 1
	_force_return_scene_defeat(game)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(writes, [1], "The existing immediate death checkpoint is not delayed.")
	assert_false(game.session.is_running())
	assert_eq(runtime.snapshot(), earned)
	var tick := game.snapshot().tick
	var attempt := game.session.attempt_id()
	_auto_frame(game, wall, 100)
	_auto_frame(game, wall, 10_099)
	assert_eq(writes, [1])
	_auto_frame(game, wall, 10_100)
	assert_eq(writes, [2])
	var saved := earned.duplicate(true)
	assert_eq(saved.characters.char_1.reward_claim_ids.size(), 1)
	saved.characters.char_1.reward_claim_ids = []  # The verified failed Wave 1 scope is retired.
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), saved)
	assert_eq(runtime.snapshot(), saved, "Trim only the proven retired claim, not any earned data.")
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_false(game.session.is_running())
	assert_eq(game.snapshot().tick, tick)
	assert_eq(game.session.attempt_id(), attempt)
	_auto_frame(game, wall, 50_000)
	assert_eq(writes, [2])
	game.profile_store.fault_hook = Callable()


func test_timed_autosave_never_reuses_failed_host_after_new_primary_attempt_is_consumed() -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	assert_false(_drive_default_reward(game, &"sword", false).is_empty())
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return writes[0] in [1, 3]  # Fail the death checkpoint and Retry's second copy.
	_force_return_scene_defeat(game)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	_auto_frame(game, wall, 1000)
	assert_false(game.retry().accepted)
	assert_eq(writes, [3])
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(game.session.attempt_id(), 1)
	assert_eq(runtime.selected_row()["attempt_counter"], 2)
	var disk := _store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data()
	assert_eq(disk, runtime.snapshot(), "The first accepted primary included all current awards and consumed attempt 2.")
	assert_eq(disk.characters.char_1.reward_claim_ids.size(), 1, "The failed second copy has not retired the old receipt yet.")
	var before := _hashes(DEFAULT_V2)
	_auto_frame(game, wall, 11_001)
	_auto_frame(game, wall, 31_001)
	assert_eq(writes, [3], "Periodic save cannot use the old failed attempt's scope with newer durable high-water.")
	assert_eq(_hashes(DEFAULT_V2), before)
	assert_false(game.session.is_running())
	game.profile_store.fault_hook = Callable()


func test_legacy_v2_read_only_normalization_does_not_arm_periodic_menu_save() -> void:
	if not _prepare_default_test():
		return
	var store := _store(DEFAULT_V2)
	var loaded := V101ProfileBootstrap.initialize(store, 123, V101W1BattleContent.item_catalog())
	assert_true(loaded.has_profile())
	var wire := V2Shape.from_v4(loaded.snapshot.duplicate_data())
	wire["settings"] = {}
	for row: Dictionary in wire["characters"].values():
		row.erase("first_loot_state")
		row.erase("wallet")
	var encoded := JSON.stringify(wire)
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.FILE_NAME, encoded))
	assert_true(_write_default_fixture(DEFAULT_V2 + ProfileSaveStore.BACKUP_NAME, encoded + "\n"))
	var before := _hashes(DEFAULT_V2)
	var main := _open_default()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(runtime.is_ready())
	assert_eq(runtime.snapshot()["settings"]["progression_units"], "points_x100")
	assert_eq(runtime.snapshot()["characters"]["char_1"]["wallet"], {"gold": "0", "cogs": "0"})
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	game.clock().set_process(false)
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	for now: int in [100, 10_100, 30_000, 80_000]:
		_auto_frame(game, wall, now)
	assert_eq(_hashes(DEFAULT_V2), before, "Read-only normalization must not arm a menu timer.")


func test_normal_entry_wand_approaches_selected_target_at_existing_reach_and_leash() -> void:
	if not _prepare_default_test():
		return
	var main := _open_default()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	for case: Array in [[299.999, 0], [300.0, 0], [300.0005, 0], [300.002, -1]]:
		var boundary := await _wand_trace(game, case[0], 4)
		if boundary.is_empty() or boundary["positions"].is_empty():
			return
		assert_eq(_wand_trace_first(boundary, SimEvent.ACTION_STARTED), case[1])
		assert_eq(float(boundary["positions"][0]), 0.0,
			"Cast in place within reach; never chase a target outside both reach and leash.")
	var normal := await _wand_trace(game, 280.0, 96, 1, -50.0)
	var accelerated := await _wand_trace(game, 280.0, 96, 4, -50.0)
	if normal.is_empty() or normal["positions"].size() != 96:
		return
	assert_eq(normal, accelerated, "1×/4× advance identical positions, authoritative cues and ticks.")
	assert_eq(float(normal["positions"][0]), -48.0)
	assert_eq(float(normal["positions"][14]), -20.0, "Stop exactly 300 center units from the target.")
	assert_eq(float(normal["positions"][44]), -20.0, "Do not drift or kite while in range.")
	assert_eq(_wand_trace_first(normal, SimEvent.ACTION_STARTED), 15)
	assert_eq(_wand_trace_first(normal, SimEvent.PROJECTILE_RELEASED), 27)
	assert_eq(_wand_trace_first(normal, SimEvent.ATTACK_HIT), 86)
	var edge := await _wand_trace(game, 280.0, 12, 4, -24.0)
	if edge.is_empty() or edge["positions"].is_empty():
		return
	assert_eq(_wand_trace_first(edge, SimEvent.ACTION_STARTED), 2, "The 280-unit target leash is inclusive.")
	assert_eq(float(edge["positions"].back()), -20.0)
	assert_true(edge["positions"].all(func(x: float) -> bool: return absf(x) <= 220.0))
	var beyond := await _wand_trace(game, 320.002, 12, 4, 20.0)
	if beyond.is_empty() or beyond["positions"].is_empty():
		return
	assert_eq(float(beyond["positions"].back()), 10.0, "With no eligible target, reuse the bounded return-home stop.")
	assert_eq(_wand_trace_first(beyond, SimEvent.ACTION_STARTED), -1)


func test_normal_entry_wand_approach_does_not_change_the_player_movement_cap() -> void:
	if not _prepare_default_test():
		return
	var main := _open_default()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	var fixture := _wand_sight_fixture(game, 520.0, 220.0)
	if fixture.is_empty():
		return
	var player: Combatant = fixture["player"]
	var enemy: Combatant = fixture["target"]
	game.step()
	assert_true(player.target.equals(enemy.actor()), "Can cast at 300 from the movement cap, outside the pursuit disc.")
	assert_eq(player.position, Vector2(220, 0))
	enemy.position.x = 520.002
	game.step()
	assert_true(player.target.is_none())
	assert_eq(player.position, Vector2(218, 0), "A target now outside both bounds makes the caster return, not chase.")
	assert_true(game.stop_run().accepted)


func test_normal_entry_wand_sticky_target_survives_crossing_the_pursuit_edge() -> void:
	if not _prepare_default_test():
		return
	var main := _open_default()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	var fixture := _wand_sight_fixture(game, 279.0)
	if fixture.is_empty():
		return
	var player: Combatant = fixture["player"]
	var original: Combatant = fixture["target"]
	var host: SimulationHost = fixture["host"]
	game.step()
	assert_true(player.target.equals(original.actor()))
	var nearer := host.register_actor(V101W1BattleContent.enemy_spawn(&"grunt", Vector2(-200, 0), 1), ValidationResult.new())
	assert_not_null(nearer)
	original.position.x = 300.0
	game.step()
	assert_true(player.target.equals(original.actor()), "Crossing 280 must not lose an already shootable sticky target.")
	assert_eq(player.position, Vector2.ZERO)
	original.position.x = 300.002
	game.step()
	assert_true(player.target.equals(nearer), "Only leaving both eligibility bounds drops the sticky target.")
	assert_eq(player.position, Vector2.ZERO)
	assert_true(game.stop_run().accepted)


func test_normal_entry_wand_revalidates_windup_and_tracks_original_after_release() -> void:
	if not _prepare_default_test():
		return
	var main := _open_default()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	for after_release: bool in [false, true]:
		var fixture := _wand_sight_fixture(game, 90.0 if after_release else 299.0)
		if fixture.is_empty():
			return
		var host: SimulationHost = fixture["host"]
		var opponent: Combatant = fixture["target"]
		var target_ref: ActorRef = fixture["enemy"]
		var hero: ActorRef = fixture["hero"]
		var start: int = fixture["start"]
		var release: SimEvent
		var terminal: SimEvent
		var initial_hp := opponent.state.hp()
		var arena: ArenaView = main.get("_arena_view")
		var visible_after_estimate := false
		for offset: int in range(80):
			if not after_release and offset == 1:
				opponent.position.x = 340.0
			if release != null:
				assert_eq(host.submit_move(MoveIntent.toward_point(1000 + offset, target_ref, Vector2(250, 65), 0.0)), &"")
			var step := game.step()
			if step == null:
				break
			for event: SimEvent in step.events:
				if not event.actor.equals(hero):
					continue
				if event.type == SimEvent.PROJECTILE_RELEASED and release == null:
					release = event
				elif event.type in [SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED] and (release == null or event.action_sequence == release.action_sequence):
					terminal = event
			if release != null and step.tick > int(release.trajectory["arrival_tick"]) and terminal == null:
				var bolts := arena.fx_layer().live_effects()
				visible_after_estimate = visible_after_estimate or bolts.any(func(effect: Dictionary) -> bool:
					return effect.get("action_instance_id") == release.action_sequence)
			if terminal != null:
				break
		assert_not_null(terminal)
		if terminal != null and after_release:
			assert_not_null(release)
			if release != null:
				assert_eq(release.tick, start + 12)
				assert_eq(release.trajectory["endpoint"], Vector2(90.0, 0))
				assert_eq(release.trajectory["guidance"], ActionDef.TRACK_LOCKED_TARGET)
				assert_eq(terminal.type, SimEvent.ATTACK_HIT)
				assert_true(terminal.other_actor.equals(target_ref))
				assert_gt(terminal.tick, int(release.trajectory["arrival_tick"]))
				assert_gt(terminal.swept_target_center.y, 0.0, "Actual contact left the original straight line.")
				assert_eq(terminal.applied_damage, initial_hp)
				assert_true(visible_after_estimate, "The real bolt remains live beyond its initial straight ETA.")
				assert_false(arena.fx_layer().live_effects().any(func(effect: Dictionary) -> bool:
					return effect.get("action_instance_id") == release.action_sequence),
					"Only the real terminal retires the guided bolt.")
		elif terminal != null:
			assert_null(release, "Windup still revalidates launch range.")
			assert_eq(terminal.tick, start + 12)
			assert_eq(terminal.miss_reason, IntentRejection.OUT_OF_REACH)
			assert_eq(opponent.state.hp(), initial_hp)
		assert_true(game.stop_run().accepted)
		await get_tree().process_frame
