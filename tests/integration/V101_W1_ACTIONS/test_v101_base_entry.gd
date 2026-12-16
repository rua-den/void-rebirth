extends GutTest
## The actual default scene with its store/authority injected by the test.
## No new scene, project entry, public launch flag, or real player save.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const DIRECTORY := "user://saves_v101/w1_real_entry_test/"
const OTHER_DIRECTORY := "user://saves_v101/w1_real_entry_conflicting_store/"
var _quit_policy: bool


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	for directory: String in [DIRECTORY, OTHER_DIRECTORY]:
		DirAccess.make_dir_recursive_absolute(directory)
		_clear_fixture(directory)


func after_each() -> void:
	get_tree().auto_accept_quit = _quit_policy
	for directory: String in [DIRECTORY, OTHER_DIRECTORY]:
		_clear_fixture(directory)
		DirAccess.remove_absolute(directory)


func _clear_fixture(directory: String) -> void:
	for file: String in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory + file)


func _store(directory: String = DIRECTORY) -> ProfileSaveStore:
	var diag := ValidationResult.new()
	var store := ProfileSaveStore.create_v101(V101W1BattleContent.item_catalog(), diag, directory)
	assert_not_null(store, diag.summary())
	return store


func _open(store: ProfileSaveStore) -> Control:
	var main := MAIN.instantiate() as Control
	var diag := ValidationResult.new()
	var runtime := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), diag)
	assert_not_null(runtime, diag.summary())
	main.set("profile_store", store)
	main.set("v101_profile_runtime", runtime)
	add_child_autofree(main)
	return main


func _button(main: Control, name: String) -> Button:
	var button := main.find_child(name, true, false) as Button
	assert_not_null(button, name)
	return button


func _press(main: Control, name: String) -> void:
	var button := _button(main, name)
	if button != null:
		assert_false(button.disabled, name)
		if not button.disabled:
			button.pressed.emit()


func _hashes(directory: String = DIRECTORY) -> Dictionary:
	var hashes: Dictionary = {}
	for name: String in DirAccess.get_files_at(directory):
		hashes[name] = FileAccess.get_sha256(directory + name)
	return hashes


func _test_contact(game: MvpGame, family: StringName) -> void:
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.get_read_model()["run_mode"], "CONQUEST")
	assert_eq(game.director.run.wave, 1)
	assert_eq(game.get_read_model()["class_id"], "base")
	var player := ActorRef.none()
	for actor: CombatantSnapshot in game.snapshot().actors:
		if actor.team == Combatant.Team.PLAYER:
			player = actor.actor.actor
	assert_false(player.is_none())
	if player.is_none():
		return
	assert_true(game.session.host().actor_state(player).uses_typed_stats())
	var releases: Dictionary = {}
	var typed_enemy := false
	for tick: int in 1600:
		for actor: CombatantSnapshot in game.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY:
				typed_enemy = typed_enemy or game.session.host().actor_state(actor.actor.actor).uses_typed_stats()
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if not event.actor.equals(player):
				continue
			if event.type == SimEvent.PROJECTILE_RELEASED:
				releases[event.action_sequence] = event.tick
			if event.type != SimEvent.ATTACK_HIT:
				continue
			assert_true(typed_enemy, "Enemy came through the real typed Conquest spawner.")
			assert_eq(event.origin_family_id, family)
			assert_gt(event.applied_damage, 0)
			if family == &"wand":
				assert_true(releases.has(event.action_sequence))
				assert_gt(event.tick, int(releases.get(event.action_sequence, event.tick)))
			else:
				assert_false(releases.has(event.action_sequence))
			assert_eq(game.get_read_model()["exp"], 0, "Do not dispatch legacy rewards from M3.")
			return
	fail_test("Real Conquest did not commit %s damage." % family)


func test_real_main_scene_binds_base_menu_both_weapons_and_reopened_progress() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), MAIN.resource_path)
	var main := _open(_store())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_eq(game.get_read_model()["selected_character_id"], "char_1")
	assert_true(_button(main, "StartRun").disabled)
	assert_false(_button(main, "Select_char_1").disabled)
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
	_test_contact(game, &"wand")
	assert_true(game.stop_run().accepted)
	assert_true(game.request_quit_checkpoint().succeeded())
	var context: V101ProfileRuntime = main.get("v101_profile_runtime")
	var saved := context.snapshot()
	main.queue_free()
	await get_tree().process_frame

	var reopened := _open(_store())
	await get_tree().process_frame
	var reopened_game: MvpGame = reopened.get("_game")
	var reopened_context: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(reopened_game.get_read_model()["selected_character_id"], "char_1")
	assert_eq(reopened_game.get_read_model()["weapon_family"], "wand")
	assert_eq(reopened_context.snapshot(), saved)
	assert_eq(reopened_context.selected_row()["attempt_counter"], 2)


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
	var saved := store.save_snapshot(SaveSnapshot.create(profile))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var hashes := _hashes()
	var main := _open(store)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_true(_button(main, "StartRun").disabled)
	assert_false(game.start_run(game.get_read_model()["profile_revision"]).accepted)
	assert_true(game.request_focus_checkpoint().succeeded())
	assert_eq(_hashes(), hashes, "Boot did not replace the prior selection or save.")
	_press(main, "Select_char_2")
	await get_tree().process_frame
	assert_eq(game.get_read_model()["selected_character_id"], "char_2")
	assert_eq(store.load_snapshot().snapshot.duplicate_data()["last_character_id"], "char_2")
	assert_true(_button(main, "StartRun").disabled, "Base is selected, but there is still no equipped weapon.")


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
