extends GutTest
## Real menu/arena controls on a disposable root with explicit historical
## fixture composition. Product routing is covered separately.

const PackPopupPlan := preload("res://tests/support/pack_popup_plan.gd")
const MAIN = preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const V1 = "user://saves/"
const W1 = ProfileSaveStore.V101_DIRECTORY
const W2 = V101W2PlaytestPolicy.SAVE_DIRECTORY
var _owned: bool = false
var _fixture_view: SubViewport


func _fixture_policy() -> V101W2PlaytestPolicy:
	var rows: Array[V101W2PlaytestPolicy.StarterRow] = []
	var diag := ValidationResult.new()
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var stat := StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK
		var value := 20
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(family, [&"bronze"],
			[ItemRollRule.create(&"bronze", &"", stat, StatRegistry.FLAT, value, value)], [], diag)
		rows.append(V101W2PlaytestPolicy.StarterRow.create(
			template, [ItemRolledValue.create(&"", stat, StatRegistry.FLAT, value)]))
	var policy := V101W2PlaytestPolicy.create(rows, diag)
	assert_not_null(policy, diag.summary())
	return policy


func _safe_and_empty() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var suffix := name.trim_prefix("void-rebirth-test-")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().replace("\\", "/").trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().replace("\\", "/").trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and suffix.length() == 12 \
		and suffix.is_valid_hex_number() and expected.is_absolute_path() \
		and actual == expected and actual.get_file() == name
	assert_true(safe, "Refuse before any profile I/O unless the isolated bootstrap user dir is explicitly matched.")
	if not safe:
		return false
	for directory: String in [V1, W1, W2]:
		var clean := not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty()
		assert_true(clean, "Refusing existing saves: " + directory)
		if not clean:
			return false
	_owned = true
	var encoded := ProfileSaveCodec.encode(SaveSnapshot.create(ProfileSaveCodec.new_profile()))
	if DirAccess.make_dir_recursive_absolute(V1) != OK:
		return false
	for part: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var handle := FileAccess.open(V1 + part, FileAccess.WRITE)
		assert_not_null(handle)
		if handle == null:
			return false
		handle.store_string(encoded)
		handle.close()
	return true


func after_each() -> void:
	if is_instance_valid(_fixture_view):
		_fixture_view.free()
	_fixture_view = null
	if not _owned:
		return
	for directory: String in [W2, W1, V1]:
		for part: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
			if FileAccess.file_exists(directory + part):
				DirAccess.remove_absolute(directory + part)
	_owned = false


func _hashes(directory: String) -> Array[String]:
	var result: Array[String] = []
	for part: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var path := directory + part
		result.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "")
	return result


func _mount(view: SubViewport, opt_in: bool, policy: V101W2PlaytestPolicy = null) -> Control:
	var main := MAIN.instantiate() as Control
	main.set_script(Fixture)
	# Deliberately leave the adapter unbound when testing missing composition.
	if not opt_in or policy != null:
		var diag := ValidationResult.new()
		var runtime := Fixture.make_legacy_w2(null, diag, policy) if opt_in else Fixture.make_w1(diag)
		assert_not_null(runtime, diag.summary())
		assert_true(bool(main.call("inject_fixture", null, runtime)), diag.summary())
	view.add_child(main)
	return main


func _button(main: Control, node_name: String) -> Button:
	var button := main.find_child(node_name, true, false) as Button
	assert_not_null(button, "Missing actual Godot control: " + node_name)
	return button


## The typed Pack is a modal: item actions belong to the selected cell, and Close replaces the chest.
func _click(main: Control, node_name: String) -> void:
	for step: String in PackPopupPlan.click_plan(main, node_name):
		if step == "PackClose":
			await get_tree().process_frame  # A step may have just rebuilt the modal; let it lay out.
		await _click_step(main, step)


