extends GutTest
## Exact earned namespace and its actual Mastery composer, plus an internal
## rank opt-in only here. The Quarry Colossus starts at full health and dies to the
## real auto-action scheduler; no synthetic victory or raw reward callback.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
const BOSS: StringName = &"quarry_colossus"
const BOSS_AREA: StringName = &"area_03"
const BOSS_EXP := 7200  # x100 units, Area 03 boss award
const SPENT := {"str": 80, "agi": 10, "vit": 50, "int": 5}
const UNALLOCATED := {"str": 0, "agi": 0, "vit": 0, "int": 0}
const RESERVE := 12500
const BASE_BANK := {"sword": 52000, "wand": 23}
const _DIRS := [DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY, ProfileSaveStore.V101_DIRECTORY, "user://saves/"]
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
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe:
		return false
	for path: String in _DIRS:
		if DirAccess.dir_exists_absolute(path) and not DirAccess.get_files_at(path).is_empty():
			fail_test("Existing prepared profile directory: " + path)
			return false
	_owns = true
	return true


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for path: String in _DIRS:
		for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
			if FileAccess.file_exists(path + name):
				DirAccess.remove_absolute(path + name)
	_owns = false


func _hashes(path: String = DIRECTORY) -> Array[String]:
	var out: Array[String] = []
	for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME]:
		var file := path + name
		out.append(FileAccess.get_sha256(file) if FileAccess.file_exists(file) else "")
	return out


func _build(runtime: V101ProfileRuntime) -> Dictionary:
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	if game._v101.offline != null:
		game._v101.offline.utc_now = func(): return 1900000000
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	game.clock().set_process(false)
	return {"game": game, "runtime": runtime, "status": loaded.status} if loaded.has_profile() else {}


func _open(rank1: bool = true) -> Dictionary:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_mastery_candidate(diag)
	assert_not_null(runtime, diag.summary())
	if runtime == null:
		return {}
	if rank1:
		assert_true(runtime.bind_reward_playtest_rank1(diag), diag.summary())
		if not diag.is_valid():
			return {}
	return _build(runtime)


func _seed_before_boss() -> bool:
	var entry := _open(false)
	if entry.is_empty():
		return false
	var game: MvpGame = entry.game
	var runtime: V101ProfileRuntime = entry.runtime
	var equipped := game.equip(&"item_1", runtime.revision())
	assert_true(equipped.get("accepted", false), str(equipped))
	if not equipped.get("accepted", false):
		return false
	var snapshot := runtime.snapshot()
	var row: Dictionary = snapshot["characters"]["char_1"]
	row["run_seed"] = 2
	row["level"] = AttributeAllocation.BASE_CAP
	row["exp"] = 0
	row["exp_reserve"] = RESERVE
	row["earned_attribute_points"] = 145
	row["unspent_attribute_points"] = 0
	row["attribute_allocations"] = SPENT.duplicate()
	# EXT-05: the Area 03 boss gives the credit. The Warden is already beaten and gives none.
	var world: Dictionary = row["world_progress"]
	world["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	world["areas"]["area_02"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"]["area_03"]["next_wave"] = 21
	world["area_unlocks"] = ["area_01", "area_02", "area_03"]
	row["loop"]["director"]["last_area"] = "area_03"
	row["wallet"] = {"gold": "21", "cogs": "8"}
	row["mastery_by_family"] = BASE_BANK.duplicate()
	var other := V101ProfileSaveCodec.new_character("char_2", 789)
	other["wallet"] = {"gold": "34", "cogs": "13"}
	snapshot["characters"]["char_2"] = other
	snapshot["next_character_counter"] = 3
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(snapshot))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return saved.succeeded()


func _offer(game: MvpGame, runtime: V101ProfileRuntime, profession: StringName = &"warrior") -> Dictionary:
	return game.request_first_advancement(HERO, profession, runtime.revision())


func _boss(game: MvpGame) -> ActorRef:
	for ignored: int in 120:
		for actor: CombatantSnapshot in game.session.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == BOSS:
				assert_eq(game.director.reward_metadata(actor.actor.actor)["profile_id"], BOSS)
				return actor.actor.actor
		if game.step() == null:
			break
	fail_test("No real scheduled Quarry Colossus in wave 21.")
	return null


