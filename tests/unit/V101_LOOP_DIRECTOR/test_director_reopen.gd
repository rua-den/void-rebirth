extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas() -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 12, "final_wave": 30, "farm_wave": 20, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": true, "next_wave": 7, "final_wave": 21, "farm_wave": 15, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func test_reopen_projects_each_persisted_mode_and_values() -> void:
	var director := Director.new(_areas())
	var cases := [[&"IDLE_MENU", &"area_02", 10, 0, 0], [&"CONQUEST", &"area_01", 12, 2, 12], [&"FARM", &"area_02", 10, 3, 15], [&"BOSS_REMATCH", &"area_02", 10, 4, 21]]
	for item in cases:
		var restored: State = director.reopen(item[0], item[1], item[2], item[3])
		assert_eq(restored.mode_name(), item[0])
		assert_eq(restored.area_id, item[1])
		assert_eq(restored.wave, item[4])
		assert_eq(restored.level, item[2])
		assert_eq(restored.death_streak, item[3])

func test_reopen_does_not_rederive_progress_from_area_rows() -> void:
	var director := Director.new(_areas())
	var restored: State = director.reopen(&"CONQUEST", &"area_01", 12, 2)
	var next: State.Result = director.transition(restored, State.Event.event(State.EventType.WAVE_COMPLETED, &"area_01", 12))
	assert_eq(restored.mode, State.Mode.CONQUEST)
	assert_eq(restored.wave, 12)
	assert_eq(next.state.wave, 13)

func test_reopen_farm_and_rematch_remain_their_modes() -> void:
	var director := Director.new(_areas())
	var farm: State = director.reopen(&"FARM", &"area_02", 10, 1)
	var rematch: State = director.reopen(&"BOSS_REMATCH", &"area_02", 10, 1)
	assert_eq(farm.mode, State.Mode.FARM)
	assert_eq(rematch.mode, State.Mode.BOSS_REMATCH)
	assert_eq(farm.wave, 15)