func _click_step(main: Control, node_name: String) -> void:
	var button := _button(main, node_name)
	if button == null:
		return
	assert_false(button.disabled, node_name + " should be visibly enabled")
	var point := button.get_global_rect().get_center()
	assert_true(main.get_viewport_rect().has_point(point), node_name + " is inside the actual viewport")
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	main.get_viewport().push_input(motion, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		main.get_viewport().push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame


func _still_foe(game: MvpGame) -> ActorRef:
	var host := game.session.host()
	# Advance the real director to admit wave one, but keep the real actor
	# source and do not replace its target acquisition or hit resolver.
	game.step()
	var combatants: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	for snap: CombatantSnapshot in host.snapshot().actors:
		if snap.team == Combatant.Team.ENEMY:
			var body: Combatant = combatants[snap.actor.actor.actor_id]
			body.position = Vector2(640, 470)
	var owner: Combatant = combatants[game.director.player.actor_id]
	var stats := StatBlock.create(100000, 1, 2)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	stats.move_speed = 1.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"playtest_oracle", &"w1", stats, StatBlock.new())
	spawn.team = Combatant.Team.ENEMY
	spawn.position = owner.position + Vector2(24, 0)
	spawn.definition_id = &"playtest_oracle"
	var normal := ActionDef.new()
	normal.action_id = &"playtest_oracle_normal"
	normal.origin_family_id = &"playtest_oracle"
	normal.cooldown_group = &"oracle_normal_lane"
	spawn.normal_action_id = normal.action_id
	spawn.action_definitions = [normal]
	var diag := ValidationResult.new()
	var foe := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ActorRef.none() if foe == null else foe


func _place_oracle_target(game: MvpGame, foe: ActorRef, distance: float) -> void:
	var combatants: Dictionary = game.session.host().get("_combatants")
	var owner: Combatant = combatants[game.director.player.actor_id]
	var target: Combatant = combatants[foe.actor_id]
	target.position = owner.position + Vector2(distance, 0)


func _event(game: MvpGame, wanted: StringName, kind: StringName, foe: ActorRef, budget: int = 300) -> SimEvent:
	for ignored: int in budget:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == kind and event.action_def_id == wanted and event.other_actor.equals(foe):
				return event
	assert_true(false, "Missing real " + String(kind) + " " + String(wanted))
	return null


func _settled(game: MvpGame, seen: Array[Dictionary], count: int) -> bool:
	for ignored: int in 300:
		if seen.size() >= count:
			break
		if game.step() == null:
			break
	assert_eq(seen.size(), count, "Exactly one actual boundary settlement per click")
	return seen.size() == count


func _assert_family(game: MvpGame, runtime: V101ProfileRuntime, family: StringName) -> Array[ActionDef]:
	var diag := ValidationResult.new()
	var loadout := runtime.playtest_binding(diag)
	assert_not_null(loadout, diag.summary())
	if loadout == null:
		return []
	var actor := game.session.host().actor_state(game.director.player)
	assert_not_null(actor)
	if actor == null:
		return []
	assert_eq(runtime.weapon_family(), family)
	assert_eq(actor.effective_primary_snapshot().family_id(), family)
	assert_eq(actor.final_stats().physical_atk, loadout.final_stats.physical_atk)
	assert_eq(actor.final_stats().magic_atk, loadout.final_stats.magic_atk)
	assert_eq(game.snapshot().find(game.director.player).attack_range, loadout.actions[0].range_units)
	assert_eq(game.get_read_model().w2_weapon_active.action_id, loadout.actions[1].action_id)
	return loadout.actions


