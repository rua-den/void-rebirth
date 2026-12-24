extends GutTest
## Positive, ordinary PvE only: use the existing reward entry, real Wave 1
## SpawnService and scheduled Wand/Sword damage. No constructed event/callback
## payload, modified actor data, or reward producer override.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const W1SceneFixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const OWNER = V101W2PlaytestPolicy.SAVE_DIRECTORY
const V1 = "user://saves/"
const FIRST_SPAWN: StringName = &"w1c0s0"
const RESERVE_START: int = 125
# The W1 scene matrix already exercises real Sword kills with this seed.
const W1_ORIGIN_FIXTURE_SEED: int = 123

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


func _mount_w1_fixture() -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(W1SceneFixture)
	var diag := ValidationResult.new()
	var runtime := W1SceneFixture.make_w1(diag)
	assert_not_null(runtime, diag.summary())
	assert_true(main.call("inject_fixture", null, runtime), "Use only the isolated W1 fixture.")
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
	for ignored: int in 40:
		if not game.session.is_running():
			break
		var ref := game.session.spawner().actor_for(FIRST_SPAWN)
		if not ref.is_none():
			var metadata := game.director.reward_metadata(ref)
			assert_eq(metadata.get("profile_id"), &"grunt")
			assert_eq(metadata.get("scale_wave"), 1)
			return ref
		game.step()
	fail_test("No real first scheduled ordinary foe with its authoritative wave metadata.")
	return null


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


func _seed_pre_activation(level: int, banks: Dictionary, item: StringName, reserve: int = 0) -> bool:
	# The prior reward composer has no mastery toggle. Use the same existing
	# trusted writer to make a disposable compatible near-threshold checkpoint.
	# No launch of the actual test injects a runtime, actor, action or consumer.
	var diag := ValidationResult.new()
	var old := V101W2RewardComposer.create_approved(diag)
	if old == null:
		fail_test(diag.summary())
		return false
	var opened := old.initialize(2)
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	if not opened.has_profile():
		return false
	assert_eq(old.bound_store().save_directory, W2)
	var equipped := old.menu_loadout(&"equip", item, old.revision(), true, diag)
	assert_true(equipped, diag.summary())
	if not equipped:
		return false
	var detached := old.snapshot()
	var hero: Dictionary = detached.characters.char_1
	hero.run_seed = 2
	hero.level = level
	hero.exp = 0
	hero.exp_reserve = reserve
	hero.mastery_by_family = banks.duplicate()
	hero.earned_attribute_points = AttributeAllocation.earned_for(hero.level, &"base")
	hero.unspent_attribute_points = hero.earned_attribute_points
	var written := old.bound_store().save_snapshot(SaveSnapshot.create(detached))
	assert_true(written.succeeded(), written.diagnostics.summary())
	return written.succeeded()


func _mastery_stamp(body: ActorCombatState) -> W2MasteryCombatStamp:
	var value := body.mastery_combat_stamp()
	assert_not_null(value)
	return value


