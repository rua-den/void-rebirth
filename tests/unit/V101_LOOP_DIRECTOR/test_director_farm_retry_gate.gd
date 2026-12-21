extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas() -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 30, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": false, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func _after_clear(director: Director) -> State:
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_01", false, 10))
	var cleared: State.Result = director.transition(started.state, State.Event.event(State.EventType.CONQUEST_COMPLETED))
	assert_eq(cleared.state.mode, State.Mode.ADVANCE_BANNER)
	return cleared.state

func _retry(director: Director, state: State) -> State:
	var died: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_true(died.accepted)
	assert_eq(died.state.mode, State.Mode.RETRY_COUNTDOWN)
	var resumed: State.Result = director.transition(died.state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
	assert_true(resumed.accepted)
	assert_eq(resumed.state.mode, State.Mode.FARM)
	return resumed.state

func _kinds(result: State.Result) -> Array:
	var kinds := []
	for effect in result.effects:
		kinds.append(effect.kind)
	return kinds

func test_t6_expired_banner_farm_death_retry_keeps_go_target_until_boundary() -> void:
	var director := Director.new(_areas(), {"auto_advance": false})
	var banner := _after_clear(director)
	var expired: State.Result = director.transition(banner, State.Event.ticks(State.EventType.BANNER_TICK, 600))
	assert_eq(expired.state.mode, State.Mode.FARM)
	var farm := _retry(director, expired.state)
	var go: State.Result = director.transition(farm, State.Event.event(State.EventType.GO))
	assert_true(go.accepted, "GO after retry: %s" % go.reason)
	assert_eq(go.state.mode, State.Mode.FARM, "GO alone must not leave Farm")
	assert_eq(go.state.area_id, &"area_01")
	var boundary: State.Result = director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.CONQUEST)
	assert_eq(boundary.state.area_id, &"area_02")
	assert_eq(boundary.state.wave, 1)
	assert_true(&"start_conquest" in _kinds(boundary))

func test_death_during_active_banner_still_cancels_go_target() -> void:
	var director := Director.new(_areas(), {"auto_advance": false})
	var banner := _after_clear(director)
	var farm := _retry(director, banner)
	assert_eq(farm.banner_to, &"")
	var go: State.Result = director.transition(farm, State.Event.event(State.EventType.GO))
	assert_false(go.accepted)
	assert_eq(go.reason, &"advance_gate")

func test_go_is_rejected_while_retry_countdown_is_running() -> void:
	var director := Director.new(_areas(), {"auto_advance": false})
	var expired: State.Result = director.transition(_after_clear(director), State.Event.ticks(State.EventType.BANNER_TICK, 600))
	var died: State.Result = director.transition(expired.state, State.Event.event(State.EventType.PLAYER_DIED))
	var go: State.Result = director.transition(died.state, State.Event.event(State.EventType.GO))
	assert_false(go.accepted)

func _farm_below_gate(director: Director) -> State:
	return director.transition(State.new(), State.Event.start(&"area_01", true, 9)).state

func _owed_banner(director: Director, state: State) -> void:
	var boundary: State.Result = director.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_true(boundary.accepted)
	assert_eq(boundary.state.mode, State.Mode.ADVANCE_BANNER)
	assert_eq(boundary.state.banner_to, &"area_02")
	assert_true(&"advance_banner" in _kinds(boundary))

func test_gate_reached_by_level_during_countdown_is_not_missed() -> void:
	var director := Director.new(_areas())
	var died: State.Result = director.transition(_farm_below_gate(director), State.Event.event(State.EventType.PLAYER_DIED))
	var leveled := State.Event.ticks(State.EventType.RETRY_TICK, 90)
	leveled.level = 10
	var mid: State.Result = director.transition(died.state, leveled)
	assert_eq(mid.state.mode, State.Mode.RETRY_COUNTDOWN)
	var resumed: State.Result = director.transition(mid.state, State.Event.ticks(State.EventType.RETRY_TICK, 90))
	assert_eq(resumed.state.mode, State.Mode.FARM)
	_owed_banner(director, resumed.state)

func test_gate_reached_on_final_retry_tick_or_death_event_is_not_missed() -> void:
	var director := Director.new(_areas())
	var late := State.Event.ticks(State.EventType.RETRY_TICK, 180)
	late.level = 10
	var died: State.Result = director.transition(_farm_below_gate(director), State.Event.event(State.EventType.PLAYER_DIED))
	_owed_banner(director, director.transition(died.state, late).state)
	var fatal := State.Event.event(State.EventType.PLAYER_DIED)
	fatal.level = 10
	var fatal_result: State.Result = director.transition(_farm_below_gate(director), fatal)
	assert_eq(fatal_result.state.mode, State.Mode.RETRY_COUNTDOWN)
	_owed_banner(director, director.transition(fatal_result.state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state)

func test_gate_reached_by_unlock_fact_during_countdown_is_not_missed() -> void:
	var areas := _areas()
	areas[&"area_02"].unlocked = false
	var director := Director.new(areas)
	var state := director.transition(State.new(), State.Event.start(&"area_01", true, 10)).state
	var died: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	var unlock := State.Event.ticks(State.EventType.RETRY_TICK, 180)
	unlock.progression = {&"area_02": {"unlocked": true}}
	_owed_banner(director, director.transition(died.state, unlock).state)

func test_gate_reached_during_countdown_allows_go_then_advances_at_boundary() -> void:
	var director := Director.new(_areas(), {"auto_advance": false})
	var died: State.Result = director.transition(_farm_below_gate(director), State.Event.event(State.EventType.PLAYER_DIED))
	var late := State.Event.ticks(State.EventType.RETRY_TICK, 180)
	late.level = 10
	var farm: State.Result = director.transition(died.state, late)
	var go: State.Result = director.transition(farm.state, State.Event.event(State.EventType.GO))
	assert_true(go.accepted)
	assert_eq(go.state.mode, State.Mode.FARM)
	var boundary: State.Result = director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.CONQUEST)
	assert_eq(boundary.state.area_id, &"area_02")

func test_no_gate_no_banner_when_countdown_facts_stay_below_band() -> void:
	var director := Director.new(_areas())
	var died: State.Result = director.transition(_farm_below_gate(director), State.Event.event(State.EventType.PLAYER_DIED))
	var tick := State.Event.ticks(State.EventType.RETRY_TICK, 180)
	tick.level = 9
	var farm: State.Result = director.transition(died.state, tick)
	assert_eq(farm.state.banner_to, &"")
	var boundary: State.Result = director.transition(farm.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.FARM)
	assert_false(&"advance_banner" in _kinds(boundary))

func test_already_eligible_farm_start_does_not_gain_a_banner_from_retry() -> void:
	var director := Director.new(_areas())
	var state := director.transition(State.new(), State.Event.start(&"area_01", true, 10)).state
	var farm := _retry(director, state)
	assert_eq(farm.banner_to, &"")
	var boundary: State.Result = director.transition(farm, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.FARM)