func test_real_entry_fixture_uses_all_five_normals_and_active_buttons_and_recovers_failed_atomic_swaps_and_return() -> void:
	if not _safe_and_empty():
		return
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	add_child(view)
	_fixture_view = view
	var legacy := _hashes(V1)
	var ordinary := _mount(view, false)
	await get_tree().process_frame
	var w1: MvpGame = ordinary.get("_game")
	assert_not_null(w1)
	if w1 == null:
		return
	assert_eq(w1.profile_store.save_directory, W1)
	assert_false(bool(w1.get_read_model().get("w2_playtest", false)))
	await _click(ordinary, "MenuInventory")
	await _click(ordinary, "Equip_item_1")
	ordinary.queue_free()
	await get_tree().process_frame
	var baseline := _hashes(W1)  # The ordinary scene has finished its own quit checkpoint.
	assert_ne(baseline[0], "")

	var refused := _mount(view, true)
	await get_tree().process_frame
	assert_null(refused.get("_game"), "The same scene must fail closed without a trusted catalog.")
	assert_true(bool(refused.get("_startup_load_failed")))
	assert_eq(_hashes(W2), ["", ""])
	refused.queue_free()
	await get_tree().process_frame

	var policy := _fixture_policy()
	if policy == null:
		return
	var main := _mount(view, true, policy)
	await get_tree().process_frame
	var game: MvpGame = main.get("_game")
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	assert_not_null(game)
	if game == null or runtime == null:
		return
	assert_eq(game.profile_store.save_directory, W2)
	assert_true(runtime.is_ready())
	assert_eq(runtime.selected_row().inventory, ["item_1", "item_2", "item_3", "item_4", "item_5"])
	assert_eq(runtime.snapshot().next_item_counter, 6)
	assert_true(runtime.equipped_items().is_empty(), "No implied equip choice.")
	var notice := main.find_child("W2PlaytestNotice", true, false) as Label
	assert_not_null(notice)
	if notice != null:
		assert_eq(notice.text, "W2 PLAYTEST · NO LOOT / XP")
	assert_eq(game.get_read_model().w2_reward_mode, "unbound")
	for index: int in V101ItemTemplate.TRIAL_FAMILIES.size():
		var family: StringName = V101ItemTemplate.TRIAL_FAMILIES[index]
		var id := StringName("item_%d" % (index + 1))
		var instance := runtime.item(id)
		assert_not_null(instance)
		if instance == null:
			return
		assert_eq(instance.template_id(), V101W2TrialWeaponDefinitions.schema2_template_id(family))
		assert_eq(instance.quality_id(), &"bronze")
		assert_eq(instance.roll_schema_version(), V101ItemTemplate.ROLL_SCHEMA_V2)
		assert_true(instance.affixes().is_empty())
		assert_eq(instance.main_stats().size(), 1)
		assert_eq(instance.main_stats()[0].stat_id,
			StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK)
		assert_eq(instance.main_stats()[0].kind, StatRegistry.FLAT)
		assert_eq(instance.main_stats()[0].value, 20)
	await _click(main, "MenuInventory")
	await _click(main, "Equip_item_1")
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	if game.app_state != MvpGame.AppState.RUNNING:
		return
	var identity: Array[int] = [game.session.generation(), game.session.attempt_id(), game.director.player.actor_id]
	var foe := _still_foe(game)
	assert_false(foe.is_none())
	if foe.is_none():
		return
	var host := game.session.host()
	var body := host.actor_state(game.director.player)
	var seen: Array[Dictionary] = []
	game.action_completed.connect(func(_id: int, command: StringName, accepted: bool, reason: StringName) -> void:
		if command == &"live_weapon_swap":
			seen.append({"accepted": accepted, "reason": reason})
	)
	var settled_count := 0
	for index: int in V101ItemTemplate.TRIAL_FAMILIES.size():
		var family := V101ItemTemplate.TRIAL_FAMILIES[index]
		var defs := _assert_family(game, runtime, family)
		if defs.size() != 2:
			return
		assert_not_null(_event(game, defs[0].action_id, SimEvent.ATTACK_HIT, foe))
		if family == &"wand":
			_place_oracle_target(game, foe, 230.0)
		for ignored: int in 300:
			if bool(game.get_read_model().w2_weapon_active.get("ready", false)):
				break
			game.step()
		main.call("_refresh", game.get_read_model())
		await get_tree().process_frame
		var scope: Dictionary = game.get_read_model().w2_panel_scope
		var active_button := _button(main, "W2WeaponActive")
		if active_button == null:
			return
		assert_string_contains(active_button.tooltip_text, String(family).capitalize(), "The icon button names its weapon in the tooltip.")
		await _click(main, "W2WeaponActive")
		assert_eq(game.get_read_model().w2_weapon_active.remaining_ticks, 0)
		var start := _event(game, defs[1].action_id, SimEvent.ACTION_STARTED, foe)
		assert_not_null(start)
		if start == null:
			return
		assert_gt(game.get_read_model().w2_weapon_active.remaining_ticks, 0)
		var released: SimEvent
		if family == &"wand":
			released = _event(game, defs[1].action_id, SimEvent.PROJECTILE_RELEASED, foe)
			if released == null:
				return
		else:
			var expected_hits := 3 if family in [&"slingshot", &"dagger"] else 1
			for impact_index: int in expected_hits:
				var hit := _event(game, defs[1].action_id, SimEvent.ATTACK_HIT, foe)
				if hit != null:
					assert_eq(hit.impact_index, impact_index if expected_hits == 3 else -1)
					assert_eq(hit.origin_family_id, family)
		if index == 4:
			break

		await _click(main, "CombatInventory")
		var next := "Equip_item_%d" % (index + 2)
		if index == 0:
			var before := _hashes(W2)
			var before_level := body.level()
			var before_hp := body.hp()
			var before_snapshot := runtime.snapshot()
			game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
			await _click(main, next)
			settled_count += 1
			if not _settled(game, seen, settled_count):
				return
			assert_eq(seen.back().reason, &"weapon_swap_failed")
			assert_eq(runtime.snapshot(), before_snapshot)
			assert_eq(_hashes(W2), before)
			assert_eq(body.effective_primary_snapshot().family_id(), family)
			assert_eq(body.hp(), before_hp)
			assert_eq(body.level(), before_level)
			game.profile_store.fault_hook = Callable()
			await get_tree().process_frame

		await _click(main, next)
		settled_count += 1
		if not _settled(game, seen, settled_count):
			return
		assert_true(bool(seen.back().accepted), "Live swap of the current actor committed on a recovery boundary")
		assert_eq([game.session.generation(), game.session.attempt_id(), game.director.player.actor_id], identity)
		assert_true(host.actor_state(game.director.player) == body)
		assert_eq(game.request_playtest_weapon_active(scope).reason, &"stale_weapon_view")
		if released != null:
			assert_eq(runtime.weapon_family(), &"gloves", "The launched Wand flight outlives the actual Pack swap.")
			var late := _event(game, defs[1].action_id, SimEvent.ATTACK_HIT, foe)
			if late != null:
				assert_eq(late.origin_family_id, &"wand", "Old flight retains the authoritative old-family attribution.")
				assert_eq(late.action_sequence, released.action_sequence)
			_place_oracle_target(game, foe, 24.0)
		await get_tree().process_frame
		# Close Pack if the actual button is still the opened state.
		if bool(main.get("_inventory_open")):
			await _click(main, "CombatInventory")

	var durable := runtime.snapshot()
	var current := _hashes(W2)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.RUNNING, "Failed writer must not tear down the live session.")
	assert_eq(_hashes(W2), current)
	assert_eq(runtime.weapon_family(), &"dagger")
	game.profile_store.fault_hook = Callable()
	await _click(main, "ReturnToMenu")
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	main.queue_free()
	await get_tree().process_frame
	var reopened := _mount(view, true, policy)
	await get_tree().process_frame
	var loaded: V101ProfileRuntime = reopened.get("v101_profile_runtime")
	assert_not_null(loaded)
	if loaded != null:
		assert_eq(loaded.snapshot(), durable)
		assert_eq(loaded.weapon_family(), &"dagger")
		assert_eq(loaded.snapshot().next_item_counter, 6, "Cold open does not re-admit the starter kit.")
		assert_eq(loaded.snapshot().item_instances.size(), 5)
	assert_eq(_hashes(W1), baseline, "W2 and even failed opt-in cannot write W1.")
	assert_eq(_hashes(V1), legacy, "W2 and even failed opt-in cannot write V1.")