func _defeat_boss(game: MvpGame, boss_ref: ActorRef) -> SimEvent:
	var host := game.session.host()
	var sources: Array[IntentSource] = host.get("_sources")
	for source: IntentSource in sources.duplicate():
		if source is EnemyChaseSource:
			sources.erase(source)
	var bodies: Dictionary = host.get("_combatants")
	var hero: Combatant = bodies[game.director.player.actor_id]
	var boss := host.actor_state(boss_ref)
	assert_not_null(boss)
	if boss == null:
		return null
	assert_eq(boss.hp(), boss.max_hp(), "No artificial damage before real scheduled combat.")
	assert_gte(boss.max_hp(), 2000)
	for ignored: int in 9000:
		# Isolate the boss in a deterministic range fixture. Enemies and HP
		# remain real; unused escorts are parked outside the attack radius.
		for body: Combatant in bodies.values():
			if body.team == Combatant.Team.ENEMY:
				body.position = hero.position + Vector2(24.0, 0.0) if body.state.actor().equals(boss_ref) \
					else Vector2(640.0, 450.0)
		var step := game.step()
		if step == null:
			break
		for event: SimEvent in step.events:
			if (event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(boss_ref)
					and event.action_def_id in [&"w1_sword_normal", &"w1_sword_active"] and event.killed):
				return event
	fail_test("The full-health Colossus did not die to a real typed Sword attack.")
	return null


func _clear_foundation_fail_first_checkpoint() -> Dictionary:
	if not _seed_before_boss():
		return {}
	var opened := _open()
	if opened.is_empty():
		return {}
	var game: MvpGame = opened.game
	var runtime: V101ProfileRuntime = opened.runtime
	assert_eq(game.profile_store.save_directory, DIRECTORY)
	assert_true(runtime.uses_reward_playtest_rank1())
	assert_false(runtime.loop_world()["foundation_complete"])
	var seeded_hashes := _hashes()
	assert_eq(_offer(game, runtime)["reason"], V101FirstAdvancement.CODE_FOUNDATION)
	assert_eq(_hashes(), seeded_hashes, "A Warden clear and an open boss wave are not Foundation (EXT-05).")
	assert_true(game.select_area(BOSS_AREA).get("accepted", false))
	assert_true(game.start_run(runtime.revision()).get("accepted", false))
	game.clock().set_process(false)
	game.clock().process_window_frame(0.0, false)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.director.run.wave, 21)
	assert_eq(_offer(game, runtime)["reason"], &"rank1_unavailable")
	var boss_ref := _boss(game)
	if boss_ref == null:
		return {}
	var evidence: Array[Dictionary] = []
	game.event_published.connect(func(event: Dictionary) -> void:
		if event.get("type") in [String(ConquestEvent.CONQUEST_COMPLETED), "enemy_reward"]:
			evidence.append(event.duplicate(true))
	)
	var preclear := _hashes()
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	var landed := _defeat_boss(game, boss_ref)
	assert_not_null(landed)
	assert_eq(evidence.filter(func(event: Dictionary) -> bool:
		return event.get("type") == String(ConquestEvent.CONQUEST_COMPLETED)).size(), 1)
	assert_true(runtime.loop_world()["foundation_complete"])
	assert_true(runtime.loop_world()["areas"]["area_03"]["cleared"])
	assert_true(runtime.has_checkpoint_changes(), "The real victory has not reached the durable primary.")
	assert_eq(_hashes(), preclear)
	assert_false(game.return_to_menu().get("accepted", false))
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_false(_offer(game, runtime).get("accepted", false))
	game.profile_store.fault_hook = Callable()
	var returned := game.return_to_menu()
	assert_true(returned.get("accepted", false), str(returned))
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(runtime.durable_revision(), runtime.revision())
	assert_false(runtime.has_checkpoint_changes())
	assert_eq(runtime.selected_row()["exp_reserve"], RESERVE + BOSS_EXP)
	assert_eq(runtime.selected_row()["mastery_by_family"], {"sword": 52000 + BOSS_EXP, "wand": 23})
	assert_gt(int(runtime.selected_row()["wallet"]["gold"]), 21)
	assert_gt(int(runtime.selected_row()["wallet"]["cogs"]), 8)
	return opened if returned.get("accepted", false) and landed != null else {}


