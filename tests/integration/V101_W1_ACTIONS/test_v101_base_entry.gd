extends GutTest
## The actual default scene, including zero-override startup in a guarded canonical scratch profile.
## No new scene, public launch flag, or real player save.
## EXT-60: v4 world records; new profiles are save version 4, v2 is an upgrade input.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const W1SceneFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const PICKER := preload("res://game/presentation/screens/classes/class_picker.gd")
const LIVE_RIG := preload("res://game/presentation/characters/live/live_player_rig.gd")
const DIRECTORY := "user://saves_v101/w1_real_entry_test/"
const OTHER_DIRECTORY := "user://saves_v101/w1_real_entry_conflicting_store/"
const STOCK_DISPLAY_DIRECTORY := "user://saves/w1_stock_display_test/"
const DEFAULT_V1 := "user://saves/"
const DEFAULT_V2 := ProfileSaveStore.V101_DIRECTORY
var _quit_policy: bool
var _owns_default_fixtures := false
var _default_mains: Array[Control] = []
var _previous_force_live: bool


class RefusedDefault extends "res://tests/support/v101_mvp_scene_fixture.gd":
	var quit_requests := 0

	func _bind_entry_profile(diag: ValidationResult) -> void:
		diag.add(ValidationResult.CODE_NULL_VALUE, "composition", "catalog", "W1 test catalog refused.")

	func _quit_application() -> void:
		quit_requests += 1


class RenderFpsSample extends "res://tests/support/v101_mvp_scene_fixture.gd":
	var sample: int = 0
	var samples: int = 0

	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray(["--debug-hud"])

	func _read_render_fps() -> int:
		samples += 1
		return sample


class ProjectileLogMain extends "res://tests/support/v101_mvp_scene_fixture.gd":
	var projectile_log: Array[Dictionary] = []

	func _write_playtest_projectile(row: Dictionary) -> void:
		projectile_log.append(row.duplicate(true))
		super._write_playtest_projectile(row)


func before_each() -> void:
	_previous_force_live = ClassPreview.force_live
	_quit_policy = get_tree().auto_accept_quit
	for directory: String in [DIRECTORY, OTHER_DIRECTORY, STOCK_DISPLAY_DIRECTORY]:
		DirAccess.make_dir_recursive_absolute(directory)
		_clear_fixture(directory)


func after_each() -> void:
	ClassPreview.force_live = _previous_force_live
	for main: Control in _default_mains:
		if is_instance_valid(main):
			main.free()
	_default_mains.clear()
	if _owns_default_fixtures:
		_clear_fixture(DEFAULT_V1)
		_clear_fixture(DEFAULT_V2)
		_owns_default_fixtures = false
	get_tree().auto_accept_quit = _quit_policy
	for directory: String in [DIRECTORY, OTHER_DIRECTORY, STOCK_DISPLAY_DIRECTORY]:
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


func _open(store: ProfileSaveStore, initial_seed: int = -1,
		pilot: V101ConquestRewards.Pilot = null) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	var diag := ValidationResult.new()
	var runtime := V101ProfileRuntime.create(store, V101W1BattleContent.item_catalog(), diag, pilot)
	assert_not_null(runtime, diag.summary())
	if initial_seed >= 0:
		assert_true(runtime.initialize(initial_seed).has_profile())
	assert_true(main.call("inject_fixture", null, runtime), "Use only the detached typed W1 fixture.")
	add_child_autofree(main)
	return main


func _button(main: Control, name: String) -> Button:
	var button := main.find_child(name, true, false) as Button
	assert_not_null(button, name)
	return button


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _press(main: Control, name: String) -> void:
	for step: String in PackPopupPlan.click_plan(main, name):
		_press_step(main, step)


func _press_step(main: Control, name: String) -> void:
	var button := _button(main, name)
	if button != null:
		assert_false(button.disabled, name)
		if not button.disabled:
			button.pressed.emit()


func _has_heading(main: Control, text: String) -> bool:
	for label: Label in main.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.theme_type_variation == &"HeadingLabel" and label.text == text:
			return true
	return false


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


func _first_typed_start(game: MvpGame, family: StringName) -> SimEvent:
	for tick: int in 1400:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ACTION_STARTED and event.origin_family_id == family:
				return event
	return null


func _base_rig(main: Control) -> LIVE_RIG:
	var rig := main.find_child("PlayerStickmanRig", true, false) as LIVE_RIG
	assert_not_null(rig, "The actual main scene must create the existing live rig.")
	return rig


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


func _matrix_pilot() -> V101ConquestRewards.Pilot:
	var loot := LootContent.fixture()
	for table: StringName in loot.tables:
		loot.tables[table] = {"ids": [&"w1_starter_sword", &"w1_starter_wand"], "weights": [1, 1]}
	loot.drop_pct_by_enemy = {&"grunt": 100, &"swarmer": 100, &"brute": 100}
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_pilot(loot, ExpFixtureData.W1_MASTERY_RATIO_BPS, V101W1BattleContent.item_catalog(), diag)
	assert_not_null(pilot, diag.summary())
	return pilot