class LevelOracleMain extends "res://tests/support/v101_mvp_scene_fixture.gd":
	func fixture_pilot(diag: ValidationResult) -> V101ConquestRewards.Pilot:
		# W1 reference permits the existing helper to represent an explicit
		# oracle. This fixture chooses a witnessed no-drop RNG state and
		# mastery zero; no W1 items, rewards, or formula enter owner playtest.
		var table := V101W1BattleContent.representative_loot()
		for id: StringName in table.drop_pct_by_enemy:
			table.drop_pct_by_enemy[id] = 1
		return V101ConquestRewards.create_pilot(table, 0, V101W1BattleContent.item_catalog(), diag)


func _real_wave_one_foe(game: MvpGame) -> ActorRef:
	var host := game.session.host()
	for ignored: int in 45:
		var combatants: Dictionary = host.get("_combatants")
		var sources: Array[IntentSource] = host.get("_sources")
		for source: IntentSource in sources.duplicate():
			if source is EnemyChaseSource:
				sources.erase(source)
		for snap: CombatantSnapshot in host.snapshot().actors:
			if snap.team == Combatant.Team.ENEMY:
				var owner: Combatant = combatants[game.director.player.actor_id]
				var foe: Combatant = combatants[snap.actor.actor.actor_id]
				foe.position = owner.position + Vector2(24, 0)
				return snap.actor.actor
		game.step()
	return ActorRef.none()


