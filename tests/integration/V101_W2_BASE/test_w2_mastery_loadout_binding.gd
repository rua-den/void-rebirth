extends GutTest
## Ordinary facade commands and checked cold fixture saves only. The existing
## trial stager awards EXP/loot; no test supplies a new mastery-credit producer.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const BANK := 52000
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


func _build(runtime: V101ProfileRuntime) -> MvpGame:
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	game.clock().set_process(false)
	return game


func _prime(level: int, bank: int, exp: int = 0) -> bool:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return false
	var game := _build(runtime)
	var equip := game.equip(&"item_1", runtime.revision())
	assert_true(equip.get("accepted", false), str(equip))
	if not equip.get("accepted", false):
		return false
	var candidate := runtime.snapshot()
	var row: Dictionary = candidate["characters"][String(runtime.selected_id())]
	row["level"] = level
	row["exp"] = exp
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	row["mastery_by_family"] = {"sword": bank} if bank > 0 else {}
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return saved.succeeded()


func _scoped_runtime(diag: ValidationResult) -> Dictionary:
	var kit := V101W2PlaytestPolicy.create_reward_kit(diag)
	if kit == null:
		return {}
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(kit.catalog(diag),
		V101W2TrialRewardContent.family_weights(), diag)
	var runtime := V101ProfileRuntime.create_playtest(kit, diag)
	if runtime == null or pilot == null:
		return {}
	var stager := V101W2RewardComposer.Stager.new(pilot)
	if not runtime.bind_playtest_memory_rewards(stager, diag):
		return {}
	return {"runtime": runtime, "stager": stager}


func _start(game: MvpGame, runtime: V101ProfileRuntime) -> ActorRef:
	var result := game.start_run(runtime.revision())
	assert_true(result.get("accepted", false), str(result))
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game.director.player if result.get("accepted", false) else null


func _stamp(state: ActorCombatState, family: StringName, level: int) -> void:
	assert_not_null(state)
	if state == null:
		return
	var stamp := state.mastery_combat_stamp()
	assert_not_null(stamp)
	if stamp != null:
		assert_eq(stamp.family_id(), family)
		assert_eq(stamp.effective_level(), level)


func _swap(game: MvpGame, runtime: V101ProfileRuntime, id: StringName, family: StringName) -> void:
	var request := game.request_live_weapon_swap(game.live_weapon_swap_view(id))
	assert_true(request.get("accepted", false), str(request))
	for ignored: int in 100:
		if runtime.weapon_family() == family:
			break
		game.step()
	assert_eq(runtime.weapon_family(), family)


func _scheduled_ordinary(game: MvpGame) -> ActorRef:
	for ignored: int in 100:
		for actor: CombatantSnapshot in game.session.host().snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and game.director.reward_metadata(actor.actor.actor).get("spawn_id") == &"w1c0s0":
				return actor.actor.actor
		game.step()
	fail_test("The ordinary wave did not schedule its first enemy.")
	return null


func _kill_ordinary(game: MvpGame, hero: ActorRef, target: ActorRef) -> SimEvent:
	var host := game.session.host()
	# Set deterministic positions inside the disposable encounter. The app's
	# real controller, normal action, HP, death, rewards and publication run.
	var bodies: Dictionary = host.get("_combatants")
	var sources: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in sources.duplicate():
		if item is EnemyChaseSource:
			sources.erase(item)
	for enemy: CombatantSnapshot in host.snapshot().actors:
		if enemy.team == Combatant.Team.ENEMY:
			var body: Combatant = bodies[enemy.actor.actor.actor_id]
			body.position = Vector2(640.0, 470.0)
	var body: Combatant = bodies[target.actor_id]
	var hero_body: Combatant = bodies[hero.actor_id]
	body.position = hero_body.position + Vector2(24.0, 0.0)
	for ignored: int in 220:
		var result := game.step()
		if result == null:
			break
		for event: SimEvent in result.events:
			if (event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(target)
					and event.action_def_id == &"w1_sword_normal" and event.killed):
				return event
	fail_test("No genuine ordinary Sword lethal hit reached the reward boundary.")
	return null


func test_current_owner_composition_stays_unbound_even_with_existing_cold_bank() -> void:
	if not _guard() or not _prime(8, BANK):
		return
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return
	var game := _build(runtime)
	var ref := _start(game, runtime)
	if ref == null:
		return
	var actor := game.session.host().actor_state(ref)
	assert_null(actor.mastery_combat_stamp())
	# P0-WP01: Base growth at Lv.8 is +7 (was 125/80).
	assert_eq(actor.final_stats().physical_atk, 132)
	assert_eq(actor.final_stats().magic_atk, 87)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": BANK})


func test_explicit_known_zero_stamp_and_scoped_live_swap_keep_same_hp_owner() -> void:
	if not _guard() or not _prime(1, 0):
		return
	var diag := ValidationResult.new()
	var packet := _scoped_runtime(diag)
	assert_false(packet.is_empty(), diag.summary())
	if packet.is_empty():
		return
	var runtime: V101ProfileRuntime = packet.runtime
	assert_false(runtime.bind_playtest_mastery(V101ProfileRuntime.MemoryRewardStager.new(), ValidationResult.new()))
	assert_true(runtime.bind_playtest_mastery(packet.stager, diag), diag.summary())
	assert_false(runtime.bind_playtest_mastery(packet.stager, ValidationResult.new()))
	var game := _build(runtime)
	var ref := _start(game, runtime)
	if ref == null:
		return
	var host := game.session.host()
	var actor := host.actor_state(ref)
	var hp: int = actor.hp()
	assert_null(runtime.playtest_binding(ValidationResult.new(), host.attempt_id() + 1))
	_stamp(actor, &"sword", 0)
	_swap(game, runtime, &"item_3", &"wand")
	_stamp(actor, &"wand", 0)
	assert_eq(host.actor_state(ref), actor)
	assert_eq(actor.hp(), hp)
	assert_eq(runtime.selected_row()["mastery_by_family"], {})


