extends GutTest
## Area 01 boss clear unlocks Area 02 at level 10, Area 02 unlocks Area 03 at level 20; farm in
## each, death and restart, all over the live catalog.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/live_rig.gd")
const OK := WorldSelectionService.Result.OK

var _rig: Rig


func after_each() -> void:
	if _rig != null and _rig.director != null:
		_rig.leave()
	_rig = null


func _block(unlocks: Array, area_01_cleared: bool, next_wave: int) -> Dictionary:
	var block := WorldProgressionState.initial_wire()
	block["area_unlocks"] = unlocks
	block["areas"]["area_01"] = {"next_wave": next_wave, "cleared": area_01_cleared,
		"boss_clears": 1 if area_01_cleared else 0}
	block["foundation_complete"] = area_01_cleared
	return block


func _cleared(area_id: StringName) -> bool:
	return _rig.state.is_cleared(area_id)


## Runs the area's conquest to its boss clear and on into its own farm wave.
func _conquer_then_farm(area_id: StringName, final_wave: int, farm_wave: int, repeat_ticks: int) -> void:
	assert_true(_rig.run(func() -> bool: return _cleared(area_id)), "%s cleared" % area_id)
	assert_eq(_rig.conquests.back(), area_id)
	assert_eq(_rig.state.area_progress(area_id), {"next_wave": final_wave, "cleared": true, "boss_clears": 1})
	var farming := func() -> bool:
		return _rig.director.run.farm and _rig.director.run.phase == ConquestRun.Phase.WAVE
	assert_true(_rig.run(farming), "into farm")
	assert_eq([_rig.director.run.wave, _rig.director.run.cycle], [farm_wave, 1])
	assert_true(_rig.run(func() -> bool: return _rig.director.run.phase == ConquestRun.Phase.INTERMISSION))
	assert_eq(_rig.director.run.intermission_left, repeat_ticks)
	assert_eq(int(_rig.state.area_progress(area_id)["boss_clears"]), 1)


func test_full_area_loop_through_service_director_and_content() -> void:
	_rig = Rig.new(_block(["area_01"], false, 30))
	_rig.level = 10
	assert_eq(_rig.enter(&"area_02"), WorldSelectionService.Result.LOCKED_AREA)
	assert_eq(_rig.enter(&"area_01"), OK)
	assert_eq([_rig.director.run.wave, _rig.director.run.area_id], [30, &"area_01"])
	_conquer_then_farm(&"area_01", 30, 20, WaveFixture.FARM_INTERMISSION_TICKS)
	assert_true(_rig.state.contains(&"area_02"))
	assert_false(_rig.state.contains(&"area_03"))
	_rig.leave()

	assert_eq(_rig.enter(&"area_02"), OK)
	assert_eq([_rig.director.run.wave, _rig.director.run.final_wave], [1, 21])
	_rig.cleared_waves.clear()
	assert_true(_rig.run(func() -> bool: return _rig.cleared_waves.size() == 3))
	_rig.kill_player()
	assert_true(_rig.director.is_failed())
	_rig.restart()
	assert_eq(_rig.director.run.wave, _rig.cleared_waves.back(), "retry replays the run's wave")
	_conquer_then_farm(&"area_02", 21, 15, WaveFixture.FARM_INTERMISSION_TICKS)
	# Only a replayed, a boss or a farm wave is left unrecorded; the boss clear itself counts.
	assert_eq(_rig.rejected, [30, 20, 3, 21, 15])
	assert_false(_rig.state.contains(&"area_03"), "level 10 does not open Area 03")
	_rig.leave()
	assert_eq(_rig.enter(&"area_03"), WorldSelectionService.Result.LOCKED_AREA)

	_rig.level = 20
	assert_eq(_rig.enter(&"area_03"), OK)
	_conquer_then_farm(&"area_03", 21, 15, WaveFixture.FARM_INTERMISSION_TICKS)
	_rig.leave()

	for case: Array in [[&"area_01", 20], [&"area_02", 15], [&"area_03", 15]]:
		assert_eq(_rig.enter(case[0], true), OK)
		assert_eq([_rig.director.run.farm, _rig.director.run.wave, _rig.director.run.area_id],
			[true, case[1], case[0]])
		_rig.kill_player()
		assert_true(_rig.director.is_failed())
		_rig.restart()
		assert_eq([_rig.director.run.farm, _rig.director.run.wave], [true, case[1]])
		_rig.leave()

	# A later attempt on a cleared area goes straight to its boss and records nothing new.
	assert_eq(_rig.enter(&"area_02"), OK)
	assert_eq(_rig.director.run.wave, 21)
	assert_eq(_rig.errors, PackedStringArray())


func test_saved_unlock_is_kept_and_the_level_gate_still_applies() -> void:
	_rig = Rig.new(_block(["area_01", "area_02"], true, 30))
	_rig.level = 9
	assert_eq(_rig.enter(&"area_02"), WorldSelectionService.Result.LEVEL_GATE)
	assert_true(_rig.state.contains(&"area_02"))
	_rig.level = 10
	assert_eq(_rig.enter(&"area_02"), OK)
	assert_eq(_rig.errors, PackedStringArray())


func test_live_catalog_plays_populated_areas_with_their_own_waves_and_bosses() -> void:
	var catalog := AreaCatalog.live()
	var rows: Array = []
	for area: AreaDefinition in catalog.areas:
		if area.playable:
			rows.append([area.id, area.unlock_min_level, area.final_wave, area.farm_wave, area.boss_display_name])
	assert_eq(rows, [[&"area_01", 1, 30, 20, "Hollow Warden"], [&"area_02", 10, 21, 15, "Mire Matron"],
		[&"area_03", 20, 21, 15, "Quarry Colossus"], [&"area_04", 30, 21, 15, "Ember Khan"],
		[&"area_05", 40, 21, 15, "Abbess of Tides"], [&"area_06", 50, 21, 15, "Gearwright"],
		[&"area_07", 60, 21, 15, "Weeping Stag"], [&"area_08", 70, 21, 15, "Herald of the Void"]])
	for id: StringName in [&"hollow_warden", &"mire_matron", &"quarry_colossus", &"ember_khan", &"abbess_of_tides", &"gearwright", &"weeping_stag", &"herald_of_the_void"]:
		assert_true(AutoSkillPolicy.is_boss(id), String(id))
		assert_ne(AreaCatalog.boss_display_name(id), "")
	assert_false(AutoSkillPolicy.is_boss(&"brute"))
