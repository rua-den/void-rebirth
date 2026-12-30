extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"

var _legacy := false

class CountingGame extends MvpGame:
	var full_calls := 0

	func get_read_model() -> Dictionary:
		full_calls += 1
		return super.get_read_model()


func _open(catalog: WorldCatalog = null) -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_approved(diag) if _legacy else V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := CountingGame.new(null, AreaCatalog.live() if catalog == null else catalog, null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	return game


static func _herald(row: Dictionary) -> void:
	_both_cleared(row)
	for i: int in range(3, 9):
		var id := "area_%02d" % i
		row.world_progress.area_unlocks.append(id)
		row.world_progress.areas[id] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	row.class_id = "warrior"
	row.rank_id = "rank_1"
	row.level = 70
	row.earned_attribute_points = AttributeAllocation.earned_for(70, AttributeAllocation.RANK_1)
	row.unspent_attribute_points = row.earned_attribute_points
	row.skill_points = SkillPointLedger.earned_for(70, AttributeAllocation.RANK_1,
		V101ProfileSaveCodec.cleared_area_ids(row.world_progress))


func _full(game: MvpGame, count: int = V101ProfileItems.PACK_CAPACITY) -> MvpGame:
	var candidate := game._v101.snapshot()
	var diag := ValidationResult.new()
	var catalog := game._v101._catalog
	var items := V101ItemWireCodec.decode(candidate, catalog, diag)
	var character := game._v101.selected_id()
	var model := items.item(&"item_2")
	while items.inventory(character).size() < count:
		items = items.stage_admit(character, model.template_id(), model.quality_id(),
			model.main_stats(), model.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate["characters"][String(character)].merge(V101ItemWireCodec.encode_location(items, character), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open(AreaCatalog.live())


func _facts(game: MvpGame) -> Dictionary:
	return game.get_simulation_dashboard_model().get("session", {})


func _assert_neutral_menu(game: MvpGame) -> void:
	var model := game.get_simulation_dashboard_model()
	assert_eq(model.get("app_state"), "MENU")
	assert_false(model.get("live_attempt_available", true))
	assert_false(model.get("terminal_attempt_available", true))
	assert_eq(model.get("run_mode"), "NONE")
	assert_eq(model.get("run_phase"), "NONE")
	for key: String in ["generation", "attempt_id", "tick"]:
		assert_eq(model.get(key), -1, key)
	for key: String in ["wave", "wave_total", "farm_cycle"]:
		assert_eq(model.get(key), 0, key)
	assert_eq(model.get("player"), {})
	assert_eq(model.get("class_resource"), {})
	assert_eq(model.get("wallet"), game.get_read_model().wallet)


func _rewarded(game: MvpGame) -> Array:
	return _events.filter(func(e: Dictionary) -> bool: return e.get("type") == "enemy_reward")


func test_rewarded_farm_dashboard_is_detached_and_matches_live_authorities() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary):
		_area_01_cleared(row)
		row.exp_reserve = SaveWireNumbers.MAX_SAFE_INTEGER - 2)
	_start(game)
	assert_true(game.director.run.farm)
	# Actual game controller earns at least one kill; no direct damage injection here.
	for i: int in 6000:
		if not _rewarded(game).is_empty() or game.app_state != MvpGame.AppState.RUNNING:
			break
		game.step()
	var receipts := _rewarded(game)
	assert_gt(receipts.size(), 0, "natural controller reward")
	var facts := _facts(game)
	assert_gt(int(facts.get("kills", 0)), 0)
	var gross := 0
	var direct_gold := 0
	for event: Dictionary in receipts:
		gross += event.exp
		direct_gold += int(event.get("wallet_credit", {}).get("gold", 0))
	assert_eq(facts.get("gross_xp"), gross)
	assert_eq(facts.get("direct_gold"), direct_gold)
	assert_eq(facts.get("xp_applied"), 0)
	assert_eq(facts.get("xp_reserve"), 2)
	assert_eq(facts.get("xp_capped"), gross - 2)
	assert_true(facts.get("xp_breakdown_complete", false))
	var light := game.get_simulation_dashboard_model()
	var full := game.get_read_model()
	for key: String in ["selected_character_id", "generation", "attempt_id", "tick", "class_id", "level",
			"area_id", "area_name", "wave", "run_phase", "farm_cycle", "time_scale", "paused", "presentation_paused", "wallet"]:
		assert_eq(light.get(key), full.get(key), key)
	assert_false(light.has("enemies"))
	assert_has(light, "session")
	if light.has("session"):
		light["session"]["kills"] = 999
		assert_ne(_facts(game).get("kills"), 999)


func test_floor_admission_eviction_and_replay_count_actual_items_once() -> void:
	if not _guard():
		return
	var game := _full(_boot(30, _area_01_cleared))
	_start(game)
	# Actual manual/full refused rolls go through the game's reward producer and FIFO.
	assert_true(_win_until(game, func(): return _events.filter(func(e: Dictionary): return e.has("loot_floor_id")).size() >= 22, 40000))
	var offers := _events.filter(func(e: Dictionary): return e.has("loot_floor_id")).size()
	assert_gte(offers, 22)
	assert_eq(game._v101.floor_loot_rows().size(), 20)
	assert_eq(_facts(game).get("floor_lost"), offers - 20)
	var id: int = game._v101.floor_loot_rows()[0].floor_id
	assert_eq(_facts(game).get("floor_pending"), game._v101.floor_loot_rows().size())
	assert_eq(_facts(game).get("admitted"), 0)
	assert_true(game.set_paused(true).accepted)
	var victim: StringName = &"item_2"
	assert_false(game.pick_up_floor_loot(id).accepted, "Full pack cannot mint another item.")
	assert_eq(_facts(game).get("admitted"), 0)
	assert_true(game.salvage_pack_now(victim, game._v101.selected_id(), game._v101.revision()).accepted)
	assert_true(game.pick_up_floor_loot(id).accepted)
	assert_false(game.pick_up_floor_loot(id).accepted)
	assert_eq(_facts(game).get("admitted"), 1)
	assert_eq(_facts(game).get("floor_pending"), game._v101.floor_loot_rows().size())


func test_retry_and_explicit_end_checkpoint_scope() -> void:
	if not _guard():
		return
	var game := _boot(30, _area_01_cleared)
	_start(game)
	assert_true(_win_until(game, func(): return not _rewarded(game).is_empty(), 40000))
	var initial := _facts(game)
	var old_attempt := game.session.attempt_id()
	_die(game)
	var failed := game.get_simulation_dashboard_model()
	assert_false(failed.get("live_attempt_available", true))
	assert_true(failed.get("terminal_attempt_available", false))
	assert_eq(failed.get("attempt_id"), old_attempt)
	assert_eq(_facts(game).get("deaths"), 1)
	_wait_countdown(game)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	var resumed := game.get_simulation_dashboard_model()
	assert_true(resumed.get("live_attempt_available", false))
	assert_false(resumed.get("terminal_attempt_available", true))
	assert_gt(int(resumed.get("attempt_id", -1)), old_attempt)
	assert_eq(_facts(game).get("kills"), initial.get("kills"))
	assert_eq(_facts(game).get("deaths"), 1)
	_block_saves()
	assert_false(game.return_to_menu().accepted)
	_unblock_saves()
	assert_true(_facts(game).get("available", false))
	assert_true(game.return_to_menu().accepted)
	assert_false(_facts(game).get("available", true))
	_assert_neutral_menu(game)


func test_rift_floor_silver_claim_and_terminal_death_are_scoped() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	var diag := ValidationResult.new()
	var primary := game.profile_store.capture_verified_v101_primary(diag)
	assert_not_null(primary, diag.summary())
	if primary == null:
		return
	var candidate := primary.data()
	candidate["characters"]["char_2"] = V101ProfileSaveCodec.new_character("char_2", 41)
	candidate["next_character_counter"] = 3
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	if not saved.succeeded():
		return
	game = _full(_reopen(game))
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	assert_eq(game.get_simulation_dashboard_model().get("area_name"), game.get_read_model().area_name)
	assert_eq(game.get_simulation_dashboard_model().get("run_mode"), game.get_read_model().run_mode)
	assert_true(_win_until(game, func(): return game.app_state == MvpGame.AppState.MENU, 12000))
	var facts := _facts(game)
	assert_eq(_row(game).rift.best_floor, 10)
	assert_eq(facts.get("rift_cogs"), 45)
	assert_eq(facts.get("gross_xp"), 0)
	assert_eq(facts.get("rift_pending"), 1)
	assert_eq(facts.get("rift_silver"), 0)
	_assert_neutral_menu(game)
	var frozen := _facts(game)
	assert_true(frozen.get("frozen", false))
	assert_eq(frozen.get("character_id"), "char_1")
	assert_true(game.select_character_id(&"char_1", game._v101.revision()).accepted)
	assert_eq(_facts(game), frozen, "Same selected character retains frozen Rift facts.")
	assert_true(game.salvage_pack_now(&"item_2", game._v101.selected_id(), game._v101.revision()).accepted)
	assert_true(game.claim_rift(game._v101.revision()).accepted)
	assert_false(game.claim_rift(game._v101.revision()).accepted)
	assert_eq(_facts(game).get("rift_silver"), 1)
	assert_eq(_facts(game).get("rift_pending"), 0)
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	assert_true(_win_until(game, func(): return game.director.run.phase == ConquestRun.Phase.INTERMISSION))
	var player := game._player
	assert_true(_strike(game, ActorRef.create(player.generation, 999999), player))
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(_facts(game).get("deaths"), 1)
	assert_eq(_facts(game).get("rift_cogs"), 2)
	_assert_neutral_menu(game)
	assert_true(game.select_character_id(&"char_2", game._v101.revision()).accepted)
	_assert_neutral_menu(game)
	assert_eq(game.get_simulation_dashboard_model().get("selected_character_id"), "char_2")
	assert_false(_facts(game).get("available", true), "Different selected character cannot see old session.")


func test_dashboard_only_and_normal_subscribers_keep_state_notifications() -> void:
	if not _guard():
		return
	var game := _boot(30)
	var light: Array[Dictionary] = []
	var full: Array[Dictionary] = []
	game.simulation_dashboard_changed.connect(func(model: Dictionary): light.append(model))
	var before := (game as CountingGame).full_calls
	_start(game)
	assert_false(light.is_empty())
	assert_eq((game as CountingGame).full_calls, before, "Dashboard only must not construct full model.")
	game.state_changed.connect(func(model: Dictionary): full.append(model))
	assert_true(game.set_paused(true).accepted)
	assert_false(full.is_empty())
	if not light.is_empty() and not full.is_empty():
		assert_eq(light.back().get("paused"), true)
		assert_eq(full.back().get("paused"), true)
		assert_false(light.back().has("enemies"))
		assert_true(full.back().has("enemies"))


func test_legacy_capture_absent_reports_unknown_breakdown_not_zero_entitlement() -> void:
	if not _guard():
		return
	_legacy = true
	var game := _boot(30)
	_legacy = false
	_start(game)
	assert_true(_win_until(game, func() -> bool: return not _rewarded(game).is_empty()))
	var gross := 0
	for receipt: Dictionary in _rewarded(game):
		gross += receipt.exp
	var facts := _facts(game)
	assert_gt(gross, 0)
	assert_eq(facts.get("gross_xp"), gross)
	assert_eq(facts.get("xp_unknown_gross"), gross)
	assert_eq(facts.get("xp_unknown_rewards"), _rewarded(game).size())
	assert_false(facts.get("xp_breakdown_complete", true))


func test_actual_auto_fallback_continues_and_reserved_launch_failure_freezes() -> void:
	if not _guard():
		return
	var game := _boot(30, _area_01_cleared)
	assert_true(game.select_area(&"area_02").accepted)
	assert_true(game.set_loop_settings({"retry_limit": 0}).accepted)
	_start(game)
	assert_true(_win_until(game, func(): return not _rewarded(game).is_empty()))
	_die(game)
	var before := _facts(game)
	assert_eq(before.get("deaths"), 1)
	game.advance_loop(0.0)
	assert_eq(game.app_state, MvpGame.AppState.RUNNING)
	assert_eq(game.selected_area_id, &"area_01")
	assert_eq(_facts(game).get("kills"), before.get("kills"))
	assert_eq(_facts(game).get("deaths"), 1)
	assert_true(game.return_to_menu().accepted)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	_die(game)
	before = _facts(game)
	var attempt := game.session.attempt_id()
	var factory := game._player_source_factory
	game._player_source_factory = func(_policy: StringName, _actor: ActorRef, _diag: ValidationResult): return null
	game.advance_loop(0.0)
	game._player_source_factory = factory
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_gt(int(_stored_row(game).attempt_counter), attempt, "Reserved real attempt before injected construction refusal.")
	var frozen := _facts(game)
	assert_true(frozen.get("frozen", false))
	assert_eq(frozen.get("kills"), before.get("kills"))
	assert_eq(frozen.get("deaths"), before.get("deaths"))
	await wait_process_frames(2)
	assert_eq(_facts(game).get("wall_elapsed_ms"), frozen.get("wall_elapsed_ms"))
	_start(game)
	assert_eq(_facts(game).get("deaths"), 0)
	assert_false(_facts(game).get("frozen", true))


func test_rift_simultaneous_terminal_death_does_not_pay_uncleared_floor() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool:
		return game._rift != null and game._rift.floor_id == 10 and game.snapshot().actors.any(
			func(a: CombatantSnapshot): return a.team == Combatant.Team.ENEMY), 12000))
	var before := _facts(game)
	assert_eq(before.get("rift_cogs"), 38)
	var player := game._player
	# Controlled lethal blows: HP must actually reach zero before one typed step.
	var victims: Array[int] = []
	for actor: CombatantSnapshot in game.snapshot().actors:
		if actor.team != Combatant.Team.ENEMY:
			continue
		var ref := actor.actor.actor
		assert_false(game.session.spawner().spawn_id_of(ref).is_empty())
		var lethal := false
		for strike: int in 64:
			if _strike(game, player, ref):
				lethal = true
				break
		assert_true(lethal, "Actual boss HP crossed to zero before the terminal step.")
		if lethal:
			victims.append(ref.actor_id)
	assert_gt(victims.size(), 0)
	assert_true(_strike(game, ActorRef.create(player.generation, 999999), player))
	var step := game.step()
	var actual_deaths := 0
	for event: SimEvent in step.events:
		if event.type == SimEvent.ACTOR_DIED and event.actor.actor_id in victims:
			actual_deaths += 1
	assert_eq(actual_deaths, victims.size(), "Real death, not cleanup-only despawn.")
	var after := _facts(game)
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(after.get("deaths"), 1)
	assert_eq(int(after.get("kills", 0)), int(before.get("kills", 0)) + actual_deaths)
	assert_eq(after.get("rift_cogs"), 38)
	assert_eq(after.get("rift_silver"), 0)
	assert_eq(after.get("rift_pending"), 0)
	assert_eq(_stored_row(game).rift.best_floor, 9)


