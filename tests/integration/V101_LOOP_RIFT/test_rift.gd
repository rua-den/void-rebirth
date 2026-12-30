extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
const Rules = preload("res://game/application/composition/v101_rift.gd")
const Content = preload("res://game/application/composition/v101_rift_content.gd")


func _open(_catalog: WorldCatalog = null) -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	var opened := game.initialize()
	assert_true(opened.has_profile(), opened.diagnostics.summary())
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


func test_rules() -> void:
	var row := {"character_id": "char_1", "run_seed": 77, "rift": Rules.initial()}
	row = row.duplicate(true)
	var content := Content.new(row, 1)
	var run := ConquestRun.new()
	run.final_wave = 10
	var bosses := {}
	for floor_id: int in range(1, 81):
		run.wave = 1 + (floor_id - 1) % 10
		run.cycle = floori((floor_id - 1) / 10.0)
		var wave := content.entries(run, RandomNumberGenerator.new())
		if floor_id % 10 == 0:
			assert_eq(wave.size(), 1)
			bosses[wave.front().profile_id] = true
		else:
			assert_eq(wave.size(), 32)
			var grunt := content._spawn(&"grunt", Vector2.ZERO, 1)
			assert_eq(grunt.profile.base.max_hp, roundi(880 * (1 + (floor_id - 1) * 0.06)))
			assert_eq(grunt.profile.base.physical_atk, roundi(82 * (1 + (floor_id - 1) * 0.04)))
	assert_eq(bosses.size(), 8)


func test_ten_floors() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	var before := _row(game)
	var rng := game._loot_rng.state
	assert_false(game.start_rift(11, game._v101.revision()).accepted)
	assert_true(game.start_rift(1, game._v101.revision()).accepted, game.last_message)
	assert_eq(_stored_row(game).rift.runs, 1)
	assert_true(_win_until(game, func() -> bool: return game._rift == null or game._rift.floor_id == 11, 12000), game.last_message)
	var row := _row(game)
	assert_eq(row.rift.best_floor, 10)
	assert_eq(int(row.wallet.cogs) - int(before.wallet.cogs), 45)
	assert_eq(row.inventory.size(), before.inventory.size() + 1)
	assert_eq(game._v101.item(StringName(row.inventory.back())).quality_id(), &"silver")
	for key: String in ["exp", "mastery_by_family", "loop", "world_progress", "reward_claim_ids", "attempt_counter"]:
		assert_eq(row[key], before[key], key)
	assert_eq(row.wallet.gold, before.wallet.gold)
	assert_eq(game._loot_rng.state, rng)
	assert_true(game.return_to_menu().accepted)
	game = _reopen(game)
	assert_eq(game.get_read_model().rift.starts, [1, 11])


func test_launch_and_clear_are_durable_or_rejected() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	var revision := game._v101.revision()
	_block_saves()
	assert_false(game.start_rift(1, revision).accepted)
	assert_eq(_row(game).rift.runs, 0)
	assert_false(game.session.is_running())
	_unblock_saves()
	assert_true(game.start_rift(1, revision).accepted)
	_block_saves()
	assert_true(_win_until(game, func() -> bool: return game.app_state == MvpGame.AppState.MENU))
	_unblock_saves()
	assert_eq(_row(game).rift.best_floor, 0)
	game = _reopen(game)
	assert_eq(_row(game).rift.runs, 1)
	assert_eq(_row(game).rift.best_floor, 0)
	assert_eq(int(_row(game).wallet.cogs), 0)
	assert_false(game.retry().accepted)


func test_death_in_transition_keeps_only_completed_rewards() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return game.director.run.phase == ConquestRun.Phase.INTERMISSION))
	assert_eq(game.director.run.intermission_left, 120)
	var player := game._player
	assert_true(_strike(game, ActorRef.create(player.generation, 999999), player))
	game.step()
	assert_eq(game.app_state, MvpGame.AppState.MENU)
	assert_eq(game.selected_area_id, &"area_08")
	assert_false(game.retry().accepted)
	assert_eq(_stored_row(game).rift.best_floor, 1)
	assert_eq(int(_stored_row(game).wallet.cogs), 2)
	_start(game)
	assert_true(game.director.run.farm)
	assert_true(game.session.spawner().elites.enabled)


func test_full_pack_blocks_reentry_until_exact_reward_is_claimed() -> void:
	if not _guard():
		return
	var game := _boot(30, _herald)
	var data := game._v101.snapshot()
	while data.characters.char_1.inventory.size() < V101ProfileItems.PACK_CAPACITY:
		var id := "item_%d" % int(data.next_item_counter)
		var copy: Dictionary = data.item_instances.item_2.duplicate(true)
		copy.instance_id = id
		data.item_instances[id] = copy
		data.characters.char_1.inventory.append(id)
		data.next_item_counter = int(data.next_item_counter) + 1
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(data)).succeeded())
	game = _reopen(game)
	game.configure_stop_on_full_pack(true)
	assert_true(game.start_rift(1, game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return game.app_state == MvpGame.AppState.MENU, 12000))
	assert_false(game.get_simulation_dashboard_model().farm_pack_hold)
	var pending: Dictionary = _row(game).rift.pending
	assert_false(pending.is_empty())
	if pending.is_empty():
		return
	game = _reopen(game)
	assert_false(game.start_rift(1, game._v101.revision()).accepted)
	assert_false(game.claim_rift(game._v101.revision()).accepted)
	assert_true(game.transfer_stash(&"item_2", true, game._v101.revision()).accepted)
	assert_true(game.claim_rift(game._v101.revision()).accepted)
	assert_false(game.claim_rift(game._v101.revision()).accepted)
	var item: Dictionary = game._v101.snapshot().item_instances[_row(game).inventory.back()]
	assert_eq(item.template_id, pending.template_id)
	assert_eq(item.main_stats, pending.main)
	assert_eq(item.affixes, pending.affixes)


func test_offline_rank_one_level_preserves_skill_ledger_on_reopen() -> void:
	if not _guard():
		return
	var game := _boot(30, func(row: Dictionary):
		_herald(row)
		for i: int in 5:
			V101ProfileRuntime.Offline.record(row.offline, "area_08", [10000000, 92, 21], 2580))
	var before := _row(game)
	game._v101.offline.utc_now = func(): return 1900000000
	assert_true(game.request_quit_checkpoint().succeeded())
	_close(game)
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	game = MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	assert_true(game.host_loop())
	runtime.offline.utc_now = func(): return 1900003600
	assert_true(game.initialize().has_profile())
	var after := _stored_row(game)
	assert_gt(after.level, before.level)
	assert_eq(after.skill_points - before.skill_points, after.level - before.level)
	assert_eq(_row(game), after)
	game = _reopen(game)
	assert_eq(_stored_row(game), after)
	assert_false(game.take_away_summary().has("xp"))
