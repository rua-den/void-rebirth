extends GutTest
## Shared setup and helpers of the real-entry scripts; it holds no test case itself.
const V2Shape = preload("res://tests/integration/V101_LOOP_SAVE/v2_shape.gd")

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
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


func _pin_pack_cell(main: Control, cell_name: String) -> void:
	var cell := _button(main, cell_name)
	if cell == null:
		return
	var item_id := String(cell.get_meta("item_id", ""))
	assert_false(item_id.is_empty(), cell_name)
	var popup := main.get("_pack_popup") as Control
	var pinned := String(PackPopup.focus_anchor(popup).get("pinned_id", ""))
	if pinned == item_id:
		return
	if not pinned.is_empty():
		await _push_escape(main) # A pinned card can overlap the intended cell.
		assert_eq(main.get("_pack_popup"), popup)
		assert_eq(PackPopup.focus_anchor(popup).get("pinned_id"), "")
	await _mouse_click_step(main, cell_name)
	assert_eq(PackPopup.focus_anchor(popup).get("pinned_id"), item_id)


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


func _force_return_scene_defeat(game: MvpGame) -> void:
	var actor := game.director.player
	var hp := game.session.host().actor_state(actor)
	var hit := DamageRequest.create_v101(actor, actor, StatBlock.create(
		1, hp.hp() + hp.final_stats().physical_def, 0), DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(hp.apply_damage(hit).killed)
	assert_not_null(game.step())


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


func _bind_autosave_wall(game: MvpGame, wall: Array[int]) -> void:
	# Without the new driver the predecessor still reaches the behavioral red assertions.
	if game.get_property_list().any(func(property: Dictionary) -> bool:
		return property.name == "_v101_autosave_time_source"):
		game.set("_v101_autosave_time_source", func() -> int: return wall[0])


func _auto_frame(game: MvpGame, wall: Array[int], now_msec: int, delta: float = 0.0) -> void:
	wall[0] = now_msec
	game.clock().process_window_frame(delta, false)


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


func _store_for_test_catalog(catalog: Dictionary) -> ProfileSaveStore:
	return ProfileSaveStore.create_v101(catalog, ValidationResult.new(), DEFAULT_V2)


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
