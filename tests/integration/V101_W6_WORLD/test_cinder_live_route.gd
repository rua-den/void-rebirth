extends "res://tests/scenarios/V101_LOOP_AREA_LIVE/live_area_rig.gd"

const CINDER: StringName = &"area_04"


static func _quarry_cleared(row: Dictionary) -> void:
	_both_cleared(row)
	row["world_progress"]["area_unlocks"].append("area_03")
	row["world_progress"]["areas"]["area_03"] = {"next_wave": 21, "cleared": true, "boss_clears": 1}


func _promote(game: MvpGame) -> void:
	var offer := game.request_first_advancement(game._v101.selected_id(), &"warrior", game._v101.revision())
	assert_true(offer.accepted, str(offer))
	assert_true(game.confirm_first_advancement(offer.get("action_id", 0)).accepted, game.last_message)


func _seed_frontier(game: MvpGame, wave: int) -> MvpGame:
	var candidate := game._v101.snapshot()
	var selected := String(game._v101.selected_id())
	candidate["characters"][selected]["world_progress"]["areas"]["area_04"]["next_wave"] = wave
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	_close(game)
	return _open()


func test_promotion_updates_live_gate_entry_retry_and_cold_selection() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _quarry_cleared)
	assert_false(game.select_area(CINDER).accepted)
	assert_false(game.loop.gate_open(CINDER))
	assert_eq(_card(game, "area_04").get("lock_reason"), "Reach Rank I")
	_promote(game)
	assert_true(game.loop.gate_open(CINDER))
	assert_true(_card(game, "area_04").get("selectable", false))
	assert_has(_stored(game)["world_progress"]["area_unlocks"], "area_04")
	assert_true(game.select_area(CINDER).accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [CINDER, 1, false])
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_04"]["next_wave"]) == 2))
	assert_true(_win_until(game, func() -> bool: return game.director.run.wave == 2))
	_die(game)
	var failed_attempt := game.director.run.attempt_id
	assert_true(game.retry().accepted)
	assert_gt(game.director.run.attempt_id, failed_attempt)
	assert_eq([game.director.run.area_id, game.director.run.wave], [CINDER, 2])
	assert_true(game.return_to_menu().accepted)
	_close(game)
	game = _open()
	assert_eq(game.selected_area_id, CINDER)
	assert_eq(_area(game, "area_04")["next_wave"], 2)
	assert_true(game.select_area(&"area_01").accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.farm], [&"area_01", true])


func test_miniboss_advances_frontier_boss_clears_and_farm_uses_wave_fifteen() -> void:
	if not _guard():
		return
	var game := _fresh(null, 30, _quarry_cleared)
	_promote(game)
	game = _seed_frontier(game, 10)
	assert_true(game.select_area(CINDER).accepted)
	_start(game)
	var miniboss_spawns: Dictionary = {}
	for _tick: int in 2500:
		for actor: CombatantSnapshot in game.snapshot().actors:
			if actor.team == Combatant.Team.ENEMY and actor.actor.definition_id == &"coal_warden":
				miniboss_spawns[actor.actor.actor.actor_id] = true
		if int(game._v101.loop_world()["areas"]["area_04"]["next_wave"]) == 11:
			break
		_kill_enemies(game)
		game.step()
	assert_eq(miniboss_spawns.size(), 1)
	assert_eq(_area(game, "area_04"), {"next_wave": 11, "cleared": false, "boss_clears": 0})
	assert_true(game.return_to_menu().accepted)
	assert_false(game.start_boss_rematch(game._v101.revision()).accepted)
	game = _seed_frontier(game, 21)
	assert_true(game.select_area(CINDER).accepted)
	_start(game)
	assert_eq([game.director.run.wave, game.director.run.is_boss_wave()], [21, true])
	assert_true(_win_until(game, func() -> bool: return _cleared(game, "area_04")))
	assert_eq(_area(game, "area_04"), {"next_wave": 21, "cleared": true, "boss_clears": 1})
	assert_does_not_have(game._v101.loop_world()["area_unlocks"], "area_05")
	assert_true(game.return_to_menu().accepted)
	assert_true(game.start_boss_rematch(game._v101.revision()).accepted)
	assert_eq([game.director.run.area_id, game.director.run.wave], [CINDER, 21])
	assert_true(_win_until(game, func() -> bool: return int(game._v101.loop_world()["areas"]["area_04"]["boss_clears"]) == 2))
	assert_true(game.return_to_menu().accepted)
	_start(game)
	assert_eq([game.director.run.area_id, game.director.run.wave, game.director.run.farm], [CINDER, 15, true])