func _assert_rank_menu(game: MvpGame, runtime: V101ProfileRuntime) -> void:
	var model := game.get_read_model()
	# V101-D54: Rank I plays; class_id stays "base" for the locked body.
	assert_eq(model["class_id"], "base")
	assert_eq(model["profession"], "warrior")
	assert_eq(model["rank_id"], "rank_1")
	assert_eq(model["level"], 30)
	assert_eq(model["exp_to_next"], 115500)
	assert_false(model["w2_rank1_read_only"])
	assert_true(model["can_start"])
	assert_true(model["equipment_editable"])
	assert_eq(model["equipment"]["weapon"]["item_instance_id"], "item_1")
	assert_false(game.equip(&"item_3", runtime.revision()).get("accepted", false))
	assert_false(game.request_playtest_weapon_active({}).get("accepted", false))
	assert_true(game.session.snapshot().actors.is_empty())


func test_real_full_health_colossus_then_earned_profile_rank1_confirm_write_and_cold_reopen() -> void:
	if not _guard():
		return
	var reached := _clear_foundation_fail_first_checkpoint()
	if reached.is_empty():
		return
	var menu := _open()
	if menu.is_empty():
		return
	var game: MvpGame = menu.game
	var runtime: V101ProfileRuntime = menu.runtime
	var before := runtime.snapshot()
	var files := _hashes()
	var diag := ValidationResult.new()
	assert_false(runtime.bind_reward_playtest_rank1(diag), "Cannot opt in after opening any save.")
	assert_eq(game.request_first_advancement(&"char_2", &"warrior", runtime.revision())["reason"], &"rank1_stale")
	assert_eq(_offer(game, runtime, &"wizard")["reason"], &"rank1_equipment_incompatible")
	assert_eq(_hashes(), files)
	assert_eq(runtime.snapshot(), before)
	var offer := _offer(game, runtime)
	assert_true(offer.get("accepted", false), str(offer))
	if not offer.get("accepted", false):
		return
	assert_eq(offer["quote"], {"character_id": "char_1", "profile_revision": runtime.revision(),
		"profession": "warrior", "rank_id": "rank_1", "level": 30, "refunded_points": 145, "reserve_released_x100": 0})
	assert_eq(_hashes(), files, "Quoting is read-only.")
	assert_false(_offer(game, runtime).get("accepted", false))
	assert_true(game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	assert_false(game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	var expected := before.duplicate(true)
	var changed: Dictionary = expected["characters"]["char_1"]
	changed["class_id"] = "warrior"
	changed["rank_id"] = "rank_1"
	changed["attribute_allocations"] = UNALLOCATED.duplicate()
	changed["unspent_attribute_points"] = 145
	_add_rank1_milestone(changed)
	# W6: Quarry clear + Lv.30 + the newly committed Rank I unlocks only Cinder.
	var world: Dictionary = changed["world_progress"]
	assert_eq(world["area_unlocks"], ["area_01", "area_02", "area_03"], "Cinder stays locked before promotion")
	assert_eq(world["areas"]["area_04"], {"next_wave": 1, "cleared": false, "boss_clears": 0})
	world["area_unlocks"].append("area_04")
	assert_eq(runtime.snapshot(), expected, "Only profession, rank, milestone, exact refund and Cinder unlock may change.")
	assert_eq(_hashes()[1], files[0], "The exact known-valid Base primary is the new recoverable backup.")
	var promoted_hashes := _hashes()
	_assert_rank_menu(game, runtime)
	var cold := _open()
	if cold.is_empty():
		return
	assert_eq(cold.runtime.snapshot(), expected)
	_assert_rank_menu(cold.game, cold.runtime)
	assert_eq(_hashes(), promoted_hashes, "Cold read and repeated requests do not write.")
	for path: String in _DIRS.slice(1):
		assert_eq(_hashes(path), ["", ""])


func test_rank1_stale_byte_quote_and_refused_save_leave_selected_base_and_both_copies() -> void:
	if not _guard():
		return
	var entry := _clear_foundation_fail_first_checkpoint()
	if entry.is_empty():
		return
	var game: MvpGame = entry.game
	var runtime: V101ProfileRuntime = entry.runtime
	var before := runtime.snapshot()
	var files := _hashes()
	var offer := _offer(game, runtime)
	assert_true(offer.get("accepted", false), str(offer))
	if not offer.get("accepted", false):
		return
	var writes := [0]
	game.profile_store.fault_hook = func(phase: String) -> bool:
		if phase != "after_temp_verify":
			return false
		writes[0] += 1
		return true
	assert_false(game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	game.profile_store.fault_hook = Callable()
	assert_eq(writes, [1])
	assert_eq(_hashes(), files)
	assert_eq(runtime.snapshot(), before)
	assert_false(game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	var stale := _offer(game, runtime)
	assert_true(stale.get("accepted", false), str(stale))
	if not stale.get("accepted", false):
		return
	# Valid identical decoded profile, different bytes in only this disposable
	# primary. The old quote is not authority for the changed durable object.
	var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
	var original := FileAccess.get_file_as_string(primary)
	var writer := FileAccess.open(primary, FileAccess.WRITE)
	assert_not_null(writer)
	if writer == null:
		return
	writer.store_string(original + "\n")
	writer.close()
	var replacement := _hashes()
	assert_ne(replacement[0], files[0])
	assert_eq(replacement[1], files[1])
	assert_eq(game.confirm_first_advancement(stale["action_id"])["reason"], ProfileSaveStore.CODE_V101_PRIOR_PRIMARY)
	assert_eq(_hashes(), replacement)
	assert_eq(runtime.snapshot(), before)
	var new_offer := _offer(game, runtime)
	assert_true(new_offer.get("accepted", false), str(new_offer))
	if new_offer.get("accepted", false):
		game.cancel_first_advancement(new_offer["action_id"])
		assert_false(game.confirm_first_advancement(new_offer["action_id"]).get("accepted", false))
		assert_eq(_hashes(), replacement)


func test_recovered_complete_backup_alone_is_readable_but_never_authorizes_rank1() -> void:
	if not _guard():
		return
	var entry := _clear_foundation_fail_first_checkpoint()
	if entry.is_empty():
		return
	var game: MvpGame = entry.game
	var runtime: V101ProfileRuntime = entry.runtime
	assert_true(game.request_focus_checkpoint().succeeded(), "Existing writer rotates a completed Base snapshot to backup.")
	var full := runtime.snapshot()
	var backup_hash := _hashes()[1]
	assert_false(backup_hash.is_empty())
	assert_eq(DirAccess.remove_absolute(DIRECTORY + ProfileSaveStore.FILE_NAME), OK)
	var recovered := _open()
	if recovered.is_empty():
		return
	assert_eq(recovered.status, SaveLoadResult.STATUS_RECOVERED_BACKUP)
	assert_eq(recovered.runtime.snapshot(), full)
	assert_true(recovered.runtime.loop_world()["foundation_complete"])
	assert_eq(_offer(recovered.game, recovered.runtime)["reason"], ProfileSaveStore.CODE_V101_PRIOR_PRIMARY)
	assert_eq(_hashes(), ["", backup_hash])
	assert_eq(recovered.runtime.selected_row()["rank_id"], "base")


func test_current_f5_composer_w1_and_old_plus20_mode_do_not_bind_rank1() -> void:
	if not _guard():
		return
	var active := _open(false)
	if active.is_empty():
		return
	assert_false(active.runtime.uses_reward_playtest_rank1())
	var files := _hashes()
	assert_false(_offer(active.game, active.runtime).get("accepted", false))
	assert_false(active.runtime.bind_reward_playtest_rank1(ValidationResult.new()))
	assert_eq(_hashes(), files)
	var diag := ValidationResult.new()
	var old := V101ProfileRuntime.create_playtest(V101W2PlaytestPolicy.create_owner_kit(diag), diag)
	assert_not_null(old, diag.summary())
	if old != null:
		assert_false(old.bind_reward_playtest_rank1(ValidationResult.new()))
	var catalog := V101W1BattleContent.item_catalog()
	var store := ProfileSaveStore.create_v101(catalog, diag)
	var pilot := V101ConquestRewards.create_representative_pilot(catalog, diag)
	var w1 := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_not_null(w1, diag.summary())
	if w1 != null:
		assert_false(w1.bind_reward_playtest_rank1(ValidationResult.new()))
		var stock := _build(w1)
		if not stock.is_empty():
			assert_false(stock.game.get_read_model().has("w2_rank1_read_only"))
			assert_true(stock.runtime.has_selected_base())
			assert_true(stock.game.equip(&"item_1", stock.runtime.revision()).get("accepted", false))
			assert_true(stock.game.start_run(stock.runtime.revision()).get("accepted", false))
	assert_eq(_hashes(), files, "Stock W1 cannot alter earned namespace.")
	assert_eq(_hashes(V101W2PlaytestPolicy.SAVE_DIRECTORY), ["", ""])


func test_rank1_quote_from_one_store_cannot_commit_through_another_store_instance() -> void:
	if not _guard():
		return
	var entry := _clear_foundation_fail_first_checkpoint()
	if entry.is_empty():
		return
	var first := _open()
	if first.is_empty():
		return
	var runtime: V101ProfileRuntime = first.runtime
	var diag := ValidationResult.new()
	var offer := runtime.prepare_first_advancement(HERO, &"warrior", runtime.revision(), true, diag)
	assert_not_null(offer, diag.summary())
	if offer == null:
		return
	var before := runtime.snapshot()
	var files := _hashes()
	var reopened := _open()
	if reopened.is_empty():
		return
	var other: V101ProfileRuntime = reopened.runtime
	assert_eq(runtime.revision(), other.revision(), "Independent cold opens share the same quote revision.")
	assert_ne(runtime.bound_store(), other.bound_store(), "Reopen creates a distinct store authority.")
	var other_diag := ValidationResult.new()
	assert_false(other.confirm_first_advancement(offer, true, other_diag))
	assert_true(other_diag.has_code(ProfileSaveStore.CODE_V101_PRIOR_PRIMARY), other_diag.summary())
	assert_eq(runtime.snapshot(), before)
	assert_eq(_hashes(), files, "A quote is scoped to its originating store instance.")


## EXT-72: the confirmation commits the profession milestone and its 500 gold with it.
static func _add_rank1_milestone(row: Dictionary) -> void:
	row["wallet"]["gold"] = str(int(row["wallet"]["gold"]) + 500)
	var owned: Array = row["collection"]["milestones"]
	owned.append("ms.rank1")
	owned.sort()


func test_older_save_with_the_warden_credit_can_still_promote() -> void:
	if not _guard() or not _seed_before_boss():
		return
	var entry := _open()
	if entry.is_empty():
		return
	var game: MvpGame = entry.game
	assert_false(game.get_read_model()["goal_facts"]["promotion_ready"])
	# As every build before EXT-05 wrote it: only the Warden is beaten, and that gave the credit.
	var old: Dictionary = entry.runtime.snapshot()
	var world: Dictionary = old["characters"]["char_1"]["world_progress"]
	for area: String in ["area_02", "area_03"]:
		world["areas"][area] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	world["area_unlocks"] = ["area_01", "area_02"]
	world["foundation_complete"] = true
	old["characters"]["char_1"]["loop"]["director"]["last_area"] = "area_01"
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(old)).succeeded())
	var kept := _open()
	if kept.is_empty():
		return
	assert_true(kept.game.get_read_model()["goal_facts"]["promotion_ready"])
	var offer := _offer(kept.game, kept.runtime)
	assert_true(offer.get("accepted", false), str(offer))
	assert_true(kept.game.confirm_first_advancement(offer["action_id"]).get("accepted", false))
	assert_eq(kept.runtime.snapshot()["characters"]["char_1"]["rank_id"], "rank_1")
	assert_eq(kept.runtime.snapshot()["characters"]["char_1"]["world_progress"], world,
		"Legacy Foundation credit permits promotion but grants no Quarry or Cinder progress.")