func _seeded_scene_matrix_trial(family: StringName, fps: int, scale: int, observe: bool) -> Dictionary:
	var main := _open(_store(), 123, _matrix_pilot())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	_bind_autosave_wall(game, [0])  # Rendering/tick parity must not depend on the runner duration.
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var arena: ArenaView = main.get("_arena_view")
	var releases_in_view: Array[int] = []
	if observe:
		game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void:
			for row: Dictionary in rows:
				if row.type != SimEvent.PROJECTILE_RELEASED or row.origin_family_id != &"wand":
					continue
				for effect: Dictionary in arena.fx_layer().live_effects():
					if effect.kind == FxEffect.Kind.BOLT and effect.get("action_instance_id") == row.action_instance_id:
						releases_in_view.append(int(row.tick))
						break)
	else:
		game.combat_events_resolved.disconnect(Callable(main, "_on_combat_events_resolved"))
		game.simulation_advanced.disconnect(Callable(main, "_on_simulation_advanced"))
	var rewards: Array[Dictionary] = []
	var active_receipts: Array[String] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		var kind := StringName(event.type)
		if kind == &"enemy_reward":
			rewards.append(event)
			active_receipts.append(RewardEntitlementKey.create(StringName(event.character_id),
				int(event.attempt_id), StringName(event.spawn_id)).to_string_key())
		elif kind == ConquestEvent.WAVE_STARTED:
			assert_true(active_receipts.is_empty(), "The prior scope completed before the next started.")
		elif (kind in [ConquestEvent.CONQUEST_COMPLETED, ConquestEvent.RUN_FAILED]
				or (kind == ConquestEvent.WAVE_COMPLETED and not game.director.run.is_boss_wave())):
			active_receipts.clear())
	var id := "item_2" if family == &"wand" else "item_1"
	assert_true(game.equip(id, runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	assert_true(game.set_time_scale(scale).accepted)
	game.clock().set_process(false)
	var host := game.session.host()
	var trace: Array[Array] = []
	host.stepped.connect(func(step: StepResult) -> void:
		for event: SimEvent in step.events:
			trace.append([event.type, event.tick, event.event_id, event.actor.actor_id,
				event.other_actor.actor_id, event.action_sequence, event.origin_family_id,
				event.amount, event.applied_damage, event.killed, event.miss_reason]))
	var horizon: int = 720
	for frame: int in 1500:
		if host.tick() >= horizon or not game.session.is_running():
			break
		game.clock().process_window_frame(1.0/float(fps), false)
	assert_eq(host.tick(), horizon, "All scene configurations stop at the same actual logical tick.")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_gt(rewards.size(), 0, "A trace without actual kill entitlements would not prove reward parity.")
	assert_eq(runtime.selected_row()["reward_claim_ids"], active_receipts, "Committed completions retire only their receipt scope.")
	assert_true(trace.any(func(cue: Array) -> bool: return cue[0] == SimEvent.ATTACK_HIT and cue[6] == family))
	if observe and family == &"wand":
		assert_gt(releases_in_view.size(), 0, "A real admitted Wand release must create pooled travel in the live scene.")
	else:
		assert_true(releases_in_view.is_empty())
	var actors: Array[Array] = []
	for entry: CombatantSnapshot in game.snapshot().actors:
		actors.append([entry.actor.actor.actor_id, entry.actor.hp, entry.actor.max_hp])
	var rng: RandomNumberGenerator = game.get("_loot_rng")
	var result := {"trace": trace, "rewards": rewards, "profile": runtime.snapshot(),
		"actors": actors, "rng": rng.state, "tick": host.tick()}
	assert_true(game.stop_run().accepted)
	assert_eq(arena.fx_layer().live_count(), 0, "Actual menu transition clears old scoped travel and cosmetics.")
	main.queue_free()
	await get_tree().process_frame
	_clear_fixture(DIRECTORY)
	return result


func test_real_seeded_sword_and_wand_keep_same_actions_rewards_and_hp_at_all_four_speeds() -> void:
	for family: StringName in [&"sword", &"wand"]:
		var baseline: Dictionary = await _seeded_scene_matrix_trial(family, 60, 1, false)
		for fps: int in [30, 60, 120]:
			for scale: int in [1, 2, 3, 4]:
				var with_view: Dictionary = await _seeded_scene_matrix_trial(family, fps, scale, true)
				assert_eq(with_view, baseline, "%s / %d simulated render fps / %dx scale" % [family, fps, scale])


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
		assert_null(main.find_child("Speed_3", true, false), "Stock HUD retains 1×/2×/4×.")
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


## Never open the no-override scene against an ordinary editor/user save directory.
## The canonical runner rewrites only its disposable project copy and passes its
## allocated absolute user root; a direct GUT invocation without it fails before I/O.
func _prepare_default_test() -> bool:
	var user_dir := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := user_dir.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and user_dir.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == user_dir
	assert_true(safe, "Use tools/bootstrap/check.py: no-override entry tests require its isolated user directory.")
	if not safe:
		return false
	print("W1_ISOLATED_USER_ROOT ", actual)
	for directory: String in [DEFAULT_V1, DEFAULT_V2]:
		var clean := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(clean, "Refusing to use an existing default-namespace save: " + directory)
		if not clean:
			return false
	_owns_default_fixtures = true
	assert_eq(DirAccess.make_dir_recursive_absolute(DEFAULT_V1), OK)
	assert_eq(DirAccess.make_dir_recursive_absolute(DEFAULT_V2), OK)
	var wire := ProfileSaveCodec.encode(SaveSnapshot.create(ProfileSaveCodec.new_profile()))
	return _write_default_fixture(DEFAULT_V1 + ProfileSaveStore.FILE_NAME, wire) \
		and _write_default_fixture(DEFAULT_V1 + ProfileSaveStore.BACKUP_NAME, wire + "\n")


func _write_default_fixture(path: String, wire: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file, path)
	if file == null:
		return false
	file.store_string(wire)
	file.close()
	return true


## Historical W1 defaults belong to this fixture, not the app launch route.
func _open_default(parent: Node = null, fixture_script: Script = W1SceneFixture) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(fixture_script)
	var diag := ValidationResult.new()
	var runtime := W1SceneFixture.make_w1(diag)
	assert_not_null(runtime, diag.summary())
	assert_true(main.call("inject_fixture", null, runtime), "Use only the isolated historical W1 route.")
	_default_mains.append(main)
	(self if parent == null else parent).add_child(main)
	return main


func _drive_default_reward(game: MvpGame, family: StringName, check_regen: bool) -> Dictionary:
	var events: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			events.append(event.duplicate(true)))
	var actor := ActorRef.none()
	for body: CombatantSnapshot in game.snapshot().actors:
		if body.team == Combatant.Team.PLAYER:
			actor = body.actor.actor
	assert_false(actor.is_none())
	if actor.is_none():
		return {}
	var hp := game.session.host().actor_state(actor)
	assert_true(hp.uses_typed_stats())
	if check_regen:
		var hit := DamageRequest.create_v101(actor, actor, StatBlock.create(
			1, 3 + hp.final_stats().physical_def, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
		assert_eq(hp.apply_damage(hit).applied, 3)
	var lethal := false
	for tick: int in range(1, 2001):
		var step := game.step()
		if step == null:
			break
		if check_regen and tick in [59, 60, 61]:
			assert_eq(game.director.run.wave_tick, tick)
			assert_eq(hp.max_hp() - hp.hp(), 3 if tick == 59 else 1)
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.killed and event.actor.equals(actor):
				lethal = event.origin_family_id == family
		if not events.is_empty():
			break
	assert_true(lethal, "No actual lethal contact from the equipped family " + String(family))
	assert_eq(events.size(), 1, "Expected one reward for the first actual typed kill in this attempt.")
	return events[0] if events.size() == 1 else {}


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


## Drive the viewport input path instead of calling Button.pressed directly.
func _mouse_click(main: Control, name: String) -> void:
	for step: String in PackPopupPlan.click_plan(main, name):
		await _mouse_click_step(main, step)


func _mouse_click_step(main: Control, name: String) -> void:
	var button := _button(main, name)
	if button == null:
		return
	var point := button.get_global_rect().get_center()
	assert_true(main.get_viewport_rect().has_point(point), name + " center is inside the viewport.")
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	main.get_viewport().push_input(motion, true)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		main.get_viewport().push_input(mouse, true)
		await get_tree().process_frame
	await get_tree().process_frame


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
	var group := main.find_child("SpeedGroup", true, false)
	assert_not_null(group)
	if group == null:
		return
	var choices: Array[String] = []
	for child: Node in group.get_children():
		if child is Button:
			choices.append(child.text)
	assert_eq(choices, ["1×", "2×", "3×", "4×"])
	for scale: int in [2, 3, 4, 1]:
		var node_name := "Speed_%d" % scale
		await _mouse_click(main, node_name)
		assert_eq(game.get_read_model()["time_scale"], scale)
		assert_eq(game.clock().time_scale(), scale)
		var active := group.get_node_or_null(node_name) as Button
		if active != null:
			assert_eq(active.theme_type_variation, &"SelectedButton")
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


func _push_escape(main: Control) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	main.get_viewport().push_input(key, true)
	await get_tree().process_frame


func _assert_typed_exit_controls(main: Control, defeated: bool = false) -> void:
	for old_name: String in ["PauseResume", "StopRun", "LeaveRun", "QuitButton"]:
		assert_null(main.find_child(old_name, true, false), "Typed run must not expose " + old_name)
	var return_button := _button(main, "ReturnToMenu")
	if return_button != null:
		assert_eq(return_button.text, "", "Return is an icon button; its name lives in the tooltip.")
		assert_eq(return_button.tooltip_text, "Return to menu")
	assert_eq(main.find_child("RetryWave", true, false) != null, defeated)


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
	var live_swap := _button(main, "Equip_item_2")
	if live_swap == null:
		return
	# Owner superseded the temporary all-gear lock with the live Weapon-only
	# exception. This existing Escape/Return test still does not change gear.
	assert_false(live_swap.disabled)
	assert_true(live_swap.tooltip_text.contains("current action"))
	assert_true(_button(main, "Unequip_weapon").disabled)
	var guide := main.find_child("PackLoadoutGuide", true, false) as Label
	assert_not_null(guide)
	if guide != null:
		assert_true(guide.is_visible_in_tree() and guide.text.contains("Only Weapon"))
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(_hashes(DEFAULT_V2), after_start)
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


func _boot_return_scene(start_now: bool = true) -> Control:
	var input_view := SubViewport.new()
	input_view.size = Vector2i(1920, 1080)
	add_child_autofree(input_view)
	var main := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "MenuInventory")
	await _mouse_click(main, "Equip_item_1")
	if not start_now:
		return main
	await _mouse_click(main, "StartRun")
	var game: MvpGame = main.get("_game")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return main


func _test_return_after_interruption(phase: String) -> void:
	if not _prepare_default_test():
		return
	var v1_hashes := _hashes(DEFAULT_V1)
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var prior_session := game.session
	for _tick: int in 3600:
		if game.director.run.wave == 2 and game.director.run.phase == ConquestRun.Phase.WAVE:
			break
		if game.step() == null:
			break
	assert_eq(game.director.run.wave, 2, "Complete real Wave 1 and enter the next persisted boundary.")
	assert_eq(game.director.run.phase, ConquestRun.Phase.WAVE)
	var disk := game.profile_store.load_snapshot().snapshot.duplicate_data()
	assert_eq(disk.characters.char_1.world_progress.areas.area_01.next_wave, 2)
	var killed: Array[StepResult] = []
	var player := game.director.player
	game.session.stepped.connect(func(step: StepResult) -> void:
		if step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ATTACK_HIT and event.killed and event.actor.equals(player)):
			killed.append(step))
	var reward := _drive_default_reward(game, &"sword", false)
	assert_false(reward.is_empty())
	assert_eq(killed.size(), 1)
	var earned := runtime.snapshot()
	assert_gt(int(earned.characters.char_1.exp), int(disk.characters.char_1.exp))
	assert_has(earned.item_instances, "item_3", "Preserve the genuinely rolled first entitlement.")
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave]
	var tick: int = game.snapshot().tick
	var player_hp := game.snapshot().find(game.director.player).actor.hp
	var before := _hashes(DEFAULT_V2)
	var faults: Array[String] = []
	game.profile_store.fault_hook = func(at: String) -> bool:
		if at == phase:
			faults.append(at)
			return true
		return false
	var has_return := main.find_child("ReturnToMenu", true, false) != null
	assert_true(has_return, "Typed battle exposes Return to Menu.")
	# On the predecessor, exercise its actual Stop control to witness the unsafe failure.
	await _mouse_click(main, "ReturnToMenu" if has_return else "StopRun")
	assert_eq(faults, [phase])
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "Rejected checkpoint must not detach the attempt.")
	assert_true(game.session == prior_session and game.session.is_running())
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave], scope)
	assert_eq(game.snapshot().tick, tick)
	assert_eq(runtime.snapshot(), earned, "Keep the exact newly earned in-memory graph for explicit retry.")
	var status: Label = main.get("_status")
	assert_true(status.text.to_lower().contains("try return to menu"), "Show an actionable retry, not a successful Return.")
	assert_eq(_hashes(DEFAULT_V1), v1_hashes)
	var interrupted := _hashes(DEFAULT_V2)
	var recovered := _store(DEFAULT_V2).load_snapshot()
	if phase == "after_primary_to_backup":
		assert_false(interrupted.has(ProfileSaveStore.FILE_NAME), "Verified primary was already rotated.")
		assert_eq(interrupted[ProfileSaveStore.BACKUP_NAME], before[ProfileSaveStore.FILE_NAME])
		assert_eq(recovered.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	else:
		for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
			assert_eq(interrupted[name], before[name])
		assert_eq(recovered.status, SaveLoadResult.STATUS_LOADED)
	assert_eq(recovered.snapshot.duplicate_data(), disk, "Temp is not a committed recovery candidate.")
	assert_eq(_hashes(DEFAULT_V2), interrupted, "Inspect the good snapshot without mutating files.")
	game.profile_store.fault_hook = Callable()
	if not has_return or not game.session.is_running():
		return
	assert_eq(game.snapshot().find(game.director.player).actor.hp, player_hp)
	assert_not_null(game.step(), "The same combat can advance after a rejected Return.")
	assert_eq(game.snapshot().tick, tick + 1)
	var accepted_graph := runtime.snapshot()
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_false(game.session.is_running())
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), accepted_graph)
	main.queue_free()
	await get_tree().process_frame
	var reopened := _open_default()
	await get_tree().process_frame
	var next: MvpGame = reopened.get("_game")
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(loaded.snapshot(), accepted_graph, "Fresh facade reopens exact EXP, mastery, item IDs, rolls, and frontier.")
	assert_eq(loaded.selected_row()["equipment"], {"weapon": "item_1"})
	assert_eq(_hashes(DEFAULT_V1), v1_hashes)
	assert_true(next.start_run(loaded.revision()).accepted)
	next.clock().set_process(false)
	next.clock().process_window_frame(0.0, false)
	assert_eq(next.director.run.wave, 2)
	assert_eq(next.snapshot().tick, 0, "Resume the durable wave, not the old combat state.")
	assert_eq(next.session.attempt_id(), int(scope[1]) + 1)
	assert_eq(next.snapshot().find(next.director.player).actor.hp, next.snapshot().find(next.director.player).actor.max_hp)
	if killed.is_empty():
		return
	var rng: RandomNumberGenerator = next.get("_loot_rng")
	var retained := loaded.snapshot()
	var rng_state := rng.state
	var diag := ValidationResult.new()
	assert_true(loaded.apply_conquest_rewards(killed[0], next.director, next.director.player, next.leveling_table, rng, diag).is_empty())
	assert_true(diag.has_code(V101LoadoutTransaction.CODE_SCOPE))
	assert_eq(loaded.snapshot(), retained)
	assert_eq(rng.state, rng_state)
	var fresh_reward := _drive_default_reward(next, &"sword", false)
	assert_eq(int(fresh_reward.get("attempt_id", 0)), next.session.attempt_id(),
		"A genuinely new kill in a new attempt remains eligible.")


