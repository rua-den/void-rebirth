extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas() -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func _effect_kinds(result: State.Result) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for effect in result.effects:
		kinds.append(effect.kind)
	return kinds

func test_500_accepted_continuous_farm_cycles_and_retries() -> void:
	var director := Director.new(_areas(), {"retry_limit": 2, "auto_retry": true})
	var state := State.new()
	var accepted_count := 0
	var signature: Array = []
	var started: State.Result = director.transition(state, State.Event.start(&"area_01", true, 1))
	assert_true(started.accepted)
	state = started.state
	accepted_count += 1
	while accepted_count < 499:
		var result: State.Result
		if state.mode == State.Mode.FARM and accepted_count % 7 == 0:
			result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
		else:
			result = director.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
		assert_true(result.accepted)
		state = result.state
		signature.append([state.mode, state.area_id, state.cycle, _effect_kinds(result)])
		accepted_count += 1
		if state.mode == State.Mode.RETRY_COUNTDOWN:
			result = director.transition(state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
			assert_true(result.accepted)
			state = result.state
			signature.append([state.mode, state.area_id, state.cycle, _effect_kinds(result)])
			accepted_count += 1
	if accepted_count == 499:
		var final_result: State.Result
		if state.mode == State.Mode.RETRY_COUNTDOWN:
			final_result = director.transition(state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
		else:
			final_result = director.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
		assert_true(final_result.accepted)
		state = final_result.state
		accepted_count += 1
	assert_eq(accepted_count, 500)
	assert_eq(state.mode, State.Mode.FARM)
	assert_true(state.cycle > 1)
	assert_false(signature.is_empty())

func test_continuous_sequence_is_deterministic() -> void:
	assert_eq(_run_sequence(), _run_sequence())

func _run_sequence() -> Array:
	var director := Director.new(_areas(), {"retry_limit": 2, "auto_retry": true})
	var state := State.new()
	var log: Array = []
	var started: State.Result = director.transition(state, State.Event.start(&"area_01", true, 1))
	state = started.state
	log.append([state.mode, state.area_id, state.cycle])
	for _index in range(20):
		var died: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
		state = died.state
		log.append([state.mode, state.area_id, state.retry_ticks_left])
		var retried: State.Result = director.transition(state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
		state = retried.state
		log.append([state.mode, state.area_id, state.cycle])
		var cycle: State.Result = director.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
		state = cycle.state
		log.append([state.mode, state.area_id, state.cycle])
	return log

func test_return_to_menu_is_the_explicit_menu_transition() -> void:
	var director := Director.new(_areas())
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_01", true, 1))
	var menu: State.Result = director.transition(started.state, State.Event.event(State.EventType.RETURN_TO_MENU))
	assert_true(menu.accepted)
	assert_eq(menu.state.mode, State.Mode.IDLE_MENU)
	assert_true(_effect_kinds(menu).has(&"return_to_menu"))

func test_return_to_menu_clears_pause_before_farm_reentry() -> void:
	var director := Director.new(_areas())
	var started := director.transition(State.new(), State.Event.start(&"area_01", true, 1)).state
	var paused := director.transition(started, State.Event.event(State.EventType.PAUSE)).state
	assert_true(paused.paused)
	var menu := director.transition(paused, State.Event.event(State.EventType.RETURN_TO_MENU)).state
	assert_false(menu.paused)
	var restarted := director.transition(menu, State.Event.start(&"area_01", true, 1)).state
	assert_false(restarted.paused)
