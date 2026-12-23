extends GutTest
## Separate approved-shape scene composition. All grants come from scheduled
## ordinary enemies, actual accepted actions and Runtime's real phase-5 hook.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const FIRST_KEY := "char_1|1|w1c0s0"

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
	assert_true(safe, "Use only the runner's disposable save namespace.")
	if not safe:
		return false
	for path: String in [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		if DirAccess.dir_exists_absolute(path) and not DirAccess.get_files_at(path).is_empty():
			fail_test("Existing save in " + path)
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


func _open(enable_mastery: bool = true) -> Dictionary:
	var d := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(d) if enable_mastery \
		else V101W2RewardComposer.create_approved(d)
	assert_not_null(runtime, d.summary())
	if runtime == null:
		return {}
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
	game.clock().set_process(false)
	return {"game": game, "runtime": runtime} if opened.has_profile() else {}


func _seed(level: int, bank: Dictionary, item: StringName, reserve: int = 0, next_wave: int = 1) -> bool:
	var fixture := _open(false)
	if fixture.is_empty():
		return false
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var equipped := game.equip(item, runtime.revision())
	assert_true(equipped.get("accepted", false), str(equipped))
	if not equipped.get("accepted", false):
		return false
	var candidate := runtime.snapshot()
	var row: Dictionary = candidate["characters"][String(runtime.selected_id())]
	row["run_seed"] = 2
	row["level"] = level
	row["exp"] = 0
	row["exp_reserve"] = reserve
	row["world_progress"]["areas"]["area_01"]["next_wave"] = next_wave  # EXT-60 v4 area record
	row["mastery_by_family"] = bank.duplicate(true)
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.BASE)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return saved.succeeded()


func _start(fixture: Dictionary) -> ActorRef:
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var begun := game.start_run(runtime.revision())
	assert_true(begun.get("accepted", false), str(begun))
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	return game.director.player if begun.get("accepted", false) else null


func _park_enemies(game: MvpGame) -> void:
	var host := game.session.host()
	var sources: Array[IntentSource] = host.get("_sources")
	for item: IntentSource in sources.duplicate():
		if item is EnemyChaseSource:
			sources.erase(item)
	var bodies: Dictionary = host.get("_combatants")
	for row: CombatantSnapshot in host.snapshot().actors:
		if row.team == Combatant.Team.ENEMY:
			var body: Combatant = bodies[row.actor.actor.actor_id]
			body.position = Vector2(640.0, 470.0)


func _first_ordinary(game: MvpGame) -> ActorRef:
	for ignored: int in 80:
		_park_enemies(game)
		for actor: CombatantSnapshot in game.session.host().snapshot().actors:
			var ref := actor.actor.actor
			var meta := game.director.reward_metadata(ref)
			if actor.team == Combatant.Team.ENEMY and meta.get("spawn_id") == &"w1c0s0":
				assert_eq(meta.get("profile_id"), &"grunt")
				return ref
		game.step()
	fail_test("The first authoritative ordinary spawn was unavailable.")
	return null


func _warden(game: MvpGame) -> ActorRef:
	for ignored: int in 120:
		for actor: CombatantSnapshot in game.session.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == WaveFixture.BOSS_PROFILE:
				return actor.actor.actor
		if game.step() == null:
			break
	fail_test("No real scheduled Warden in Wave 30.")
	return null


func _position(game: MvpGame, hero: ActorRef, victim: ActorRef, distance: float) -> void:
	var bodies: Dictionary = game.session.host().get("_combatants")
	var source: Combatant = bodies[hero.actor_id]
	var target: Combatant = bodies[victim.actor_id]
	target.position = source.position + Vector2(distance, 0.0)


func _find_event(game: MvpGame, target: ActorRef, kind: StringName, family: StringName,
		lethal: bool = false) -> SimEvent:
	for ignored: int in 220:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.type == kind and event.other_actor.equals(target) and event.origin_family_id == family
					and (not lethal or event.killed)):
				return event
	fail_test("Missing genuine %s (%s), lethal=%s." % [kind, family, lethal])
	return null


func _watch(game: MvpGame) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.get("type") == "enemy_reward":
			out.append(event.duplicate(true))
	)
	return out