func test_failed_startup_does_not_expose_loaded_owner_as_playable() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary):
		_area_01_cleared(row)
		for i: int in 5:
			V101ProfileRuntime.Offline.record(row.offline, "area_01", [16092, 92, 21], 2580))
	game._v101.offline.utc_now = func(): return 1900000000
	assert_true(game.request_quit_checkpoint().succeeded())
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	game = CountingGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	assert_false(game.get_simulation_dashboard_model().get("available", true))
	runtime.offline.utc_now = func(): return 1900003600
	runtime.bound_store().fault_hook = func(phase: String): return phase == "after_temp_verify"
	var opened := game.initialize()
	assert_false(opened.has_profile())
	runtime.bound_store().fault_hook = Callable()
	assert_false(game.get_simulation_dashboard_model().get("available", true))
	assert_false(game.get_simulation_dashboard_model().has("wallet"))
	assert_true(game.initialize().has_profile())
	assert_true(game.get_simulation_dashboard_model().get("available", false))


func test_simulation_ticks_follow_live_clock_not_paused_wall_or_away_rewards() -> void:
	if not _guard():
		return
	var game := _boot(30, _area_01_cleared)
	_start(game)
	for speed: int in [1, 2, 3, 4]:
		assert_true(game.set_time_scale(speed).accepted)
		var before := int(_facts(game).get("sim_ticks"))
		var steps := game.clock().advance_frame(0.1)
		assert_gt(steps, 0)
		assert_eq(int(_facts(game).get("sim_ticks")) - before, steps)
	assert_true(game.set_paused(true).accepted)
	var before := _facts(game)
	assert_eq(game.clock().advance_frame(0.2), 0)
	assert_eq(_facts(game).get("sim_ticks"), before.get("sim_ticks"))
	var utc := 1900000000
	game._v101.offline.utc_now = func(): return utc
	assert_true(game.suspend_away())
	assert_true(game.resume_away())
	assert_eq(_facts(game).get("sim_ticks"), before.get("sim_ticks"))
	assert_eq(_facts(game).get("gross_xp"), before.get("gross_xp"))


