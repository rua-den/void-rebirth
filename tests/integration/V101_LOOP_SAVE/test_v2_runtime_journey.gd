extends GutTest
## A v2 fixture (mockup data) through the real rewarded runtime: load, Start,
## a real Warden kill, Rank I confirmation and a cold reopen.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const FIXTURE := "res://tests/integration/V101_LOOP_SAVE/fixtures/v2_before_warden.json"
const HERO: StringName = &"char_1"
const FILES: Array[String] = [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME,
	ProfileSaveStore.TEMP_NAME, ProfileSaveStore.V2_COPY_NAME, ProfileSaveStore.V2_COPY_TEMP_NAME]
var _owns := false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	return true


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for name: String in FILES:
		if FileAccess.file_exists(DIRECTORY + name):
			DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


func _open() -> Dictionary:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null or not runtime.bind_reward_playtest_rank1(diag):
		fail_test(diag.summary())
		return {}
	var game := MvpGame.new(null, null, null, Callable(), runtime)
	_games.append(game)
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	game.clock().set_process(false)
	return {"game": game, "runtime": runtime} if loaded.has_profile() else {}


func _warden(game: MvpGame) -> ActorRef:
	for ignored: int in 120:
		for actor: CombatantSnapshot in game.session.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == WaveFixture.BOSS_PROFILE:
				return actor.actor.actor
		if game.step() == null:
			break
	fail_test("No scheduled Warden in Wave 30.")
	return null


## Escorts are parked out of range; the Warden dies to the real auto attack.
func _defeat(game: MvpGame, warden: ActorRef) -> bool:
	var host := game.session.host()
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	var bodies: Dictionary = host.get("_combatants")
	var hero: Combatant = bodies[game.director.player.actor_id]
	for ignored: int in 1240:
		for body: Combatant in bodies.values():
			if body.team == Combatant.Team.ENEMY:
				body.position = hero.position + Vector2(24.0, 0.0) if body.state.actor().equals(warden) \
					else Vector2(640.0, 450.0)
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(warden) and event.killed:
				return true
	fail_test("The Warden did not die.")
	return false


