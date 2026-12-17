extends GutTest
## Positive, ordinary PvE only: use the existing reward entry, real Wave 1
## SpawnService and scheduled Wand/Sword damage. No constructed event/callback
## payload, reward producer override, or Mastery credit path.

const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const OWNER = V101W2PlaytestPolicy.SAVE_DIRECTORY
const V1 = "user://saves/"
const FIRST_SPAWN: StringName = &"w1c0s0"
const RESERVE_START: int = 125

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


func _mount(args: PackedStringArray) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(ArgsMain)
	main.set("user_args", args)
	_view.add_child(main)
	return main


func _click(main: Control, name: String) -> void:
	var button := main.find_child(name, true, false) as Button
	assert_not_null(button, name)
	if button == null:
		return
	assert_false(button.disabled, name)
	var parent := button.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(button)
		await get_tree().process_frame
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


func _dispose_main(main: Control) -> void:
	main.set("_quit_checkpointed", true)
	main.queue_free()
	await get_tree().process_frame


func _equip_in_menu(main: Control, id: int) -> void:
	await _click(main, "MenuInventory")
	await _click(main, "Equip_item_%d" % id)


func _start(main: Control, game: MvpGame) -> void:
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)


func _seed_capped_wand() -> bool:
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(runtime)
	if runtime == null:
		return false
	await _equip_in_menu(main, 3)
	assert_eq(runtime.weapon_family(), &"wand")
	if runtime.weapon_family() != &"wand":
		return false
	var detached := runtime.snapshot()
	var hero: Dictionary = detached.characters.char_1
	hero.run_seed = 2
	hero.level = AttributeAllocation.BASE_CAP
	hero.exp = 0
	hero.exp_reserve = RESERVE_START
	hero.earned_attribute_points = AttributeAllocation.earned_for(hero.level, &"base")
	hero.unspent_attribute_points = hero.earned_attribute_points
	var written := runtime.bound_store().save_snapshot(SaveSnapshot.create(detached))
	assert_true(written.succeeded(), written.diagnostics.summary())
	await _dispose_main(main)
	return written.succeeded()