## The wallet also holds the EXT-72 first-kill milestone (20 gold), and `cogs` any mastery one.
func _check_paid(runtime: V101ProfileRuntime, receipts: Array[Dictionary], cogs: String = "1") -> void:
	var row := runtime.selected_row()
	assert_eq(row["reward_claim_ids"], [FIRST_KEY])
	assert_eq(row["wallet"], {"gold": "23", "cogs": cogs})
	assert_eq(row["first_loot_state"], V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	assert_eq(runtime.snapshot()["next_item_counter"], 7)
	assert_eq(receipts.size(), 1)
	if receipts.size() == 1:
		var receipt := receipts[0]
		assert_eq(receipt["exp"], 100)
		assert_eq(receipt["loot_status"], LootDelivery.STATUS_ADMITTED)
		assert_eq(receipt["loot_item_instance_id"], "item_6")
		for key: String in ["mastery_exp", "mastery_by_family", "award", "origin_proof", "applied", "discarded"]:
			assert_false(receipt.has(key), "Private original results never enter the public receipt.")


func _stamp_level(state: ActorCombatState) -> int:
	var capture := state.mastery_combat_stamp()
	assert_not_null(capture)
	return capture.effective_level() if capture != null else -1


func test_real_airborne_wand_earns_full_reserve_award_once_after_sword_swap_and_reopen() -> void:
	if not _guard() or not _seed(AttributeAllocation.BASE_CAP, {"sword": 17, "wand": 75}, &"item_3", 125):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var hero := _start(fixture)
	var foe := _first_ordinary(game)
	if hero == null or foe == null:
		return
	var receipts := _watch(game)
	var state := game.session.host().actor_state(hero)
	_position(game, hero, foe, 255.0)
	var released := _find_event(game, foe, SimEvent.PROJECTILE_RELEASED, &"wand")
	assert_not_null(released)
	if released == null:
		return
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 17, "wand": 75})
	var swap := game.request_live_weapon_swap(game.live_weapon_swap_view(&"item_1"))
	assert_true(swap.get("accepted", false), str(swap))
	for ignored: int in 40:
		if runtime.weapon_family() == &"sword":
			break
		game.step()
	assert_eq(runtime.weapon_family(), &"sword")
	assert_true(receipts.is_empty(), "Wand's actual flight is still in progress after swap.")
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 17, "wand": 75})
	var landed := _find_event(game, foe, SimEvent.ATTACK_HIT, &"wand", true)
	assert_not_null(landed)
	if landed == null:
		return
	assert_gt(landed.tick, released.tick)
	assert_eq(landed.action_sequence, released.action_sequence)
	assert_eq(game.session.host().actor_state(hero), state)
	assert_eq(state.mastery_combat_stamp().family_id(), &"sword")
	_check_paid(runtime, receipts)
	assert_eq(runtime.selected_row()["exp"], 0)
	assert_eq(runtime.selected_row()["exp_reserve"], 225)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 17, "wand": 175})
	for ignored: int in 3:
		game.step()
	assert_eq(receipts.size(), 1)
	assert_true(game.return_to_menu().get("accepted", false))
	var cold := _open()
	if cold.is_empty():
		return
	var reopened: V101ProfileRuntime = cold.runtime
	assert_eq(reopened.selected_row()["exp_reserve"], 225)
	assert_eq(reopened.selected_row()["mastery_by_family"], {"sword": 17, "wand": 175})
	assert_eq(reopened.snapshot()["next_item_counter"], 7)


func test_genuine_same_character_level_five_credit_updates_both_attack_channels() -> void:
	if not _guard() or not _seed(5, {"sword": 27900}, &"item_1"):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var hero := _start(fixture)
	var foe := _first_ordinary(game)
	if hero == null or foe == null:
		return
	var receipts := _watch(game)
	var state := game.session.host().actor_state(hero)
	assert_eq(_stamp_level(state), 4)
	assert_eq(state.final_stats().physical_atk, 129)  # P0-WP01 +4 Base growth at Lv.5 (was 125)
	assert_eq(state.final_stats().magic_atk, 84)  # was 80
	var hp := state.hp()
	_position(game, hero, foe, 24.0)
	assert_not_null(_find_event(game, foe, SimEvent.ATTACK_HIT, &"sword", true))
	_check_paid(runtime, receipts)
	assert_eq(game.session.host().actor_state(hero), state)
	assert_eq(state.hp(), hp)
	assert_eq(state.level(), 5)
	assert_eq(_stamp_level(state), 5)
	assert_eq(state.final_stats().physical_atk, 141)  # was 137
	assert_eq(state.final_stats().magic_atk, 92)  # was 88
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 28000})
	assert_eq(runtime.selected_row()["exp"], 100)


func test_genuine_same_character_level_eight_credit_installs_normal_only_stamp() -> void:
	if not _guard() or not _seed(8, {"sword": 51900}, &"item_1"):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var hero := _start(fixture)
	var foe := _first_ordinary(game)
	if hero == null or foe == null:
		return
	var state := game.session.host().actor_state(hero)
	var attacks := V101W2PlaytestPolicy.actions_for_family(&"sword", ValidationResult.new())
	assert_eq(_stamp_level(state), 7)
	assert_false(state.mastery_combat_stamp().qualifies_for(attacks[0]))
	var receipts := _watch(game)
	_position(game, hero, foe, 24.0)
	assert_not_null(_find_event(game, foe, SimEvent.ATTACK_HIT, &"sword", true))
	_check_paid(runtime, receipts, "11")
	assert_eq(state.level(), 8)
	assert_eq(_stamp_level(state), 8)
	assert_true(state.mastery_combat_stamp().qualifies_for(attacks[0]))
	assert_false(state.mastery_combat_stamp().qualifies_for(attacks[1]))
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 52000})
	assert_eq(runtime.selected_row()["exp"], 100)