func test_real_airborne_wand_kill_after_sword_swap_keeps_landed_origin_for_capped_xp() -> void:
	var before_bank := {"sword": 17, "wand": V101WeaponMasteryRules.threshold_x100(5) - 100}
	var after_bank := {"sword": 17, "wand": V101WeaponMasteryRules.threshold_x100(5)}
	if not _guard() or not _seed_pre_activation(AttributeAllocation.BASE_CAP, before_bank, &"item_3", RESERVE_START):
		return
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return
	var footer := main.find_child("W2PlaytestNotice", true, false) as Label
	assert_not_null(footer)
	if footer != null:
		assert_eq(footer.text, "W2 REWARD PLAYTEST · MASTERY ON")
		assert_string_contains(footer.tooltip_text, "Rank I plays Areas 01-03")
	assert_eq(runtime.selected_row().mastery_by_family, before_bank)
	await _start(main, game)
	var host := game.session.host()
	var player := game.director.player
	var body := host.actor_state(player)
	assert_eq(_mastery_stamp(body).effective_level(), 4)
	assert_eq(runtime.weapon_family(), &"wand")
	# The closest naturally approached actor can be a later spawn ID. Follow
	# the first actually launched Wand projectile, not schedule numbering.
	var release: SimEvent
	for ignored: int in 560:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.type == SimEvent.PROJECTILE_RELEASED and event.actor.equals(player)
					and event.origin_family_id == &"wand"):
				release = event
		if release != null:
			break
	assert_not_null(release)
	if release == null:
		return
	var foe := release.other_actor
	var meta := game.director.reward_metadata(foe)
	var victim_spawn := StringName(meta.get("spawn_id", ""))
	assert_ne(victim_spawn, &"")
	assert_eq(meta.get("profile_id"), &"grunt")
	assert_true(runtime.selected_row().reward_claim_ids.is_empty(), "An admitted flight is not a death receipt.")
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
			var copied_step := StepResult.new()
			copied_step.ran = true
			copied_step.tick = real_step.tick
			copied_step.generation = real_step.generation
			copied_step.attempt_id = real_step.attempt_id
			copied_step.character_id = real_step.character_id
			copied_step.events = real_step.events.duplicate()
			assert_null(game.session.w2_lethal_origin_for_step(copied_step, player, foe),
				"A copied positive Wand step cannot claim the private host witness.")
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
	await _click(main, "CombatInventory")
	await _click(main, "Equip_item_1")
	for ignored: int in 40:
		if runtime.weapon_family() == &"sword":
			break
		game.step()
	assert_eq(runtime.weapon_family(), &"sword")
	assert_true(game.director.player.equals(player), "Normal live swap keeps the existing body.")
	assert_true(observations.is_empty(), "The actual weapon swap must commit while the Wand shot is in flight.")
	assert_eq(runtime.selected_row().mastery_by_family, before_bank)
	assert_eq(_mastery_stamp(body).family_id(), &"sword")
	assert_eq(_mastery_stamp(body).effective_level(), 0, "Sword cannot borrow Wand's earned passive.")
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
	assert_eq(row.spawn_id, victim_spawn)
	assert_eq(row.generation, game.session.generation())
	assert_eq(row.attempt_id, game.session.attempt_id())
	assert_eq(row.character_id, runtime.selected_id())
	assert_null(game.session.w2_lethal_origin_for_step(terminal_result[0], player, foe))
	assert_eq(runtime.selected_row().exp_reserve, RESERVE_START + 100, "The existing award stays reserve-bound at Base cap.")
	assert_eq(runtime.selected_row().mastery_by_family, after_bank)
	assert_eq(runtime.selected_row().reward_claim_ids, ["char_1|1|%s" % victim_spawn])
	assert_eq(_mastery_stamp(body).family_id(), &"sword")
	assert_eq(_mastery_stamp(body).effective_level(), 0)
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
	assert_eq(reopened.selected_row().mastery_by_family, after_bank)
	assert_eq(_hashes(), before)


func test_real_w1_sword_kill_produces_no_w2_provenance() -> void:
	if not _guard():
		return
	# Stage only the disposable W1 profile via the unchanged production writer.
	var diag := ValidationResult.new()
	var catalog := V101W1BattleContent.item_catalog()
	var store := ProfileSaveStore.create_v101(catalog, diag)
	assert_not_null(store, diag.summary())
	if store == null:
		return
	var staged := V101ProfileBootstrap.initialize(store, W1_ORIGIN_FIXTURE_SEED, catalog)
	assert_eq(staged.status, SaveLoadResult.STATUS_NEW_PROFILE, staged.diagnostics.summary())
	if staged.status != SaveLoadResult.STATUS_NEW_PROFILE or not staged.has_profile():
		return
	var main := _mount_w1_fixture()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	assert_not_null(runtime)
	if game == null or runtime == null:
		return
	assert_false(runtime.uses_w2_playtest(), "This explicit W1 fixture must not use W2.")
	assert_eq(int(runtime.selected_row().get("run_seed", -1)), W1_ORIGIN_FIXTURE_SEED)
	await _equip_in_menu(main, 1)
	assert_eq(runtime.weapon_family(), &"sword")
	await _start(main, game)
	var foe := _scheduled_foe(game)
	if foe == null:
		return
	var matched: Array[bool] = [false]
	var deaths: Array[String] = []
	var player := game.director.player
	var generation := game.session.generation()
	var attempt := game.session.attempt_id()
	game.session.phase5_pre_spawn.connect(func(real_step: StepResult) -> void:
		for real_event: SimEvent in real_step.events:
			if real_event.type != SimEvent.ACTOR_DIED:
				continue
			var spawn_id := game.session.spawner().spawn_id_of(real_event.actor)
			deaths.append("%s/%d@%d" % [spawn_id, real_event.actor.actor_id, real_step.tick])
			if not real_event.actor.equals(foe):
				continue
			assert_true(real_step.events.any(func(hit: SimEvent) -> bool:
				return (hit.type == SimEvent.ATTACK_HIT and hit.killed and hit.actor.equals(player)
					and hit.other_actor.equals(foe) and hit.origin_family_id == &"sword")),
				"First scheduled foe died to a genuine W1 Sword hit.")
			assert_null(game.session.w2_lethal_origin_for_step(real_step, player, foe))
			matched[0] = true
	)
	var last_tick := game.snapshot().tick
	for ignored: int in 560:
		if matched[0]:
			break
		var step := game.step()
		if step == null:
			break
		last_tick = step.tick
	assert_true(matched[0], ("Expected real W1 death in phase 5: seed=%d spawn=%s actor=%d " +
		"generation=%d attempt=%d last_tick=%d app_state=%d session_running=%s observed_deaths=%s") % [
		W1_ORIGIN_FIXTURE_SEED, FIRST_SPAWN, foe.actor_id, generation, attempt, last_tick,
		game.app_state, game.session.is_running(), str(deaths)])
	assert_eq(_hashes(), ["", ""])