func test_real_airborne_wand_kill_after_sword_swap_keeps_landed_origin_for_capped_xp() -> void:
	if not _guard() or not await _seed_capped_wand():
		return
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return
	await _start(main, game)
	var foe := _scheduled_foe(game)
	if foe == null:
		return
	var host := game.session.host()
	var player := game.director.player
	var observations: Array[Dictionary] = []
	var checked_end: Array[bool] = [false]
	var terminal_result: Array[StepResult] = []
	game.session.phase5_pre_spawn.connect(func(real_step: StepResult) -> void:
		for death: SimEvent in real_step.events:
			if death.type != SimEvent.ACTOR_DIED or not death.actor.equals(foe):
				continue
			var proof := game.session.w2_lethal_origin_for_step(real_step, player, foe)
			assert_not_null(proof, "The same-step typed Wand contact and actual victim retirement must pair.")
			assert_null(game.session.w2_lethal_origin_for_step(real_step, player, player))
			assert_null(host.actor_state(foe), "Proof cannot rely on a retained live victim.")
			if proof == null:
				return
			var values := proof.values()
			observations.append(values.duplicate())
			terminal_result.append(real_step)
			values.family_id = &"sword"
			assert_eq(game.session.w2_lethal_origin_for_step(real_step, player, foe).family_id(), &"wand",
				"Readers own detached values, not host or phase state.")
			assert_eq(values.death_event_id, death.event_id)
	)
	game.session.stepped.connect(func(real_step: StepResult) -> void:
		if not terminal_result.is_empty() and terminal_result[0] == real_step:
			checked_end[0] = true
			assert_null(game.session.w2_lethal_origin_for_step(real_step, player, foe),
				"The post-spawn subscriber is outside the entitled read window.")
	)
	assert_eq(runtime.weapon_family(), &"wand")
	_target_near(game, foe, 255.0)
	var release: SimEvent
	for ignored: int in 70:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(player)
					and event.other_actor.equals(foe) and event.origin_family_id == &"wand"):
				release = event
		if release != null:
			break
	assert_not_null(release)
	if release == null:
		return
	assert_true(observations.is_empty(), "An admitted flight is not a death receipt.")
	await _click(main, "CombatInventory")
	await _click(main, "Equip_item_1")
	for ignored: int in 40:
		if runtime.weapon_family() == &"sword":
			break
		game.step()
	assert_eq(runtime.weapon_family(), &"sword")
	assert_true(game.director.player.equals(player), "Normal live swap keeps the existing body.")
	assert_true(observations.is_empty(), "The actual weapon swap must commit while the Wand shot is in flight.")
	if bool(main.get("_inventory_open")):
		await _click(main, "CombatInventory")
	var live_hit: SimEvent
	for ignored: int in 110:
		if not observations.is_empty():
			break
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(foe) and event.killed:
				live_hit = event
	assert_not_null(live_hit)
	assert_eq(observations.size(), 1)
	if live_hit == null or observations.size() != 1:
		return
	var row: Dictionary = observations[0]
	assert_true(checked_end[0])
	assert_eq(row.family_id, &"wand")
	assert_eq(row.action_id, &"w1_wand_normal")
	assert_eq(row.action_category, ActionDef.NORMAL)
	assert_eq(row.action_sequence, release.action_sequence)
	assert_eq(row.action_sequence, live_hit.action_sequence)
	assert_eq(row.release_tick, release.tick)
	assert_gt(row.tick, row.release_tick)
	assert_eq(row.hit_event_id, live_hit.event_id)
	assert_eq(row.player_actor_id, player.actor_id)
	assert_eq(row.victim_actor_id, foe.actor_id)
	assert_ne(row.victim_actor_id, row.player_actor_id)
	assert_eq(row.spawn_id, FIRST_SPAWN)
	assert_eq(row.generation, game.session.generation())
	assert_eq(row.attempt_id, game.session.attempt_id())
	assert_eq(row.character_id, runtime.selected_id())
	assert_null(game.session.w2_lethal_origin_for_step(terminal_result[0], player, foe))
	assert_eq(runtime.selected_row().exp_reserve, RESERVE_START + 100, "The existing award stays reserve-bound at Base cap.")
	assert_eq(runtime.selected_row().mastery_by_family, {}, "Provenance does not award Mastery in this topic.")
	assert_eq(runtime.weapon_family(), &"sword")
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_null(game.session.w2_lethal_origin_for_step(terminal_result[0], player, foe), "Return retires the attempt.")
	var before := _hashes()
	await _dispose_main(main)
	var cold := _mount_editor_playtest()
	await get_tree().process_frame
	var reopened: V101ProfileRuntime = cold.get("v101_profile_runtime")
	assert_eq(reopened.selected_row().exp_reserve, RESERVE_START + 100)
	assert_eq(reopened.selected_row().mastery_by_family, {})
	assert_eq(_hashes(), before)


func test_real_w1_sword_kill_produces_no_w2_provenance() -> void:
	if not _guard():
		return
	var main := _mount(PackedStringArray())
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	assert_not_null(game)
	if game == null:
		return
	await _equip_in_menu(main, 1)
	await _start(main, game)
	var foe := _scheduled_foe(game)
	if foe == null:
		return
	var matched: Array[bool] = [false]
	var player := game.director.player
	game.session.phase5_pre_spawn.connect(func(real_step: StepResult) -> void:
		for real_event: SimEvent in real_step.events:
			if real_event.type == SimEvent.ACTOR_DIED and real_event.actor.equals(foe):
				assert_null(game.session.w2_lethal_origin_for_step(real_step, player, foe))
				matched[0] = true
	)
	_target_near(game, foe, 24.0)
	for ignored: int in 100:
		if matched[0]:
			break
		game.step()
	assert_true(matched[0], "Observed an ordinary actual W1 death in phase 5.")
	assert_eq(_hashes(), ["", ""])