func test_real_reward_unlocks_bank_capped_at_level_and_paired_swap_uses_actual_family() -> void:
	if not _guard() or not _prime(4, BANK, ExpFixtureData.w1_table().exp_to_next(4) - 100):
		return
	var diag := ValidationResult.new()
	var packet := _scoped_runtime(diag)
	assert_false(packet.is_empty(), diag.summary())
	if packet.is_empty():
		return
	var runtime: V101ProfileRuntime = packet.runtime
	assert_true(runtime.bind_playtest_mastery(packet.stager, diag), diag.summary())
	var game := _build(runtime)
	var ref := _start(game, runtime)
	if ref == null:
		return
	var host := game.session.host()
	var actor := host.actor_state(ref)
	_stamp(actor, &"sword", 4)
	# P0-WP01: Base growth at Lv.4 is +3 (was 125/80).
	assert_eq(actor.final_stats().physical_atk, 128)
	assert_eq(actor.final_stats().magic_atk, 83)
	var scheduled := _scheduled_ordinary(game)
	if scheduled == null:
		return
	var hp: int = actor.hp()
	assert_not_null(_kill_ordinary(game, ref, scheduled))
	assert_eq(host.actor_state(ref), actor)
	# P0-WP01: the Lv.4 -> Lv.5 reconcile raises max HP by the Base growth (+8) and current HP with it.
	assert_eq(actor.hp(), hp + 8)
	assert_eq(actor.level(), 5)
	_stamp(actor, &"sword", 5)
	assert_eq(actor.final_stats().physical_atk, 141)  # was 137 (+4 growth, then +10%)
	assert_eq(actor.final_stats().magic_atk, 92)  # was 88
	assert_eq(runtime.selected_row()["exp"], 0)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": BANK}, "The old stager never credits mastery.")
	assert_eq(runtime.selected_row()["reward_claim_ids"].size(), 1)
	_swap(game, runtime, &"item_3", &"wand")
	_stamp(actor, &"wand", 0)
	assert_eq(actor.final_stats().physical_atk, 104)  # was 100 (+4 growth at Lv.5)
	assert_eq(actor.final_stats().magic_atk, 109)  # was 105
	_swap(game, runtime, &"item_1", &"sword")
	_stamp(actor, &"sword", 5)
	assert_eq(actor.final_stats().physical_atk, 141)  # was 137 (+4 growth, then +10%)
	assert_eq(actor.final_stats().magic_atk, 92)  # was 88
	assert_true(game.return_to_menu().get("accepted", false))
	var cold_diag := ValidationResult.new()
	var cold := _scoped_runtime(cold_diag)
	assert_false(cold.is_empty(), cold_diag.summary())
	if cold.is_empty():
		return
	var reopened: V101ProfileRuntime = cold.runtime
	assert_true(reopened.bind_playtest_mastery(cold.stager, cold_diag), cold_diag.summary())
	var fresh_game := _build(reopened)
	var fresh := _start(fresh_game, reopened)
	if fresh != null:
		_stamp(fresh_game.session.host().actor_state(fresh), &"sword", 5)
		assert_eq(reopened.selected_row()["mastery_by_family"], {"sword": BANK})


func test_cold_mastery_eight_is_eligible_on_matching_normal_not_on_swap_or_active() -> void:
	if not _guard() or not _prime(8, BANK):
		return
	var diag := ValidationResult.new()
	var packet := _scoped_runtime(diag)
	assert_false(packet.is_empty(), diag.summary())
	if packet.is_empty():
		return
	var runtime: V101ProfileRuntime = packet.runtime
	assert_true(runtime.bind_playtest_mastery(packet.stager, diag), diag.summary())
	var game := _build(runtime)
	var ref := _start(game, runtime)
	if ref == null:
		return
	var actor := game.session.host().actor_state(ref)
	_stamp(actor, &"sword", 8)
	var before := runtime.snapshot()
	var hp: int = actor.hp()
	var writes := [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	var failed := game.request_live_weapon_swap(game.live_weapon_swap_view(&"item_3"))
	assert_true(failed.get("accepted", false), str(failed))
	game.step()
	game.profile_store.fault_hook = Callable()
	assert_eq(writes, [1], "The synchronous writer refused the prepared swap.")
	assert_eq(runtime.snapshot(), before)
	assert_eq(actor.hp(), hp)
	_stamp(actor, &"sword", 8)
	var pair := runtime.playtest_binding(diag, game.session.attempt_id())
	assert_not_null(pair, diag.summary())
	if pair == null:
		return
	var stamp := actor.mastery_combat_stamp()
	assert_true(stamp.qualifies_for(pair.actions[0]))
	assert_false(stamp.qualifies_for(pair.actions[1]))
	_swap(game, runtime, &"item_3", &"wand")
	_stamp(actor, &"wand", 0)
	assert_false(actor.wears_mastery_family(&"sword"))