func test_return_retains_active_battle_after_verified_temp_failure() -> void:
	await _test_return_after_interruption("after_temp_verify")


func test_return_keeps_active_battle_and_recoverable_backup_after_rotation_failure() -> void:
	await _test_return_after_interruption("after_primary_to_backup")


func _force_return_scene_defeat(game: MvpGame) -> void:
	var actor := game.director.player
	var hp := game.session.host().actor_state(actor)
	var hit := DamageRequest.create_v101(actor, actor, StatBlock.create(
		1, hp.hp() + hp.final_stats().physical_def, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(hp.apply_damage(hit).killed)
	assert_not_null(game.step())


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


## Record an attempted Return inside real external publication, before the
## producer resumes. Keep only a weak facade reference in its signal listener.
func _watch_return_during(game: MvpGame, event_kind: StringName,
		observations: Array[Dictionary], limit: int = 1) -> void:
	var facade: WeakRef = weakref(game)
	game.event_published.connect(func(event: Dictionary) -> void:
		if StringName(event.type) != event_kind or observations.size() >= limit:
			return
		var live: MvpGame = facade.get_ref()
		var primary := DEFAULT_V2 + ProfileSaveStore.FILE_NAME
		var before := [live.app_state, live.session.generation(), live.session.attempt_id(),
			live.snapshot().tick, live.session.is_running(), FileAccess.get_sha256(primary)]
		var observed := {"before": before}
		observations.append(observed)
		observed.reply = live.return_to_menu()
		observed.after = [live.app_state, live.session.generation(), live.session.attempt_id(),
			live.snapshot().tick, live.session.is_running(), FileAccess.get_sha256(primary)])


func _assert_blocked_return(observed: Dictionary) -> void:
	assert_false(bool(observed.reply.accepted))
	assert_eq(observed.reply.reason, &"run_transition_busy")
	assert_eq(observed.after, observed.before, "Synchronous callback must not persist, detach, or alter the attempt.")


func _test_return_from_progress_event(kind: StringName) -> void:
	if not _prepare_default_test():
		return
	var main := await _boot_return_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var observations: Array[Dictionary] = []
	_watch_return_during(game, kind, observations)
	for _tick: int in 3000:
		if not observations.is_empty() or not game.session.is_running():
			break
		game.clock().advance_frame(CombatConstants.DT)
	assert_eq(observations.size(), 1)
	if observations.is_empty():
		return
	_assert_blocked_return(observations[0])
	assert_true(game.session.is_running())
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	if not game.session.is_running():
		return
	var earned := runtime.snapshot()
	assert_gt(int(earned.characters.char_1.exp), 0)
	assert_eq(int(earned.characters.char_1.world_progress.areas.area_01.next_wave),
		2 if kind == ConquestEvent.WAVE_COMPLETED else 1)
	await _mouse_click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())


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


func _bind_autosave_wall(game: MvpGame, wall: Array[int]) -> void:
	# Without the new driver the predecessor still reaches the behavioral red assertions.
	if game.get_property_list().any(func(property: Dictionary) -> bool:
		return property.name == "_v101_autosave_time_source"):
		game.set("_v101_autosave_time_source", func() -> int: return wall[0])


func _auto_frame(game: MvpGame, wall: Array[int], now_msec: int, delta: float = 0.0) -> void:
	wall[0] = now_msec
	game.clock().process_window_frame(delta, false)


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


## Use normal authored startup/player selection; control only the real scheduled
## enemy's position and remove its controller for deterministic reach witnesses.
func _wand_sight_fixture(game: MvpGame, target_x: float, player_x: float = 0.0) -> Dictionary:
	assert_true(game.start_run(int(game.get_read_model()["profile_revision"])).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var host := game.session.host()
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	assert_eq(sources.size(), 1, "Keep only the actual production player controller.")
	var hero := ActorRef.none()
	var enemy := ActorRef.none()
	for tick: int in 30:
		for actor: CombatantSnapshot in host.snapshot().actors:
			if actor.team == Combatant.Team.PLAYER:
				hero = actor.actor.actor
			elif enemy.is_none():
				enemy = actor.actor.actor
		if not enemy.is_none():
			break
		game.step()
	assert_false(hero.is_none())
	assert_false(enemy.is_none(), "Use the actual scheduled wave opponent.")
	if hero.is_none() or enemy.is_none():
		return {}
	# Keep the other authored wave spawns at the edge and outside the leash.
	# Killing the sampled opponent must not advance wave scaling between trials.
	assert_eq(game.director.run.wave, 1)
	var bodies: Dictionary = host.get("_combatants")
	var player: Combatant = bodies[hero.actor_id]
	var target: Combatant = bodies[enemy.actor_id]
	assert_eq(player.attack_range, 300.0)
	player.position = Vector2(player_x, 0)
	target.position = Vector2(target_x, 0)
	return {"host": host, "player": player, "hero": hero, "target": target,
		"enemy": enemy, "start": host.tick()}


func _wand_trace(game: MvpGame, position: float, ticks: int, speed: int = 1, player_x: float = 0.0) -> Dictionary:
	var fixture := _wand_sight_fixture(game, position, player_x)
	if fixture.is_empty():
		return {}
	var host: SimulationHost = fixture["host"]
	var player: Combatant = fixture["player"]
	var hero: ActorRef = fixture["hero"]
	var first: int = fixture["start"]
	var distance_samples: Array[float] = []
	var actions: Array[Array] = []
	var observe := func(step: StepResult) -> void:
		distance_samples.append(player.position.x)
		for event: SimEvent in step.events:
			if event.actor.equals(hero) and event.type in [
				SimEvent.ACTION_STARTED, SimEvent.PROJECTILE_RELEASED,
				SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED]:
				actions.append([step.tick - first, event.type, event.miss_reason, event.applied_damage,
					int(event.trajectory.get("arrival_tick", first)) - first])
	host.stepped.connect(observe)
	assert_true(game.set_time_scale(speed).accepted)
	@warning_ignore("integer_division")
	for frame: int in range(ticks / speed):
		assert_eq(game.clock().advance_frame(CombatConstants.DT), speed)
	host.stepped.disconnect(observe)
	assert_eq(distance_samples.size(), ticks)
	assert_true(game.stop_run().accepted)
	await get_tree().process_frame
	return {"actions": actions, "positions": distance_samples}


func _wand_trace_first(trace: Dictionary, kind: StringName) -> int:
	for row: Array in trace.get("actions", []):
		if row[1] == kind:
			return int(row[0])
	return -1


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


func _start_live_weapon_scene(family: StringName, parent: Node = null) -> Control:
	var main := _open_default(parent)
	var game: MvpGame = main.get("_game")
	assert_true(game.has_method(&"request_live_weapon_swap"), "Draft must implement the real facade, not a menu or test-only swap.")
	assert_true(game.has_method(&"live_weapon_swap_view"))
	if not game.has_method(&"request_live_weapon_swap"):
		return null
	var starter := "item_1" if family == &"sword" else "item_2"
	assert_true(game.equip(starter, int(game.get_read_model().profile_revision)).accepted)
	assert_true(game.start_run(int(game.get_read_model().profile_revision)).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	return main


func _live_wave_body(game: MvpGame, distance: float) -> Combatant:
	# Keep the real player source/clock/session and the actual scheduled actor
	# with its reward identity. Pin only the test recipient's position/pursuit.
	var host := game.session.host()
	var bodies: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	for tick: int in 40:
		for snap: CombatantSnapshot in host.snapshot().actors:
			if snap.team == Combatant.Team.ENEMY:
				var own: Combatant = bodies[game.director.player.actor_id]
				var foe: Combatant = bodies[snap.actor.actor.actor_id]
				foe.position = own.position + Vector2(distance, 0)
				return foe
		game.step()
	assert_true(false, "Expected actual authored wave spawn.")
	return null


func _wire_live_swap(game: MvpGame, incoming: StringName) -> Dictionary:
	return game.call(&"live_weapon_swap_view", incoming)


func _ask_live_swap(game: MvpGame, view: Dictionary) -> Dictionary:
	return game.call(&"request_live_weapon_swap", view)


func _watch_live_swaps(game: MvpGame) -> Array[Dictionary]:
	var settled: Array[Dictionary] = []
	var facade: WeakRef = weakref(game)
	game.action_completed.connect(func(id: int, action: StringName, accepted: bool, reason: StringName) -> void:
		if action == &"live_weapon_swap":
			var current: MvpGame = facade.get_ref()
			settled.append({"id": id, "accepted": accepted, "reason": reason,
				"family": current.get_read_model().weapon_family, "tick": current.snapshot().tick,
				"state": current.app_state})
	)
	return settled


func _step_to_live_outcome(game: MvpGame, settled: Array[Dictionary], wanted: int = 1) -> void:
	for tick: int in 80:
		if settled.size() >= wanted:
			break
		if game.step() == null:
			break
	assert_eq(settled.size(), wanted)


func test_live_weapon_true_sword_recovery_keeps_reward_earned_after_request_then_cold_reopens() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	var started := _first_typed_start(game, &"sword")
	assert_not_null(started)
	if started == null:
		return
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id]
	var host := game.session.host()
	var actor := host.actor_state(game.director.player)
	var source: WarriorController = (host.get("_sources") as Array)[0]
	var initial_sequence: int = source.get("_next_sequence")
	var seen := _watch_live_swaps(game)
	var ticket := _wire_live_swap(game, &"item_2")
	var before := _hashes(DEFAULT_V2)
	assert_false(ticket.is_empty())
	assert_true(_wire_live_swap(game, &"not_a_bag_item").is_empty())
	assert_false(game.equip("item_2", runtime.revision()).accepted, "Generic Pack operation stays menu-only before C.")
	var accepted := _ask_live_swap(game, ticket)
	assert_eq(accepted.reason, &"queued_for_step")
	assert_eq(_ask_live_swap(game, ticket).reason, &"weapon_swap_pending")
	assert_eq(_hashes(DEFAULT_V2), before, "Click/queue must not write or change loadout.")
	while host.tick() <= started.release_tick:
		game.step()
	assert_eq(seen.size(), 0, "Old genuine action recovery still owns the foreground.")
	assert_eq(runtime.weapon_family(), &"sword")
	var earned := runtime.snapshot()
	assert_gt(int(earned.characters.char_1.exp), 0)
	assert_true(earned.item_instances.has("item_3"))
	assert_eq(_wire_live_swap(game, &"item_2"), ticket, "Unrelated XP/loot does not invalidate a displayed weapon view.")
	assert_eq(_hashes(DEFAULT_V2), before)
	var max_hp := actor.max_hp()
	_step_to_live_outcome(game, seen)
	assert_eq(seen[0].id, accepted.action_id)
	assert_true(seen[0].accepted)
	assert_eq(seen[0].tick, started.end_tick + 1)
	assert_eq(seen[0].family, "wand")
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_true(host.actor_state(game.director.player) == actor)
	assert_eq(actor.max_hp(), max_hp)
	assert_eq([actor.final_stats().physical_atk, actor.final_stats().magic_atk], [100, 105])
	assert_eq(game.snapshot().find(game.director.player).attack_range, 300.0)
	assert_true((host.get("_sources") as Array)[0] == source)
	assert_true(bool(source.get("_hold_at_typed_reach")))
	assert_gte(int(source.get("_next_sequence")), initial_sequence)
	var committed := runtime.snapshot()
	assert_eq(committed.characters.char_1.exp, earned.characters.char_1.exp)
	assert_eq(committed.characters.char_1.mastery_by_family, earned.characters.char_1.mastery_by_family)
	assert_eq(committed.item_instances, earned.item_instances)
	assert_eq(committed.characters.char_1.equipment.weapon, "item_2")
	assert_has(committed.characters.char_1.inventory, "item_1")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), committed)
	assert_false(runtime.has_checkpoint_changes(), "One swap promotion coalesces already earned dirty state.")
	assert_eq(_ask_live_swap(game, ticket).reason, &"stale_weapon_view")
	assert_true(game.return_to_menu().accepted)
	main.free()
	var reopened := _open_default()
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_eq(loaded.snapshot(), committed)
	assert_eq(_hashes(DEFAULT_V1), v1)


