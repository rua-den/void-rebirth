extends "res://tests/scenarios/V101_LOOP_AREA_LIVE/live_area_rig.gd"

const RUST: StringName = &"area_06"
const ABBEY: StringName = &"area_05"


## Seeds a legal Rank I profile at the prior boss boundary; combat and all subsequent
## progress pass through the actual product scene and its durable reward route.
static func _rank_one(row: Dictionary, level: int, abbess_cleared: bool) -> void:
	_both_cleared(row)
	var world: Dictionary = row["world_progress"]
	world["area_unlocks"].append_array(["area_03", "area_04", "area_05"])
	world["areas"]["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"]["area_04"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}
	world["areas"]["area_05"] = {"next_wave": 21, "cleared": abbess_cleared, "boss_clears": 1 if abbess_cleared else 0}
	if abbess_cleared and level >= 50:
		world["area_unlocks"].append("area_06")
	row["class_id"] = "warrior"
	row["rank_id"] = "rank_1"
	row["level"] = level
	var points := AttributeAllocation.earned_for(level, AttributeAllocation.RANK_1)
	row["earned_attribute_points"] = points
	row["unspent_attribute_points"] = points
	row["skill_points"] = level - 30 + 1 + (1 if abbess_cleared else 0)

func _seed_frontier(game: MvpGame, wave: int) -> MvpGame:
	var candidate := game._v101.snapshot()
	var selected := String(game._v101.selected_id())
	candidate["characters"][selected]["world_progress"]["areas"]["area_06"]["next_wave"] = wave
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open()


func test_abbess_clear_unlocks_rust_and_retry_reopen_preserves_earlier_world() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _rank_one.bind(50, false))
	assert_false(game.loop.gate_open(RUST))
	assert_eq(_card(game, "area_06").get("lock_reason"), "Defeat Abbess of Tides")
	assert_false(game.select_area(RUST).accepted)
	assert_eq(_card(game, "area_07"), {})
	assert_true(game.select_area(ABBEY).accepted)
	_start(game)
	assert_eq(game.director.run.wave, 21)
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_05")))
	assert_true(game.return_to_menu().accepted)
	assert_true(_card(game, "area_06").get("selectable", false))
	assert_has(_stored(game)["world_progress"]["area_unlocks"], "area_06")
	var before := _area(game, "area_05")
	assert_true(game.select_area(RUST).accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [RUST, 1, false])
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_06"]["next_wave"]) == 2))
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 2))
	_die(game)
	var attempt := game.director.run.attempt_id
	assert_true(game.retry().accepted)
	assert_gt(game.director.run.attempt_id, attempt)
	assert_eq([game.director.run.area_id, game.director.run.wave], [RUST, 2])
	assert_true(game.return_to_menu().accepted)
	_close(game)
	game = _open()
	assert_eq(game.selected_area_id, RUST)
	assert_eq(_area(game, "area_06")["next_wave"], 2)
	assert_eq(_area(game, "area_05"), before)
	assert_true(game.select_area(ABBEY).accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [ABBEY, 15, true])


func test_rust_miniboss_once_final_boss_only_clears_and_farm_excludes_miniboss() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _rank_one.bind(50, true))
	game = _seed_frontier(game, 10)
	assert_true(game.select_area(RUST).accepted)
	_start(game)
	var spawns: Dictionary = {}
	for _tick: int in 3000:
		for actor: CombatantSnapshot in game.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == &"iron_bailiff":
				spawns[actor.actor.actor.actor_id] = true
		if int(game._v101.loop_world()["areas"]["area_06"]["next_wave"]) == 11:
			break
		_kill_enemies(game)
		game.step()
	assert_eq(spawns.size(), 1)
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(9), 2)
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(10), 3)
	assert_eq(_area(game, "area_06"), {"next_wave": 11, "cleared": false, "boss_clears": 0})
	assert_true(game.return_to_menu().accepted)
	assert_false(game.start_boss_rematch(game._v101.revision()).accepted)
	game = _seed_frontier(game, 21)
	assert_true(game.select_area(RUST).accepted)
	_start(game)
	assert_eq([game.director.run.wave, game.director.run.is_boss_wave()], [21, true])
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_06")))
	assert_eq(_area(game, "area_06"), {"next_wave": 21, "cleared": true, "boss_clears": 1})
	assert_does_not_have(_stored(game)["world_progress"]["area_unlocks"], "area_07")
	assert_true(game.return_to_menu().accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_06"]["boss_clears"]) == 2))
	assert_true(game.return_to_menu().accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [RUST, 15, true])
	assert_does_not_have(AreaCatalog.shared().farm_counts(RUST).keys(), &"iron_bailiff")
	assert_has(AreaCatalog.shared().farm_counts(RUST).keys(), &"turret")
	assert_eq(AreaCatalog.shared().find(RUST).item_tier_at_wave(15), 3)