func test_failed_reward_publication_counts_death_but_not_unaccepted_payment() -> void:
	if not _guard():
		return
	var game := _boot(30)
	_start(game)
	var before := _row(game)
	game.profile_store.candidate_validator = func(_data: Dictionary) -> ValidationResult:
		var refused := ValidationResult.new()
		refused.add(ValidationResult.CODE_OUT_OF_RANGE, "dashboard", "fixture", "Reject candidate.")
		return refused
	assert_true(_win_until(game, func(): return int(_facts(game).get("kills", 0)) > 0))
	game.profile_store.candidate_validator = Callable()
	assert_eq(_rewarded(game).size(), 0)
	var facts := _facts(game)
	assert_gt(int(facts.get("kills", 0)), 0, "Real deaths independent of payment.")
	assert_eq(facts.get("gross_xp"), 0)
	assert_eq(facts.get("direct_gold"), 0)
	assert_eq(facts.get("direct_cogs"), 0)
	assert_eq(facts.get("admitted"), 0)
	var after := _row(game)
	for key: String in ["exp", "exp_reserve", "wallet", "inventory", "mastery_by_family"]:
		assert_eq(after[key], before[key], key)


func test_first_clear_bonus_remains_separate_from_ordinary_currency() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary):
		_area_01_cleared(row)
		row.world_progress.areas.area_02.next_wave = 20)
	assert_true(game.select_area(&"area_02").accepted)
	_start(game)
	assert_true(_win_until(game, func(): return _row(game).world_progress.areas.area_02.cleared, 10000))
	var actual := AreaCatalog.first_clear_currency(&"area_02")
	assert_eq(actual, Vector2i(300, 60))
	var facts := _facts(game)
	assert_eq(facts.get("first_clear_gold"), 300)
	assert_eq(facts.get("first_clear_cogs"), 60)
	var direct_gold := 0
	var direct_cogs := 0
	for receipt: Dictionary in _rewarded(game):
		direct_gold += int(receipt.get("wallet_credit", {}).get("gold", 0))
		direct_cogs += int(receipt.get("wallet_credit", {}).get("cogs", 0))
	assert_eq(facts.get("direct_gold"), direct_gold)
	assert_eq(facts.get("direct_cogs"), direct_cogs)