func test_environmental_or_reconstituted_death_cannot_mint_w2_origin() -> void:
	if not _guard() or not _seed_pre_activation(1, {"sword": 0}, &"item_1"):
		return
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	assert_not_null(runtime)
	if game == null or runtime == null:
		return
	await _start(main, game)
	var foe := _scheduled_foe(game)
	if foe == null:
		return
	var hero := game.director.player
	var host := game.session.host()
	var body := host.actor_state(foe)
	assert_not_null(body)
	if body == null:
		return
	var receipts: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.get("type") == "enemy_reward":
			receipts.append(event.duplicate(true))
	)
	var observed_deaths: Array[int] = [0]
	game.session.phase5_pre_spawn.connect(func(packet: StepResult) -> void:
		if packet.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTOR_DIED and event.actor.equals(foe)):
			observed_deaths[0] += 1
			assert_null(game.session.w2_lethal_origin_for_step(packet, hero, foe))
	)
	var lethal := DamageRequest.create_v101(foe, foe,
		StatBlock.create(1, body.hp() + body.final_stats().physical_def, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(body.apply_damage(lethal).killed)
	var resolved := game.step()
	assert_not_null(resolved)
	assert_eq(receipts.size(), 1, "The ordinary reward remains independent of mastery provenance.")
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 0})
	assert_eq(observed_deaths[0], 1, "The environmental fixture observed one real victim retirement.")
	await _dispose_main(main)


func _check_held_sword_threshold(level: int) -> void:
	var threshold := V101WeaponMasteryRules.threshold_x100(level)
	if not _guard() or not _seed_pre_activation(level, {"sword": threshold - 100}, &"item_1"):
		return
	var main := _mount_editor_playtest()
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return
	await _start(main, game)
	var host := game.session.host()
	var hero := game.director.player
	var actor := host.actor_state(hero)
	var actions := V101W2PlaytestPolicy.actions_for_family(&"sword", ValidationResult.new())
	var before := _mastery_stamp(actor)
	assert_eq(before.effective_level(), level - 1)
	assert_false(before.qualifies_for(actions[0]))
	if level == 5:
		assert_eq(actor.final_stats().physical_atk, 129)  # P0-WP01 +4 Base growth at Lv.5 (was 125)
		assert_eq(actor.final_stats().magic_atk, 84)  # was 80
	var lethal: SimEvent
	for ignored: int in 560:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.type == SimEvent.ATTACK_HIT and event.killed and event.actor.equals(hero)
					and event.origin_family_id == &"sword"):
				var victim := game.director.reward_metadata(event.other_actor)
				if victim.get("profile_id") != &"grunt":
					continue
				lethal = event
		if lethal != null:
			break
	assert_not_null(lethal, "A genuine auto-battle hit on the ordinary scheduled first enemy.")
	if lethal == null:
		return
	var earned := runtime.selected_row()
	assert_eq(host.actor_state(hero), actor, "Credit updates the same equipped actor, not a replacement.")
	assert_eq(actor.level(), level)
	assert_eq(_mastery_stamp(actor).effective_level(), level)
	assert_eq(earned.mastery_by_family, {"sword": threshold})
	assert_eq(earned.exp, 100)
	var actual_spawn := game.session.spawner().spawn_id_of(lethal.other_actor)
	assert_ne(actual_spawn, &"")
	assert_eq(earned.reward_claim_ids, ["char_1|1|%s" % actual_spawn])
	# P0-WP01: Base growth (+1/level) then +10% mastery: Lv.5 141/92, Lv.8 145/95 (was 137/88 for both).
	assert_eq(actor.final_stats().physical_atk, 141 if level == 5 else 145)
	assert_eq(actor.final_stats().magic_atk, 92 if level == 5 else 95)
	assert_eq(_mastery_stamp(actor).qualifies_for(actions[0]), level == 8)
	assert_false(_mastery_stamp(actor).qualifies_for(actions[1]), "The weapon active never receives normal splash.")
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	var exact := runtime.snapshot()
	var written := _hashes()
	await _dispose_main(main)
	var reopened := _mount_editor_playtest()
	await get_tree().process_frame
	var cold: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(cold)
	if cold != null:
		assert_eq(cold.snapshot(), exact)
		assert_eq(_hashes(), written)


func test_literal_playtest_level_five_mastery_earns_dual_attack_on_the_same_character() -> void:
	await _check_held_sword_threshold(5)


func test_literal_playtest_level_eight_mastery_earns_normal_splash_only_on_the_same_character() -> void:
	await _check_held_sword_threshold(8)