func test_live_weapon_actual_wand_flight_kill_preserves_old_credit_after_same_tick_sword_swap() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"wand")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var foe := _live_wave_body(game, 95.0)
	assert_not_null(foe)
	var old := _first_typed_start(game, &"wand")
	assert_not_null(old)
	if old == null:
		return
	var host := game.session.host()
	while host.tick() <= old.release_tick:
		game.step()
	assert_eq(host.bookkeeping_sizes().typed_flights, 1)
	var settled := _watch_live_swaps(game)
	var witness: Array[Dictionary] = []
	var facade: WeakRef = weakref(game)
	game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void:
		for row: Dictionary in rows:
			if StringName(row.type) == SimEvent.ATTACK_HIT and int(row.get("action_instance_id", -1)) == old.action_sequence:
				var live: MvpGame = facade.get_ref()
				witness.append({"row": row, "family": live.get_read_model().weapon_family})
	)
	var request := _ask_live_swap(game, _wire_live_swap(game, &"item_1"))
	assert_true(request.accepted)
	_step_to_live_outcome(game, settled)
	assert_true(settled[0].accepted)
	assert_eq(settled[0].tick, old.end_tick + 1)
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(runtime.selected_row().mastery_by_family.get("wand"), 10)
	assert_false(runtime.selected_row().mastery_by_family.has("sword"))
	assert_eq(runtime.selected_row().exp, 100)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	assert_eq(witness.size(), 1, "The post-step combat observer receives the old admitted impact.")
	if witness.size() == 1:
		assert_eq(witness[0].family, "sword")
		assert_eq(witness[0].row.origin_family_id, &"wand")
		assert_eq(witness[0].row.applied_damage, 40)


func _test_live_weapon_checkpoint_fault(phase: String, reenter: bool) -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var host := game.session.host()
	var hero := game.director.player.duplicate_ref()
	var actor := host.actor_state(hero)
	var view := _wire_live_swap(game, &"item_2")
	var seen := _watch_live_swaps(game)
	var initial := runtime.snapshot()
	var old_disk := _store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data()
	var old_hashes := _hashes(DEFAULT_V2)
	var controls := {"writes": 0, "nested": 0}
	var cb: WeakRef = weakref(game)
	game.profile_store.fault_hook = func(at: String) -> bool:
		if at == "after_temp_write":
			controls.writes += 1
		if reenter and at == "after_temp_verify":
			controls.nested += 1
			var live: MvpGame = cb.get_ref()
			var running := live.session
			var phase_host := running.host()
			var clock := running.clock()
			var stamp := [phase_host.tick(), running.generation(), running.attempt_id(), clock.is_paused(), clock.last_frame_steps()]
			assert_false(phase_host.step().ran)
			assert_false(live.step().ran)
			assert_eq(clock.advance_frame(CombatConstants.DT), 0)
			clock.process_window_frame(0.25, true)
			clock.bind_host(null)
			clock.notify_focus_lost()
			clock.notify_minimized()
			clock.notify_close_requested()
			assert_false(clock.set_time_scale(4, true))
			clock.set_manual_pause(true)
			assert_eq(live.set_paused(true).reason, &"run_transition_busy")
			assert_eq(live.set_time_scale(4).reason, &"run_transition_busy")
			assert_false(phase_host.start(running.generation() + 20, ValidationResult.new(), 99, &"char_1", true))
			assert_false(running.start(99, 42, ValidationResult.new(), &"char_1", V101W1BattleContent.enemy_spawn))
			phase_host.stop()
			assert_true(running.stop().is_empty())
			running.dispose()
			assert_false(phase_host.remove_actor(hero))
			assert_false(live.request_focus_checkpoint().succeeded())
			assert_false(live.request_quit_checkpoint().succeeded())
			assert_eq(live.return_to_menu().reason, &"run_transition_busy")
			assert_eq(_ask_live_swap(live, view).reason, &"run_transition_busy")
			assert_eq([phase_host.tick(), running.generation(), running.attempt_id(), clock.is_paused(), clock.last_frame_steps()], stamp)
			assert_true(running.is_running())
			assert_true(phase_host.actor_state(hero) == actor)
		return at == phase
	var req := _ask_live_swap(game, view)
	assert_true(req.accepted)
	_step_to_live_outcome(game, seen)
	assert_eq(seen[0].id, req.action_id)
	assert_eq(controls.writes, 1)
	assert_eq(controls.nested, 1 if reenter else 0)
	assert_true(game.session.host() == host and host.actor_state(hero) == actor)
	assert_eq(_hashes(DEFAULT_V1), v1)
	if phase.is_empty():
		assert_true(seen[0].accepted)
		assert_eq(runtime.weapon_family(), &"wand")
		assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	else:
		assert_false(seen[0].accepted)
		assert_eq(runtime.snapshot(), initial)
		assert_eq(runtime.weapon_family(), &"sword")
		assert_eq(_wire_live_swap(game, &"item_2"), view, "Failure does not consume gear epoch or ownership.")
		var recovered := _store(DEFAULT_V2).load_snapshot()
		assert_eq(recovered.snapshot.duplicate_data(), old_disk)
		var new_hashes := _hashes(DEFAULT_V2)
		if phase == "after_primary_to_backup":
			assert_false(new_hashes.has(ProfileSaveStore.FILE_NAME))
			assert_eq(new_hashes[ProfileSaveStore.BACKUP_NAME], old_hashes[ProfileSaveStore.FILE_NAME])
		else:
			assert_eq(new_hashes[ProfileSaveStore.FILE_NAME], old_hashes[ProfileSaveStore.FILE_NAME])
			assert_eq(new_hashes[ProfileSaveStore.BACKUP_NAME], old_hashes[ProfileSaveStore.BACKUP_NAME])
		game.profile_store.fault_hook = Callable()
		assert_true(_ask_live_swap(game, view).accepted)
		_step_to_live_outcome(game, seen, 2)
		assert_true(seen[1].accepted)
		assert_eq(runtime.weapon_family(), &"wand")
	game.profile_store.fault_hook = Callable()


func test_live_weapon_early_failure_keeps_both_verified_copies_and_retries() -> void:
	_test_live_weapon_checkpoint_fault("after_temp_verify", false)


func test_live_weapon_late_failure_keeps_recoverable_prior_primary_and_retries() -> void:
	_test_live_weapon_checkpoint_fault("after_primary_to_backup", false)


func test_live_weapon_writer_holds_tick_accumulator_actor_and_lifecycle_through_real_hook() -> void:
	_test_live_weapon_checkpoint_fault("", true)


func test_live_weapon_failed_return_keeps_pending_but_success_cancels_exactly_once() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var seen := _watch_live_swaps(game)
	var ticket := _wire_live_swap(game, &"item_2")
	var request := _ask_live_swap(game, ticket)
	assert_true(request.accepted)
	var tick := game.snapshot().tick
	game.profile_store.fault_hook = func(at: String) -> bool: return at == "after_temp_verify"
	assert_false(game.return_to_menu().accepted)
	assert_eq(game.snapshot().tick, tick)
	assert_eq(seen.size(), 0)
	assert_eq(_ask_live_swap(game, ticket).reason, &"weapon_swap_pending")
	game.profile_store.fault_hook = Callable()
	assert_true(game.return_to_menu().accepted)
	assert_eq(seen.size(), 1)
	assert_eq(seen[0].id, request.action_id)
	assert_false(seen[0].accepted)
	assert_eq(seen[0].state, MvpGame.AppState.MENU)
	assert_true(game.start_run(int(game.get_read_model().profile_revision)).accepted)
	assert_eq(game.get_read_model().weapon_family, "sword")
	assert_eq(_ask_live_swap(game, ticket).reason, &"stale_weapon_view")
	assert_eq(seen.size(), 1)