func test_v2_save_through_start_warden_rank1_and_reopen_keeps_every_old_value() -> void:
	if not _guard():
		return
	var original := FileAccess.get_file_as_bytes(FIXTURE)
	var old: Dictionary = SaveWireNumbers.normalize(JSON.parse_string(original.get_string_from_utf8()))
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	var file := FileAccess.open(DIRECTORY + ProfileSaveStore.FILE_NAME, FileAccess.WRITE)
	file.store_buffer(original)
	file.close()
	var opened := _open()
	if opened.is_empty():
		return
	var game: MvpGame = opened.game
	var runtime: V101ProfileRuntime = opened.runtime
	assert_eq(FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.FILE_NAME), original, "Load writes nothing.")
	assert_eq(Array(DirAccess.get_files_at(DIRECTORY)), [ProfileSaveStore.FILE_NAME])
	var upgraded := runtime.snapshot()
	var writes: Array[int] = [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase == "after_temp_verify":
			writes[0] += 1
		return false
	assert_true(game.start_run(runtime.revision()).get("accepted", false))
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(writes[0], 2, "Start publishes twice, replacing both live copies.")
	assert_eq(FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.V2_COPY_NAME), original)
	assert_eq(game.director.run.wave, 30, "The saved frontier survives the upgrade.")
	var warden := _warden(game)
	if warden == null or not _defeat(game, warden):
		return
	var returned := game.return_to_menu()
	assert_true(returned.get("accepted", false), str(returned))
	# EXT-05: a Warden beaten after the change gives no credit. The rest of this journey stores
	# the Area 02 and 03 clears directly; test_foundation_area03.gd earns them.
	assert_eq(game.request_first_advancement(HERO, &"warrior", runtime.revision())["reason"],
		V101FirstAdvancement.CODE_FOUNDATION)
	var cleared := runtime.snapshot()
	var world: Dictionary = cleared["characters"]["char_1"]["world_progress"]
	for id: String in ["area_02", "area_03"]:
		world["areas"][id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["area_unlocks"] = ["area_01", "area_02", "area_03"]
	world["foundation_complete"] = true
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(cleared)).succeeded())
	game.session.dispose()
	_games.clear()
	var again := _open()
	if again.is_empty():
		return
	game = again.game
	runtime = again.runtime
	var offer := game.request_first_advancement(HERO, &"warrior", runtime.revision())
	assert_true(offer.get("accepted", false), str(offer))
	if not offer.get("accepted", false):
		return
	assert_true(game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	var accepted := runtime.snapshot()
	game.session.dispose()
	_games.clear()
	var cold := _open()
	if cold.is_empty():
		return
	var final: Dictionary = cold.runtime.snapshot()
	assert_eq(final, accepted, "Cold reopen is the accepted profile.")
	assert_eq(FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.V2_COPY_NAME), original)

	for key: String in ["profile_id", "next_character_counter", "last_character_id", "shared_stash"]:
		assert_eq(final[key], old[key], key)
	for key: String in old["settings"]:
		assert_eq(final["settings"][key], old["settings"][key], key)
	for id: String in old["item_instances"]:
		assert_eq(final["item_instances"][id], old["item_instances"][id].merged({"enhancement": 0, "spent_cogs": 0, "locked": false}), id)
	assert_gte(final["next_item_counter"], old["next_item_counter"])
	var was: Dictionary = old["characters"]["char_1"]
	var now: Dictionary = final["characters"]["char_1"]
	var changed: Array[String] = ["class_id", "rank_id", "attribute_allocations", "unspent_attribute_points",
		"exp_reserve", "mastery_by_family", "wallet", "world_progress", "inventory", "attempt_counter",
		"reward_claim_ids", "first_loot_state"]
	for key: String in was:
		if key not in changed:
			assert_eq(now[key], was[key], key)
	assert_eq(now.size(), was.size() + 4)
	assert_eq(now["known_capstones"], [])
	assert_eq(now["class_id"], "warrior")
	assert_eq(now["rank_id"], "rank_1")
	assert_eq(now["level"], 30)
	assert_eq(now["attribute_allocations"], {"str": 0, "agi": 0, "vit": 0, "int": 0})
	assert_eq(now["unspent_attribute_points"], was["earned_attribute_points"])
	assert_eq(now["exp_reserve"], was["exp_reserve"] + 400)
	assert_eq(now["mastery_by_family"], {"sword": was["mastery_by_family"]["sword"] + 400, "wand": 23})
	for currency: String in ["gold", "cogs"]:
		assert_gt(int(now["wallet"][currency]), int(was["wallet"][currency]), currency)
	assert_eq(now["inventory"].slice(0, was["inventory"].size()), was["inventory"])
	assert_eq(now["attempt_counter"], was["attempt_counter"] + 1)
	assert_true(was["first_loot_state"] == now["first_loot_state"] or now["first_loot_state"] == "consumed")
	assert_eq(now["world_progress"]["areas"]["area_01"], {"next_wave": 30, "cleared": true, "boss_clears": 1})
	assert_true(now["world_progress"]["foundation_complete"])
	assert_eq(now["world_progress"]["area_unlocks"], ["area_01", "area_02", "area_03", "area_04"])
	assert_eq(now["world_progress"]["areas"]["area_04"], {"next_wave": 1, "cleared": false, "boss_clears": 0})
	assert_eq(now["loop"]["director"], upgraded["characters"]["char_1"]["loop"]["director"])
	# The first run draws the Bounty Board (P1-WP09); nothing else about the upgrade changes.
	assert_eq(now["loop"]["bounties"]["active"].size(), 3)
	assert_eq(now["loop"]["bounties"]["chest_queue"], [])
	assert_eq(now["loop"]["bounties"]["serial"], 3)
	assert_eq(now["loop"]["bounties"]["claimed_total"], 0)
	assert_eq(now["loop"]["bounties"]["claimed_ids"], [])
	assert_eq(now["loop"]["bounties"]["pending_chests"], 0)
	# The upgrade's unpaid levels, plus what this journey itself reached (EXT-72).
	assert_eq(now["collection"], {"milestones": ["ms.area_clear.area_01", "ms.first_kill.hollow_warden",
		"ms.first_silver", "ms.level.10", "ms.level.20", "ms.level.30", "ms.rank1"]})
	var other: Dictionary = final["characters"]["char_2"]
	for key: String in old["characters"]["char_2"]:
		if key != "world_progress":
			assert_eq(other[key], old["characters"]["char_2"][key], "char_2." + key)
	assert_eq(other["world_progress"], upgraded["characters"]["char_2"]["world_progress"])