func test_real_full_mastery_bank_cannot_erase_earned_exp_wallet_or_item() -> void:
	var cap := V101WeaponMasteryRules.MAX_XP_X100
	if not _guard() or not _seed(8, {"sword": cap}, &"item_1"):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var hero := _start(fixture)
	var foe := _first_ordinary(game)
	if hero == null or foe == null:
		return
	var receipts := _watch(game)
	_position(game, hero, foe, 24.0)
	assert_not_null(_find_event(game, foe, SimEvent.ATTACK_HIT, &"sword", true))
	_check_paid(runtime, receipts)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": cap})
	assert_eq(runtime.selected_row()["exp"], 100)
	assert_eq(runtime.selected_row()["exp_reserve"], 0)


func test_real_dagger_multihit_lethal_pays_one_claim_and_one_mastery_credit() -> void:
	if not _guard() or not _seed(1, {"dagger": 0}, &"item_5", 0, WaveFixture.FINAL_WAVE):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var runtime: V101ProfileRuntime = fixture.runtime
	var hero := _start(fixture)
	var foe := _warden(game)
	if hero == null or foe == null:
		return
	_position(game, hero, foe, 24.0)
	var warden := game.session.host().actor_state(foe)
	assert_not_null(warden)
	if warden == null:
		return
	var weaken := DamageRequest.create_v101(foe, foe,
		StatBlock.create(1, warden.hp() - 179 + warden.final_stats().physical_def, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_false(warden.apply_damage(weaken).killed)
	assert_true(game.session.host().acquire_target(hero, TargetPolicy.reach()).equals(foe))
	var sources: Array[IntentSource] = game.session.host().get("_sources")
	sources.clear()
	var receipts := _watch(game)
	var active_model: Dictionary = game.get_read_model().get("w2_weapon_active", {})
	assert_true(active_model.get("ready", false), str(active_model))
	var scope: Dictionary = game.get_read_model().get("w2_panel_scope", {})
	var requested := game.request_playtest_weapon_active(scope)
	assert_true(requested.get("accepted", false), str(requested))
	if not requested.get("accepted", false):
		return
	var hits: Array[SimEvent] = []
	var active_sequence := -1
	var active_id := V101W2TrialWeaponDefinitions.active_id(&"dagger")
	for ignored: int in 180:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(hero) \
					and event.other_actor.equals(foe) and event.action_def_id == active_id:
				if active_sequence < 0:
					active_sequence = event.action_sequence
				if event.action_sequence == active_sequence:
					hits.append(event)
		if receipts.size() == 1:
			break
	assert_gte(hits.size(), 2, "The real Dagger active must expose multiple same-target impacts.")
	assert_eq(hits.map(func(event: SimEvent) -> int: return event.impact_index), [0, 1, 2])
	assert_eq(hits.filter(func(event: SimEvent) -> bool: return event.killed).size(), 1)
	assert_eq(receipts.size(), 1, "A multi-hit lethal produces one enemy reward receipt.")
	assert_eq(runtime.selected_row()["reward_claim_ids"], [],
		"The final-wave checkpoint compacts the consumed claim immediately.")
	if receipts.size() == 1:
		assert_eq(receipts[0]["exp"], 400, "Exactly one non-empty Warden reward receipt entitles the credit.")
	assert_eq(runtime.selected_row()["exp"], 400)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"dagger": 400})


func test_real_equipped_active_autocasts_once_ready_unless_paused() -> void:
	# The Wave 30 Warden survives the whole window, so target loss cannot hide a missed cast.
	if not _guard() or not _seed(1, {"dagger": 0}, &"item_5", 0, WaveFixture.FINAL_WAVE):
		return
	var fixture := _open()
	if fixture.is_empty():
		return
	var game: MvpGame = fixture.game
	var hero := _start(fixture)
	var foe := _warden(game)
	if hero == null or foe == null:
		return
	var active_id := V101W2TrialWeaponDefinitions.active_id(&"dagger")
	_position(game, hero, foe, 24.0)
	assert_true(game.set_paused(true).get("accepted", false))
	assert_null(game.step(), "A paused game does not advance through its public step.")
	for ignored: int in 30:
		# Bypass the paused public step to prove the gate itself, not only the clock, stays closed.
		var step := game.session.step()
		assert_not_null(step)
		for event: SimEvent in step.events:
			assert_false(event.type == SimEvent.ACTION_STARTED and event.action_def_id == active_id,
				"A paused game never auto-casts.")
	assert_true(game.set_paused(false).get("accepted", false))
	var started: SimEvent = null
	for ignored: int in 60:
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if started == null and event.type == SimEvent.ACTION_STARTED and event.action_def_id == active_id:
				started = event
	assert_not_null(started, "The equipped Dagger active casts with no manual request once ready.")
	if started != null:
		assert_eq(started.origin_family_id, &"dagger")