func test_live_weapon_full_pack_same_family_keeps_queued_action_and_aba_rejects_old_click() -> void:
	if not _prepare_default_test():
		return
	var catalog := V101W1BattleContent.item_catalog()
	var diag := ValidationResult.new()
	# Use an isolated test catalog solely so two genuine Sword instances can
	# carry different rolls; the production W1 Bronze starter range is fixed.
	var sword: V101ItemTemplate = catalog[&"w1_starter_sword"]
	sword.main_roll_rules = [ItemRollRule.create(&"bronze", &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 20, 25)]
	var store := ProfileSaveStore.create_v101(catalog, diag, DEFAULT_V2)
	var seed := V101ProfileBootstrap.initialize(store, 123, catalog)
	assert_true(seed.has_profile(), seed.diagnostics.summary())
	var setup := seed.snapshot.duplicate_data()
	var row: Dictionary = setup.characters.char_1
	row.inventory = ["item_2"]
	row.equipment = {"weapon": "item_1"}
	for i: int in range(3, V101ProfileItems.PACK_CAPACITY + 2):
		var id := "item_%d" % i
		var item: Dictionary = setup.item_instances.item_1.duplicate(true)
		item.instance_id = id
		if i == 3:
			item.main_stats[0].value = 25
		setup.item_instances[id] = item
		row.inventory.append(id)
	setup.next_item_counter = V101ProfileItems.PACK_CAPACITY + 2
	assert_eq(row.inventory.size(), V101ProfileItems.PACK_CAPACITY)
	var saved := store.save_snapshot(SaveSnapshot.create(setup))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	if not saved.succeeded():
		return
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	_default_mains.append(main)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, V101ConquestRewards.create_representative_pilot(catalog, diag))
	assert_not_null(runtime, diag.summary())
	assert_true(main.call("inject_fixture", null, runtime), "Preserve the existing detached full-Pack W1 runtime.")
	add_child(main)
	var game: MvpGame = main.get("_game")
	assert_true(game.has_method(&"request_live_weapon_swap"))
	if not game.has_method(&"request_live_weapon_swap"):
		return
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	if foe == null:
		return
	var host := game.session.host()
	var hero := game.director.player.duplicate_ref()
	var source: WarriorController = (host.get("_sources") as Array)[0]
	var view := _wire_live_swap(game, &"item_3")
	assert_true(_ask_live_swap(game, view).accepted)
	var scheduler: ActionScheduler = host.get("_scheduler")
	var installed: Dictionary = host.get("_bound_actions")[hero.actor_id]
	assert_eq(scheduler.submit(hero, foe.actor(), installed[&"w1_sword_active"]), &"")
	var settled := _watch_live_swaps(game)
	var step := game.step()
	assert_eq(settled.size(), 1)
	assert_true(settled[0].accepted)
	assert_eq(runtime.equipped_items().get(&"weapon"), &"item_3")
	assert_eq(runtime.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(runtime.inventory_ids()[1], &"item_1")
	assert_true((host.get("_sources") as Array)[0] == source)
	assert_eq(game.get_read_model().stats.physical_atk, 130, "Replace the rolled input and apply the Sword passive exactly once.")
	var preserved := step.events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED and event.action_def_id == &"w1_sword_active")
	assert_eq(preserved.size(), 1, "Same family leaves the legitimate unstarted active selected, not the controller's normal.")
	assert_eq(scheduler.active_snapshot(hero).source_stats.physical_atk, 130)
	assert_eq(runtime.snapshot().item_instances, setup.item_instances)
	var before := _wire_live_swap(game, &"item_2")
	assert_true(_ask_live_swap(game, before).accepted)
	_step_to_live_outcome(game, settled, 2)
	assert_true(settled[1].accepted)
	assert_true(_ask_live_swap(game, _wire_live_swap(game, &"item_3")).accepted)
	_step_to_live_outcome(game, settled, 3)
	assert_true(settled[2].accepted)
	assert_eq(runtime.equipped_items().get(&"weapon"), &"item_3")
	assert_eq(runtime.inventory_ids().size(), V101ProfileItems.PACK_CAPACITY)
	var hashes := _hashes(DEFAULT_V2)
	assert_eq(_ask_live_swap(game, before).reason, &"stale_weapon_view")
	assert_eq(_hashes(DEFAULT_V2), hashes, "Old click cannot replay even when both physical item IDs are back in place.")
	assert_eq(_store_for_test_catalog(catalog).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())


func _store_for_test_catalog(catalog: Dictionary) -> ProfileSaveStore:
	return ProfileSaveStore.create_v101(catalog, ValidationResult.new(), DEFAULT_V2)


func test_live_weapon_pending_drops_on_real_defeat_without_a_swap_write_or_next_attempt_reuse() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var seen := _watch_live_swaps(game)
	var view := _wire_live_swap(game, &"item_2")
	var req := _ask_live_swap(game, view)
	assert_true(req.accepted)
	var ordered: Array[String] = []
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			ordered.append("checkpoint")
		return false
	_force_return_scene_defeat(game)
	assert_eq(game.app_state, MvpGame.AppState.FAILED)
	assert_eq(seen.size(), 1)
	assert_false(seen[0].accepted)
	assert_eq(seen[0].id, req.action_id)
	assert_eq(seen[0].state, MvpGame.AppState.FAILED)
	assert_eq(ordered, ["checkpoint"], "Only the existing defeat checkpoint, no swap promotion.")
	assert_eq(runtime.weapon_family(), &"sword")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	assert_true(game.retry().accepted)
	assert_eq(_ask_live_swap(game, view).reason, &"stale_weapon_view")
	assert_eq(seen.size(), 1)
	assert_eq(runtime.weapon_family(), &"sword")
	game.profile_store.fault_hook = Callable()