func test_actual_filtered_roll_and_direct_currency_are_separate_at_wallet_cap() -> void:
	if not _guard():
		return
	var game := _boot(30)
	# Earn and save the guaranteed first offer on a real earlier attempt; a
	# consumed first-loot flag with no prior attempt is invalid wire.
	_start(game)
	assert_true(_win_until(game, func(): return _row(game).first_loot_state == V101ProfileSaveCodec.FIRST_LOOT_CONSUMED))
	assert_true(game.return_to_menu().accepted)
	_events.clear()
	var data := game._v101.snapshot()
	var catalog := game._v101._catalog
	var diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(data, catalog, diag)
	var character := &"char_1"
	var template := V101W2TrialWeaponDefinitions.schema2_template_id(&"dagger")
	# Select one valid high-scoring authored Bronze dagger from the actual mixed
	# equipment policy, not the fixture-only legacy roll schema.
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights(), true)
	assert_not_null(pilot, diag.summary())
	var policy := pilot.equipment_for(AreaCatalog.shared().find(&"area_01"), 1)
	var best: V101W2EquipmentRewards.Offer
	var score := -1
	for seed: int in 500:
		var offer := policy.offer_of_quality(&"bronze", "dashboard-fixture|%d" % seed)
		if not offer.dropped() or offer.template_id != template:
			continue
		var item := V101ItemInstance.create(&"item_6", catalog[template], &"bronze",
			catalog[template].roll_schema_version, offer.main, offer.affixes, ValidationResult.new())
		if item != null and item.score() > score:
			score = item.score()
			best = offer
	assert_not_null(best, "Authored mixed equipment policy produced a valid dagger.")
	if best == null:
		return
	owner = owner.stage_admit(character, template, &"bronze", best.main, best.affixes, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	var id := owner.inventory(character).back() as StringName
	owner = owner.stage_equip(character, id, &"base", &"base", 30, true, diag)
	assert_not_null(owner, diag.summary())
	if owner == null:
		return
	data.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	var row: Dictionary = data.characters.char_1
	row.merge(V101ItemWireCodec.encode_location(owner, character), true)
	row.economy.filter = true
	assert_eq(row.first_loot_state, V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)
	V101ProfileSaveCodec.Codex.observe(row.economy, owner.item(id))
	row.wallet.gold = str(SaveWireNumbers.MAX_SAFE_INTEGER - 2)
	row.wallet.cogs = str(SaveWireNumbers.MAX_SAFE_INTEGER - 1)
	# Pick a deterministic legal seed for the known first Grunt. This is fixture
	# preparation only: actual admission/filter, currency and receipt occur in MvpGame.
	var wave: int = row.world_progress.areas.area_01.next_wave
	assert_lte(wave, 3)
	var spawn_id := SpawnRequest.make_id(wave, 0, 0)
	var key := RewardEntitlementKey.create(character, int(row.attempt_counter) + 1, spawn_id)
	var found := false
	for seed: int in range(1, 5000):
		var offer := policy.roll(V101W2EquipmentRewards.group_for_enemy(&"grunt"), seed, key, false)
		if not offer.dropped() or offer.template_id != template or offer.quality_id != &"bronze":
			continue
		var currency := V101CurrencyRoll.roll(V101W2EquipmentRewards.group_for_enemy(&"grunt"), seed, key, 10000)
		if currency.gold >= 2 and owner.stage_filtered(character, template, offer.main, offer.affixes) != null:
			row.run_seed = seed
			found = true
			break
	assert_true(found, "Known first Grunt produces an inferior discovered dagger and positive direct Gold.")
	if not found:
		return
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	if not saved.succeeded():
		return
	game = _reopen(game)
	# Controlled ordinary enemy fixture: avoid randomized elite promotion.
	game.session.spawner().elites.enabled = false
	_start(game)
	var ref := game.session.spawner().actor_for(spawn_id)
	for tick: int in 30:
		if not ref.is_none():
			break
		game.step()
		ref = game.session.spawner().actor_for(spawn_id)
	assert_false(ref.is_none())
	if ref.is_none():
		return
	assert_true(_strike(game, game._player, ref))
	game.step()
	var filtered := _rewarded(game).filter(func(e: Dictionary): return e.get("spawn_id") == String(spawn_id))
	assert_eq(filtered.size(), 1)
	if filtered.is_empty():
		return
	assert_eq(filtered[0].loot_status, &"filtered")
	assert_eq(filtered[0].wallet_credit.gold, 1)
	assert_eq(filtered[0].wallet_credit.cogs, 0)
	var facts := _facts(game)
	assert_eq(facts.get("filtered"), 1)
	assert_eq(facts.get("filtered_gold"), 1)
	assert_eq(facts.get("filtered_cogs"), 1)
	assert_eq(facts.get("direct_gold"), 1)
	assert_eq(facts.get("direct_cogs"), 0)
	assert_gt(int(facts.get("capped_gold", 0)), 0)
	assert_eq(facts.get("admitted"), 0)
	assert_true(facts.get("currency_complete", false))
	assert_eq(int(_row(game).wallet.gold), SaveWireNumbers.MAX_SAFE_INTEGER)
	assert_eq(int(_row(game).wallet.cogs), SaveWireNumbers.MAX_SAFE_INTEGER)


class MalformedCurrencyStager extends V101W2RewardComposer.Stager:
	var altered := false

	func stage(profile: Dictionary, owner: V101ProfileItems, claims: Array[Dictionary],
			table: LevelingTable, draws: RandomNumberGenerator, diag: ValidationResult) -> V101ProfileRuntime.MemoryRewardBatch:
		var batch := super.stage(profile, owner, claims, table, draws, diag)
		if batch != null and not batch.receipts.is_empty():
			batch.receipts[0].wallet_credit.gold += 999999
			altered = true
		return batch


func test_malformed_staged_currency_keeps_authority_but_marks_subtotal_incomplete() -> void:
	if not _guard():
		return
	var game := _boot(30)
	_close(game)
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_reward_kit(diag, true)
	var catalog := policy.catalog(diag)
	var runtime := V101ProfileRuntime.create_playtest(policy, diag)
	var pilot := V101ConquestRewards.create_w2_equipment_pilot(catalog,
		V101W2TrialRewardContent.family_weights(), diag, V101W2WearableContent.slot_weights(), true)
	var stager := MalformedCurrencyStager.new(pilot, true)
	assert_true(runtime.bind_playtest_memory_rewards(stager, diag), diag.summary())
	assert_true(runtime.bind_playtest_mastery(stager, diag), diag.summary())
	game = CountingGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	assert_true(game.initialize().has_profile())
	game.clock().set_process(false)
	game.event_published.connect(func(event: Dictionary): _events.append(event))
	_start(game)
	var spawn_id := SpawnRequest.make_id(1, 0, 0)
	var ref := game.session.spawner().actor_for(spawn_id)
	for tick: int in 30:
		if not ref.is_none():
			break
		game.step()
		ref = game.session.spawner().actor_for(spawn_id)
	assert_false(ref.is_none())
	if ref.is_none():
		return
	assert_true(_strike(game, game._player, ref))
	game.step()
	assert_true(stager.altered)
	var rewards := _rewarded(game)
	assert_eq(rewards.size(), 1)
	if rewards.is_empty():
		return
	var receipt: Dictionary = rewards[0]
	var key := RewardEntitlementKey.create(&"char_1", game.session.attempt_id(), spawn_id)
	var rolled := V101CurrencyRoll.roll(V101W2EquipmentRewards.group_for_enemy(&"grunt"),
		int(_row(game).run_seed), key, 10000)
	assert_eq(receipt.wallet_credit.gold, rolled.gold, "Public event retains existing accepted-delta clamp.")
	assert_eq(receipt.wallet_credit.cogs, rolled.cogs)
	assert_eq(_facts(game).get("direct_gold"), rolled.gold)
	assert_eq(_facts(game).get("direct_cogs"), rolled.cogs)
	assert_false(_facts(game).get("currency_complete", true))
	assert_true(_row(game).reward_claim_ids.has(key.to_string_key()))