func _level_boundary_oracle(force_failure: bool) -> void:
	if not _safe_and_empty():
		return
	var policy := _fixture_policy()
	if policy == null:
		return
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	add_child(view)
	_fixture_view = view
	var primer := _mount(view, true, policy)
	await get_tree().process_frame
	var setup: MvpGame = primer.get("_game")
	var stored: V101ProfileRuntime = primer.get("v101_profile_runtime")
	assert_not_null(setup)
	if setup == null or stored == null:
		return
	assert_true(setup.equip("item_4", stored.revision()).accepted)
	var old := stored.snapshot()
	var one := ExpFixtureData.w1_table().exp_to_next(1)
	old.characters.char_1.exp = one - 100
	assert_true(setup.profile_store.save_snapshot(SaveSnapshot.create(old)).succeeded(),
		"Seed only this disposable fixture character one grunt away from level two.")
	primer.set("_quit_checkpointed", true)  # External fixture write is already durable.
	primer.queue_free()
	await get_tree().process_frame

	var main := MAIN.instantiate() as Control
	main.set_script(LevelOracleMain)
	var diag := ValidationResult.new()
	var pilot: V101ConquestRewards.Pilot = main.call("fixture_pilot", diag)
	assert_not_null(pilot, diag.summary())
	var fixture_runtime := Fixture.make_legacy_w2(pilot, diag, policy) if pilot != null else null
	assert_not_null(fixture_runtime, diag.summary())
	if fixture_runtime == null:
		main.free()
		return
	assert_true(bool(main.call("inject_fixture", null, fixture_runtime)), diag.summary())
	view.add_child(main)
	await get_tree().process_frame
	var runtime: V101ProfileRuntime = main.get("v101_profile_runtime")
	var game: MvpGame = main.get("_game")
	assert_not_null(runtime)
	if runtime == null or game == null:
		return
	assert_eq(game.get_read_model().w2_reward_mode, "explicit_fixture")
	assert_eq(runtime.selected_row().exp, one - 100)
	await _click(main, "StartRun")
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	if game.app_state != MvpGame.AppState.RUNNING:
		return

	var foe := _real_wave_one_foe(game)
	assert_false(foe.is_none())
	if foe.is_none():
		return
	var host := game.session.host()
	var body := host.actor_state(game.director.player)
	var hp_before := body.hp()
	var max_before := body.max_hp()
	var starts_before := runtime.snapshot()
	assert_eq(runtime.weapon_family(), &"gloves")
	assert_eq(body.effective_primary_snapshot().family_id(), &"gloves")
	assert_eq(body.level(), 1)
	var rolls: RandomNumberGenerator = game.get("_loot_rng")
	var control := RandomNumberGenerator.new()
	for candidate: int in range(1, 100):
		control.seed = candidate
		if control.randi_range(1, 100) > 1:
			rolls.seed = candidate
			break
	var before_draw := rolls.state
	var files := _hashes(W2)
	var witnesses: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.type == "enemy_reward":
			witnesses.append(event.duplicate(true)))
	if force_failure:
		game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	var killed := false
	for ignored: int in 300:
		var receipt := game.step()
		if receipt == null:
			break
		for event: SimEvent in receipt.events:
			if event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(foe) and event.killed:
				killed = event.origin_family_id == &"gloves"
		if killed:
			break
	assert_true(killed, "Actual authored typed normal killed an ordinary wave-one actor.")
	if force_failure:
		assert_true(witnesses.is_empty(), "No reward publication ahead of durable commit.")
		assert_eq(runtime.snapshot(), starts_before)
		assert_eq(body.level(), 1)
		assert_eq(body.hp(), hp_before)
		assert_eq(body.max_hp(), max_before)
		assert_eq(rolls.state, before_draw)
		assert_eq(_hashes(W2), files)
	else:
		assert_eq(witnesses.size(), 1)
		if not witnesses.is_empty():
			assert_eq(witnesses[0].origin_family, "gloves")
			assert_eq(witnesses[0].loot_status, LootDelivery.STATUS_NO_DROP)
		assert_eq(runtime.selected_row().level, 2)
		assert_eq(body.level(), 2)
		assert_eq(body.hp() - hp_before, body.max_hp() - max_before)
		assert_eq(body.effective_primary_snapshot().family_id(), &"gloves")
		assert_eq(runtime.snapshot().item_instances, starts_before.item_instances)
		assert_ne(rolls.state, before_draw)
		assert_eq(game.profile_store.load_snapshot().snapshot.duplicate_data(), runtime.snapshot())
		assert_false(runtime.has_checkpoint_changes())
	game.profile_store.fault_hook = Callable()
	main.queue_free()
	await get_tree().process_frame


func test_w2_level_uses_live_held_family_and_publish_follows_durable_save_fixture_only() -> void:
	await _level_boundary_oracle(false)


func test_w2_level_failure_no_longer_publishes_hp_rng_or_profile_fixture_only() -> void:
	await _level_boundary_oracle(true)