func test_live_weapon_one_write_consumes_proven_closed_receipts_after_failed_wave_checkpoint() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var wall: Array[int] = [0]
	_bind_autosave_wall(game, wall)
	var failures := [0]
	var owner: WeakRef = weakref(game)
	game.profile_store.fault_hook = func(phase: String) -> bool:
		var live: MvpGame = owner.get_ref()
		if phase == "after_temp_verify" and live.director.run.wave == 1 and live.director.run.phase == ConquestRun.Phase.INTERMISSION:
			failures[0] += 1
			return true
		return false
	for i: int in 2400:
		if game.director.run.phase == ConquestRun.Phase.INTERMISSION:
			break
		game.step()
	assert_eq(failures, [1])
	assert_eq(game.director.run.wave, 1)
	assert_eq(game.director.run.phase, ConquestRun.Phase.INTERMISSION)
	var earned := runtime.snapshot()
	var prefix: int = runtime.get("_closed_receipt_prefix")
	assert_gt(prefix, 0)
	assert_eq(earned.characters.char_1.reward_claim_ids.size(), prefix)
	assert_eq(earned.characters.char_1.world_progress.areas.area_01.next_wave, 2)
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data().characters.char_1.world_progress.areas.area_01.next_wave, 1)
	var writes := [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			writes[0] += 1
		return false
	var seen := _watch_live_swaps(game)
	assert_true(_ask_live_swap(game, _wire_live_swap(game, &"item_2")).accepted)
	_step_to_live_outcome(game, seen)
	assert_true(seen[0].accepted)
	assert_eq(writes, [1])
	var persisted := _store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data()
	assert_eq(persisted.characters.char_1.reward_claim_ids, [])
	assert_eq(persisted.characters.char_1.exp, earned.characters.char_1.exp)
	assert_eq(persisted.characters.char_1.mastery_by_family, earned.characters.char_1.mastery_by_family)
	assert_eq(persisted.characters.char_1.world_progress, earned.characters.char_1.world_progress)
	assert_eq(persisted.item_instances, earned.item_instances)
	assert_eq(runtime.snapshot(), persisted)
	assert_false(runtime.has_checkpoint_changes())
	_auto_frame(game, wall, 30_000, 0.0)
	assert_eq(writes, [1], "No second timed checkpoint for the already accepted graph or receipt prefix.")
	assert_eq(_hashes(DEFAULT_V1), v1)
	game.profile_store.fault_hook = Callable()


func test_live_weapon_success_clears_the_failed_return_notice_after_the_pending_write() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var outcomes := _watch_live_swaps(game)
	var pending := _ask_live_swap(game, _wire_live_swap(game, &"item_2"))
	assert_true(pending.accepted)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(game.return_to_menu().accepted)
	assert_true(game.save_notice.to_lower().contains("try return"))
	assert_eq(outcomes.size(), 0)
	assert_eq(runtime.weapon_family(), &"sword")
	game.profile_store.fault_hook = Callable()
	_step_to_live_outcome(game, outcomes)
	assert_eq(outcomes[0].id, pending.action_id)
	assert_true(outcomes[0].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_false(runtime.has_checkpoint_changes())
	assert_eq(game.save_notice, "", "A completed whole-graph write clears only the earlier stale failure.")
	assert_eq(game.last_message, "Weapon swapped.")


func test_live_weapon_prepared_writer_cannot_heal_bound_actor_but_can_heal_other_actor() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"sword")
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var host := game.session.host()
	var hero := game.director.player.duplicate_ref()
	var actor := host.actor_state(hero)
	var foe := _live_wave_body(game, 300.0)
	assert_not_null(foe)
	if foe == null:
		return
	var enemy := foe.actor()
	for target: ActorCombatState in [actor, foe.state]:
		var damage := DamageRequest.create_v101(target.actor(), target.actor(),
			StatBlock.create(1, target.final_stats().physical_def + 5, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
		assert_eq(target.apply_damage(damage).applied, 5)
	var player_hp := actor.hp()
	var enemy_hp := foe.state.hp()
	var seen := _watch_live_swaps(game)
	var calls: Array[Vector2i] = []
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			var healed_player := host.heal_actor(hero, 1)
			var healed_enemy := host.heal_actor(enemy, 1)
			calls.append(Vector2i(healed_player, healed_enemy))
		return false
	var pending := _ask_live_swap(game, _wire_live_swap(game, &"item_2"))
	assert_true(pending.accepted)
	_step_to_live_outcome(game, seen)
	assert_eq(calls, [Vector2i(0, 1)], "Only the actor protected by the verified ticket refuses immediate external HP changes.")
	assert_eq(actor.hp(), player_hp)
	assert_eq(foe.state.hp(), enemy_hp + 1)
	assert_true(seen[0].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(_store(DEFAULT_V2).load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
	game.profile_store.fault_hook = Callable()


func _live_pack_viewport(size: Vector2i = Vector2i(1920, 1080)) -> SubViewport:
	var input_view := SubViewport.new()
	input_view.size = size
	# Mirror the project canvas configuration; the window can have fewer
	# physical pixels while UI events still address the fixed logical canvas.
	input_view.size_2d_override = Vector2i(1920, 1080)
	input_view.size_2d_override_stretch = true
	add_child_autofree(input_view)
	return input_view


func _assert_w1_registered_pack_icon(main: Control, row_name: String, stem: String) -> void:
	var card := main.find_child(row_name, true, false)
	assert_not_null(card)
	if card == null:
		return
	var icon := card.find_child("ItemIcon", true, false)
	assert_not_null(icon, "The actual Pack cell or slot owns an item icon.")
	if icon == null:
		return
	assert_true(icon.has_method("registered_icon_texture"), "The actual Pack row owns the registered icon.")
	if not icon.has_method("registered_icon_texture"):
		return
	var texture := icon.call("registered_icon_texture") as Texture2D
	assert_not_null(texture)
	if texture != null:
		assert_eq(texture.get_size(), Vector2(128, 128))
		assert_eq(texture.resource_path, "res://assets/characters/equipment/w1_r02/%s_icon.png" % stem)


func _assert_w1_registered_held(rig: Node2D, stem: String, region: Rect2, pivot: Vector2, scale: Vector2) -> void:
	var body := rig.get_node("LockedCharacterBody") as Node2D
	assert_true(body.has_method("registered_weapon_sprite"), "The actual live rig owns the registered held sprite.")
	if not body.has_method("registered_weapon_sprite"):
		return
	var held := body.call("registered_weapon_sprite") as Sprite2D
	assert_not_null(held)
	if held == null:
		return
	assert_true(held.is_visible_in_tree())
	assert_eq(held.get_parent(), body.call("weapon_node"))
	assert_eq(held.get_parent().get_parent(), body.call("mount_node", "main_hand"))
	assert_eq(held.get_index(), 0, "Existing hand cap remains in front of the mounted sprite.")
	assert_eq(held.position, Vector2.ZERO)
	assert_eq(held.offset, -pivot)
	assert_eq(held.scale, scale)
	assert_almost_eq(held.rotation_degrees, 90.0, 0.001)
	assert_false(held.centered)
	assert_false(held.flip_h, "The existing mirrored rig already reflects the hand.")
	var atlas := held.texture as AtlasTexture
	assert_not_null(atlas)
	if atlas != null:
		assert_true(atlas.filter_clip)
		assert_eq(atlas.region, region)
		assert_eq(atlas.atlas.resource_path, "res://assets/characters/equipment/w1_r02/%s_atlas.png" % stem)


func _assert_w1_preview(main: Control, node_name: String, wand: bool) -> void:
	var preview := main.find_child(node_name, true, false) as ClassPreview
	assert_not_null(preview)
	if preview == null:
		return
	assert_eq(preview.class_id, &"mage" if wand else &"warrior", "Preview motion follows the committed family, not Base's default prop.")
	assert_not_null(preview.rig)
	if preview.rig != null:
		if wand:
			_assert_w1_registered_held(preview.rig, "emberwood", Rect2(0, 0, 96, 320), Vector2(47.03, 232.99), Vector2(0.35, 0.35))
		else:
			_assert_w1_registered_held(preview.rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))


func test_w1_weapon_previews_follow_committed_family_through_closed_pack_and_cold_reopen() -> void:
	if not _prepare_default_test():
		return
	ClassPreview.force_live = true # Exercise the actual preview nodes even without native window pixels.
	var input_view := _live_pack_viewport(Vector2i(1280, 720))
	var main := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	var stock := _hashes(DEFAULT_V1)
	var game: MvpGame = main.get("_game")
	await _mouse_click(main, "MenuInventory")
	_assert_w1_registered_pack_icon(main, "Item_item_1", "sunedge")
	_assert_w1_registered_pack_icon(main, "Item_item_2", "emberwood")
	await _mouse_click(main, "Equip_item_1")
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(main, "HeroPortrait", false)
	await _mouse_click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_not_null(_live_wave_body(game, 24.0))
	var strike := _first_typed_start(game, &"sword")
	assert_not_null(strike)
	if strike == null:
		return
	var outcomes := _watch_live_swaps(game)
	await _mouse_click(main, "CombatInventory")
	await _mouse_click(main, "Equip_item_2")
	await _mouse_click(main, "CombatInventory")
	assert_false(bool(main.get("_inventory_open")))
	assert_eq(outcomes.size(), 0)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(main, "HudPortrait", false)
	var hp_bar := main.find_child("PlayerHpBar", true, false)
	_step_to_live_outcome(game, outcomes)
	assert_true(outcomes.size() == 1 and outcomes[0].accepted)
	await get_tree().process_frame
	_assert_w1_preview(main, "HudPortrait", true)
	assert_true(main.find_child("PlayerHpBar", true, false) == hp_bar, "Only the frozen portrait is refreshed.")
	assert_true(game.return_to_menu().accepted)
	main.free()
	var cold := _open_default(input_view)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_w1_preview(cold, "HeroPortrait", true)
	await _mouse_click(cold, "MenuInventory")
	_assert_w1_registered_pack_icon(cold, "Slot_weapon", "emberwood")
	_assert_w1_registered_pack_icon(cold, "Item_item_1", "sunedge")
	var reopened: V101ProfileRuntime = cold.get("v101_profile_runtime")
	assert_eq(reopened.weapon_family(), &"wand")
	assert_eq(_hashes(DEFAULT_V1), stock)


func test_live_pack_pointer_queues_sword_to_wand_through_reward_and_keeps_same_run() -> void:
	if not _prepare_default_test():
		return
	var v1 := _hashes(DEFAULT_V1)
	var main := _start_live_weapon_scene(&"sword", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(_live_wave_body(game, 24.0))
	var fore := _first_typed_start(game, &"sword")
	assert_not_null(fore)
	if fore == null:
		return
	var rig := _base_rig(main)
	var hero := game.director.player.duplicate_ref()
	var scope := [game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave, hero.actor_id]
	var old_tick := game.snapshot().tick
	var saved_before := _hashes(DEFAULT_V2)
	var outcome := _watch_live_swaps(game)
	var audio: AudioDirector = main.get("_audio")
	var count_confirms := func() -> int:
		return audio.recent_requests().filter(func(req: Dictionary) -> bool: return req.get("cue") == &"ui_confirm").size()
	var confirms_before: int = int(count_confirms.call())
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	_assert_w1_registered_pack_icon(main, "Slot_weapon", "sunedge")
	_assert_w1_registered_pack_icon(main, "Item_item_2", "emberwood")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	var swap := _button(main, "Equip_item_2")
	assert_false(swap.disabled, "Normal in-battle Pack must expose legal Weapon SWAP without leaving.")
	assert_eq(swap.text, "SWAP")
	assert_true(_button(main, "Unequip_weapon").disabled, "Live replacement does not unlock UNEQUIP.")
	if swap.disabled:
		return
	await _mouse_click(main, "Equip_item_2")
	var queued := _button(main, "Equip_item_2")
	assert_true(queued.disabled)
	assert_eq(queued.text, "QUEUED")
	assert_true(String(main.find_child("PackLoadoutGuide", true, false).text).to_lower().contains("queued"))
	assert_false(String(main.get("_status").text).to_lower().contains("weapon swapped"))
	var pending: Dictionary = game.get("_v101_live_swap")
	assert_false(pending.is_empty())
	var pending_id: int = int(pending.get("id", -1))
	var queued_epoch: int = int(game.get_read_model().live_weapon_epoch)
	assert_eq(count_confirms.call(), confirms_before, "A queued request does not play the success cue.")
	await _mouse_click(main, "CombatInventory")
	assert_false(bool(main.get("_inventory_open")))
	await _mouse_click(main, "CombatInventory")
	assert_true(bool(main.get("_inventory_open")))
	assert_eq(_button(main, "Equip_item_2").text, "QUEUED")
	assert_true(_button(main, "Equip_item_2").disabled)
	assert_eq(game.get("_v101_live_swap").get("id"), pending_id, "Reopened Pack reuses the existing authoritative command.")
	assert_eq(game.get_read_model().live_weapon_epoch, queued_epoch)
	assert_eq(count_confirms.call(), confirms_before)
	assert_eq(runtime.weapon_family(), &"sword")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	assert_eq(_hashes(DEFAULT_V2), saved_before)
	assert_eq(outcome.size(), 0)
	assert_false(game.clock().is_paused())
	while game.snapshot().tick <= fore.release_tick:
		game.step()
	assert_gt(game.snapshot().tick, old_tick, "The actual Pack does not pause or restart the run.")
	assert_gt(int(runtime.selected_row().exp), 0)
	assert_eq(outcome.size(), 0)
	assert_eq(_button(main, "Equip_item_2").text, "QUEUED", "Real XP/loot cannot clear the pending Pack row.")
	# Let older UI clicks naturally expire from the bounded audio pool
	# without advancing or altering a single authoritative combat tick.
	for i: int in 12:
		audio.advance(0.05)
	_step_to_live_outcome(game, outcome)
	if outcome.is_empty():
		return
	assert_true(outcome[0].accepted)
	assert_eq(outcome[0].id, pending_id)
	assert_eq(outcome[0].tick, fore.end_tick + 1)
	assert_eq(count_confirms.call(), confirms_before + 1, "Only the settled swap plays one confirmation.")
	assert_eq([game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_true(_base_rig(main) == rig)
	assert_eq(rig.call("_class_gear"), "staff")
	assert_eq(int(rig.get("_last_typed_action_id")), fore.action_sequence)
	# The old controls are queued for deletion by the rebuild. Check the
	# inputs/labels of the newly rendered panel after the UI frame settles.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(String(main.find_child("PackLoadoutFeedback", true, false).text).to_lower().contains("swapped"))
	_assert_w1_registered_pack_icon(main, "Slot_weapon", "emberwood")
	_assert_w1_registered_pack_icon(main, "Item_item_1", "sunedge")
	_assert_w1_registered_held(rig, "emberwood", Rect2(0, 0, 96, 320), Vector2(47.03, 232.99), Vector2(0.35, 0.35))
	assert_false(_button(main, "Equip_item_1").disabled)
	assert_true(_button(main, "Unequip_weapon").disabled)
	assert_not_null(_live_wave_body(game, 90.0))
	var cast := _first_typed_start(game, &"wand")
	assert_not_null(cast)
	if cast != null:
		assert_gt(cast.action_sequence, fore.action_sequence)
		assert_eq(int(rig.get("_last_typed_action_id")), cast.action_sequence, "Real first new-family Cast reaches the original live rig.")
		assert_gte(rig.resolved_action_pose_time(), 0.0)
	assert_eq(_hashes(DEFAULT_V1), v1)


func test_live_pack_pointer_wand_to_sword_keeps_original_flight_audio_and_stale_view_cannot_replay() -> void:
	if not _prepare_default_test():
		return
	var main := _start_live_weapon_scene(&"wand", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var audio: AudioDirector = main.get("_audio")
	assert_not_null(_live_wave_body(game, 95.0))
	var delivered: Array[Dictionary] = []
	game.combat_events_resolved.connect(func(rows: Array[Dictionary]) -> void:
		for row: Dictionary in rows:
			if row.type == SimEvent.ACTION_STARTED and row.get("origin_family_id") == &"wand":
				delivered.append(row)
	)
	var old := _first_typed_start(game, &"wand")
	assert_not_null(old)
	if old == null:
		return
	while game.snapshot().tick <= old.release_tick:
		game.step()
	assert_eq(game.session.host().bookkeeping_sizes().typed_flights, 1)
	var rig := _base_rig(main)
	var source := game.director.player.duplicate_ref()
	var scope := [game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave]
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	var old_button := _button(main, "Equip_item_1")
	assert_false(old_button.disabled, "A visible Sword Pack row is enabled in active Wand combat.")
	if old_button.disabled:
		return
	var stale: Callable = old_button.pressed.get_connections()[0].callable
	await _mouse_click(main, "Equip_item_1")
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	assert_eq(settled[0].tick, old.end_tick + 1)
	assert_eq(runtime.weapon_family(), &"sword")
	_assert_w1_registered_held(rig, "sunedge", Rect2(0, 0, 125, 305), Vector2(65, 237), Vector2(0.32, 0.523))
	assert_eq(runtime.selected_row().mastery_by_family.get("wand"), 10)
	assert_eq(game.session.host().bookkeeping_sizes().typed_flights, 0)
	var hit_cues := audio.recent_requests().filter(func(req: Dictionary) -> bool: return req.get("source") == "hit")
	assert_true(hit_cues.any(func(req: Dictionary) -> bool: return req.get("cue") == &"mage_bolt"),
		"The old admitted Wand flight sounds like Wand, even with Sword equipped at impact.")
	await get_tree().process_frame
	await get_tree().process_frame
	var wand_row := _button(main, "Equip_item_2")
	assert_false(wand_row.disabled, "The finished swap made the outgoing Wand clickable again.")
	if wand_row.disabled:
		return
	await _mouse_click(main, "Equip_item_2")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq([game.session, game.session.generation(), game.session.attempt_id(), game.director.run.wave], scope)
	assert_true(game.director.player.equals(source))
	assert_true(_base_rig(main) == rig)
	assert_eq(int(rig.get("_last_typed_action_id")), old.action_sequence)
	await get_tree().process_frame
	await get_tree().process_frame
	var exact := _hashes(DEFAULT_V2)
	stale.call()
	assert_eq(_hashes(DEFAULT_V2), exact)
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(settled.size(), 2)
	assert_true(String(main.find_child("PackLoadoutFeedback", true, false).text).to_lower().contains("pick"))
	assert_eq(delivered.size(), 1)
	if not delivered.is_empty():
		var retired: Dictionary = delivered[0].duplicate(true)
		var logical := int(rig.get("_resolved_tick"))
		# Current actor/tick/family are valid on purpose; only the already
		# seen sequence makes this rewrapped old cue stale after the ABA.
		retired["tick"] = logical
		retired["start_tick"] = logical
		retired["release_tick"] = logical + 12
		retired["end_tick"] = logical + 30
		assert_false(rig.apply_typed_action_event(retired))
	assert_true(game.return_to_menu().accepted)
	main.free()
	var cold := _open_default()
	var reopened: V101ProfileRuntime = cold.get("v101_profile_runtime")
	assert_eq(reopened.weapon_family(), &"wand")
	assert_eq(reopened.selected_row().mastery_by_family.get("wand"), 10)


func test_live_pack_pointer_rebinds_effective_wand_range_then_restores_sword_in_same_wave() -> void:
	if not _prepare_default_test():
		return
	var expected_range := 300.0
	var main := _start_live_weapon_scene(&"sword", _live_pack_viewport())
	if main == null:
		return
	var game: MvpGame = main.get("_game")
	var host := game.session.host()
	var actor_ref := game.director.player
	var foe := _live_wave_body(game, 24.0)
	var old_swing := _first_typed_start(game, &"sword")
	assert_not_null(foe)
	assert_not_null(old_swing)
	if foe == null or old_swing == null:
		return
	var hero: Combatant = host.get("_combatants")[actor_ref.actor_id]
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, actor_ref.actor_id]
	foe.position = Vector2(500, 0)
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	await _mouse_click(main, "Equip_item_2")
	var queued := _button(main, "Equip_item_2")
	if queued == null:
		return
	assert_eq(queued.text, "QUEUED")
	assert_eq(host.snapshot().find(actor_ref).attack_range, 30.0)
	assert_eq(settled.size(), 0)
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	assert_eq(settled[0].family, "wand")
	assert_eq(host.snapshot().find(actor_ref).attack_range, expected_range)
	var origin := hero.position
	foe.position = origin + Vector2(expected_range, 0)
	var foe_id := foe.actor().actor_id
	var cast: SimEvent
	var release: SimEvent
	var impact: SimEvent
	for i: int in 80:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.other_actor == null or event.other_actor.actor_id != foe_id or event.origin_family_id != &"wand":
				continue
			if event.type == SimEvent.ACTION_STARTED and cast == null:
				cast = event
			elif cast != null and event.action_sequence == cast.action_sequence:
				if event.type == SimEvent.PROJECTILE_RELEASED:
					release = event
				elif event.type == SimEvent.ATTACK_HIT:
					impact = event
		if impact != null:
			break
	assert_not_null(cast, "Actual auto combat starts Wand without walking into melee distance.")
	assert_not_null(release)
	assert_not_null(impact)
	if cast == null or release == null or impact == null:
		return
	assert_eq(cast.action_def_id, &"w1_wand_normal")
	assert_eq(release.tick - cast.tick, 12)
	assert_eq(impact.tick - release.tick, int(expected_range / 5.0) - 1)
	assert_eq(release.trajectory["origin"], origin)
	assert_almost_eq(Vector2(release.trajectory["endpoint"]).distance_to(origin), expected_range, 0.001)
	assert_eq(hero.position, origin)
	assert_gt(impact.applied_damage, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "Equip_item_1")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_eq(settled[1].family, "sword")
	assert_eq(host.snapshot().find(actor_ref).attack_range, 30.0)
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	var far := _live_wave_body(game, 260.0)
	assert_not_null(far)
	if far == null:
		return
	for i: int in 8:
		var step := game.step()
		if step == null:
			break
		assert_false(step.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTION_STARTED and event.origin_family_id == &"sword"))
	far.position = hero.position + Vector2(24, 0)
	assert_not_null(_first_typed_start(game, &"sword"), "The same actor resumes actual Sword contact behavior.")
	print("W1_LIVE_RANGE_WITNESS reach=%.0f cast=%d release=%d hit=%d damage=%d reverse=30 scope=%s" %
		[expected_range, cast.tick, release.tick, impact.tick, impact.applied_damage, str(scope)])


func _open_projectile_log_scene(parent: Node = null) -> ProjectileLogMain:
	return _open_default(parent, ProjectileLogMain) as ProjectileLogMain


func _wait_wand_event(game: MvpGame, kind: StringName, sequence: int = -1) -> SimEvent:
	for i: int in 100:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.origin_family_id == &"wand" and event.type == kind and (sequence < 0 or event.action_sequence == sequence):
				return event
	return null


func _projectile_log_rows(main: ProjectileLogMain, first: int, sequence: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i: int in range(first, main.projectile_log.size()):
		var row := main.projectile_log[i]
		if int(row.get("flight_sequence", -1)) == sequence:
			rows.append(row)
	return rows


func test_live_pack_projectile_log_joins_actual_300_hit_after_reverse_swap() -> void:
	if not _prepare_default_test():
		return
	var main := _open_projectile_log_scene(_live_pack_viewport())
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_1", runtime.revision()).accepted)
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	var foe := _live_wave_body(game, 24.0)
	assert_not_null(foe)
	assert_not_null(_first_typed_start(game, &"sword"))
	if foe == null:
		return
	foe.position = Vector2(500, 0)
	var scope := [game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id]
	var settled := _watch_live_swaps(game)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	await _mouse_click(main, "Equip_item_2")
	_step_to_live_outcome(game, settled)
	if settled.is_empty():
		return
	assert_true(settled[0].accepted)
	var host := game.session.host()
	var hero: Combatant = host.get("_combatants")[game.director.player.actor_id]
	foe.position = hero.position + Vector2(300, 0)
	var release := _wait_wand_event(game, SimEvent.PROJECTILE_RELEASED)
	assert_not_null(release)
	if release == null:
		return
	var rows := _projectile_log_rows(main, 0, release.action_sequence)
	assert_eq(rows.size(), 1, "Admission alone logs the launch, not a hit.")
	if rows.size() != 1:
		return
	var launch := rows[0]
	assert_eq(launch.event, &"launch")
	assert_eq(launch.logical_tick, release.tick)
	assert_eq(launch.generation, scope[0])
	assert_eq(launch.attempt, scope[1])
	assert_eq(launch.actor_id, scope[3])
	assert_eq(launch.target_id, foe.actor().actor_id)
	assert_eq(launch.origin_family, &"wand")
	assert_eq(launch.equipped_family, "wand")
	assert_eq(launch.release_distance, 300.0)
	assert_eq(launch.estimated_straight_arrival_tick, release.tick + 60)
	assert_eq(launch.scheduled_expiry_tick, release.tick + 61)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "Equip_item_1")
	_step_to_live_outcome(game, settled, 2)
	if settled.size() != 2:
		return
	assert_true(settled[1].accepted)
	assert_lt(settled[1].tick, launch.estimated_straight_arrival_tick)
	assert_eq(runtime.weapon_family(), &"sword")
	var hit := _wait_wand_event(game, SimEvent.ATTACK_HIT, release.action_sequence)
	assert_not_null(hit)
	if hit == null:
		return
	rows = _projectile_log_rows(main, 0, release.action_sequence)
	assert_eq(rows.size(), 2, "One old release and one true impact.")
	if rows.size() != 2:
		return
	var impact := rows[1]
	assert_eq(impact.event, &"impact")
	assert_eq(impact.logical_tick, hit.tick)
	assert_eq(impact.logical_tick, launch.estimated_straight_arrival_tick - 1)
	assert_eq(impact.release_tick, launch.logical_tick)
	assert_eq(impact.origin_family, &"wand")
	assert_eq(impact.equipped_family, "sword")
	assert_eq(impact.applied_damage, hit.applied_damage)
	assert_eq(impact.killed, hit.killed)
	assert_eq([game.session.generation(), game.session.attempt_id(), game.director.run.wave, game.director.player.actor_id], scope)
	assert_true(game.return_to_menu().accepted)
	assert_eq(_projectile_log_rows(main, 0, release.action_sequence).size(), 2)


func test_w1_projectile_log_distinguishes_miss_expiry_fizzle_and_scope_clear() -> void:
	if not _prepare_default_test():
		return
	var main := _open_projectile_log_scene()
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.equip("item_2", runtime.revision()).accepted)
	for mode: StringName in [&"fizzle", &"miss", &"expired", &"clear"]:
		assert_true(game.start_run(runtime.revision()).accepted)
		game.clock().set_process(false)
		game.clock().process_window_frame(0.0, false)
		var foe := _live_wave_body(game, 300.0)
		assert_not_null(foe)
		if foe == null:
			return
		var host := game.session.host()
		if mode == &"expired":
			var slow: Array[TypedStatContribution] = [
				TypedStatContribution.create(&"playtest_slow_fixture", StatRegistry.PROJECTILE_SPEED, StatRegistry.FLAT, -5000)]
			assert_true(host.actor_state(game.director.player).change_stat_inputs_v101(1, slow).accepted)
		var initial_hp := foe.state.hp()
		var first := main.projectile_log.size()
		if mode == &"fizzle":
			var cast := _wait_wand_event(game, SimEvent.ACTION_STARTED)
			assert_not_null(cast)
			if cast == null:
				return
			foe.position.x += 12.0
			var fizzle := _wait_wand_event(game, SimEvent.ACTION_MISSED, cast.action_sequence)
			assert_not_null(fizzle)
			if fizzle != null:
				assert_eq(fizzle.miss_reason, IntentRejection.OUT_OF_REACH)
			assert_true(_projectile_log_rows(main, first, cast.action_sequence).is_empty(), "No flight was admitted on a pre-release fizzle.")
			assert_true(game.return_to_menu().accepted)
			continue
		var release := _wait_wand_event(game, SimEvent.PROJECTILE_RELEASED)
		assert_not_null(release)
		if release == null:
			return
		if mode == &"clear":
			assert_true(game.return_to_menu().accepted)
			assert_eq(_projectile_log_rows(main, first, release.action_sequence).size(), 1)
			var end: Dictionary = main.projectile_log.back()
			assert_eq(end.event, &"clear")
			assert_eq(end.reason, &"return_to_menu")
			assert_eq(end.unresolved_sequences, [release.action_sequence])
			assert_false(end.has("logical_tick"), "A clear has no simulated terminal tick.")
			continue
		if mode == &"miss":
			assert_true(host.remove_actor(foe.actor()), "The old target was retired after the physical launch.")
		var terminal := _wait_wand_event(game, SimEvent.ACTION_MISSED, release.action_sequence)
		assert_not_null(terminal)
		if terminal == null:
			return
		var rows := _projectile_log_rows(main, first, release.action_sequence)
		assert_eq(rows.size(), 2)
		if rows.size() == 2:
			assert_eq(rows[0].event, &"launch")
			assert_eq(rows[1].event, mode)
			assert_eq(rows[1].logical_tick, terminal.tick)
			assert_eq(rows[1].reason, terminal.miss_reason)
			assert_false(rows[1].has("applied_damage"))
			assert_eq(terminal.tick, rows[0].scheduled_expiry_tick if mode == &"expired" else release.tick + 1)
		assert_eq(terminal.miss_reason, ActionDelivery.FLIGHT_EXPIRED if mode == &"expired" else IntentRejection.TARGET_MISSING)
		assert_eq(foe.state.hp(), initial_hp)
		assert_true(game.return_to_menu().accepted)


func test_w1_projectile_trace_preserves_final_batch_before_defeat_clear_and_ignores_replay() -> void:
	var rows: Array[Dictionary] = []
	var trace := preload("res://game/presentation/telemetry/playtest_projectile_trace.gd").new(rows.append)
	var model := {"v101": true, "app_state": "RUNNING", "generation": 1, "attempt_id": 2,
		"player": {"actor_id": 1}, "weapon_family": "wand"}
	trace.observe_model(model)
	var common := {"typed": true, "generation": 1, "attempt_id": 2, "actor_id": 1, "target_id": 3,
		"action_def_id": &"w1_wand_normal", "origin_family_id": &"wand", "delivery_kind": ActionDef.PROJECTILE}
	var first := common.merged({"type": SimEvent.PROJECTILE_RELEASED, "tick": 12, "release_tick": 12, "action_instance_id": 7,
		"trajectory": {"origin": Vector2.ZERO, "endpoint": Vector2(300, 0), "arrival_tick": 72, "expiry_tick": 73}})
	var other := first.merged({"tick": 42, "release_tick": 42, "action_instance_id": 9,
		"trajectory": {"origin": Vector2.ZERO, "endpoint": Vector2(300, 0), "arrival_tick": 102, "expiry_tick": 103}}, true)
	trace.observe_events([first, first])
	trace.observe_events([first])
	trace.observe_events([other])
	assert_eq(rows.size(), 2)
	trace.observe_model(model.merged({"app_state": "FAILED", "player": {}, "weapon_family": "sword"}, true))
	assert_eq(rows.size(), 2, "FAILED comes before final authoritative projection; don't clear yet.")
	var impact := common.merged({"type": SimEvent.ATTACK_HIT, "tick": 72, "release_tick": 12, "action_instance_id": 7,
		"applied_damage": 40, "killed": true})
	trace.observe_events([impact, impact])
	trace.observe_events([impact])
	assert_eq(rows.size(), 4)
	assert_eq(rows[2].event, &"impact")
	assert_eq(rows[2].equipped_family, "sword")
	assert_eq(rows[3].event, &"clear")
	assert_eq(rows[3].reason, &"run_failed")
	assert_eq(rows[3].unresolved_sequences, [9])


func test_live_pack_pointer_full_pack_uses_weapon_row_and_keeps_other_slots_locked() -> void:
	if not _prepare_default_test():
		return
	var store := _store(DEFAULT_V2)
	var seed := V101ProfileBootstrap.initialize(store, 288, V101W1BattleContent.item_catalog())
	assert_true(seed.has_profile())
	if not seed.has_profile():
		return
	var filled := seed.snapshot.duplicate_data()
	filled.characters.char_1.equipment = {"weapon": "item_1"}
	filled.characters.char_1.inventory = ["item_2"]
	for i: int in range(3, V101ProfileItems.PACK_CAPACITY + 2):
		var id := "item_%d" % i
		var item: Dictionary = filled.item_instances.item_1.duplicate(true)
		item.instance_id = id
		filled.item_instances[id] = item
		filled.characters.char_1.inventory.append(id)
	filled.next_item_counter = V101ProfileItems.PACK_CAPACITY + 2
	assert_true(store.save_snapshot(SaveSnapshot.create(filled)).succeeded())
	var viewport := _live_pack_viewport(Vector2i(1280, 720))
	var main := _open_default(viewport)
	assert_eq(viewport.size, Vector2i(1280, 720))
	assert_eq(main.get_viewport_rect().size, Vector2(1920, 1080))
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_true(game.start_run(runtime.revision()).accepted)
	game.clock().set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_click(main, "CombatInventory")
	assert_eq(runtime.inventory_ids().size(), 30)
	var cap := main.find_child("CapacityChip", true, false)
	assert_eq((cap.get_child(0) as Label).text, "30 / 30")
	var wand := _button(main, "Equip_item_2")
	assert_false(wand.disabled, "Full Pack still swaps its occupied Weapon at the actual viewport pointer.")
	assert_true(_button(main, "Unequip_weapon").disabled)
	if wand.disabled:
		return
	var outcomes := _watch_live_swaps(game)
	await _mouse_click(main, "Equip_item_2")
	_step_to_live_outcome(game, outcomes)
	if outcomes.is_empty():
		return
	assert_true(outcomes[0].accepted)
	assert_eq(runtime.inventory_ids().size(), 30)
	assert_eq(runtime.inventory_ids()[0], &"item_1")
	assert_eq(runtime.weapon_family(), &"wand")
	assert_eq(runtime.snapshot().item_instances, filled.item_instances)
	# Non-weapon condition from a detached view only. The actual W1 pilot
	# has no chest item; it must not leak the live permission to that row.
	var other_model := game.get_read_model()
	other_model["inventory"] = [{"item_instance_id": "not_weapon", "template_id": "fixture_chest",
		"slot_id": "chest", "weapon_family": "wand"}]
	var screen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
	var composition: Dictionary = main.call("_screen_actions")
	var separate: Dictionary = screen.build(other_model, true, -1, main.get("_widgets"), composition)
	var panel: Control = separate["panel"]
	var armor := panel.find_child("Equip_not_weapon", true, false) as Button
	assert_not_null(armor)
	assert_true(armor.disabled)
	panel.free()
