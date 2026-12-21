extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas() -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func _state(mode: State.Mode, area: StringName = &"area_01", wave: int = 1) -> State:
	var value := State.new()
	value.mode = mode
	value.area_id = area
	value.wave = wave
	value.cycle = 1
	value.level = 20
	return value

func test_t1_t2_t3_start_and_wave_progression_guards() -> void:
	var director := Director.new(_areas())
	var start: State.Result = director.transition(State.new(), State.Event.start(&"area_01", false, 20))
	assert_true(start.accepted)
	assert_eq(start.state.mode, State.Mode.CONQUEST)
	var next: State.Result = director.transition(start.state, State.Event.event(State.EventType.WAVE_COMPLETED, &"area_01", 1))
	assert_eq(next.state.wave, 2)
	var boss: State.Result = director.transition(_state(State.Mode.CONQUEST, &"area_01", 29), State.Event.event(State.EventType.WAVE_COMPLETED, &"area_01", 29))
	assert_eq(boss.state.mode, State.Mode.BOSS)
	assert_false(director.transition(_state(State.Mode.FARM), State.Event.start(&"area_01", false, 20)).accepted)
	assert_false(director.transition(_state(State.Mode.FARM), State.Event.event(State.EventType.WAVE_COMPLETED)).accepted)

func test_t4_t5_t6_t7_banner_and_checkpoint_paths() -> void:
	var director := Director.new(_areas(), {"auto_advance": true})
	var banner: State.Result = director.transition(_state(State.Mode.BOSS, &"area_01", 30), State.Event.event(State.EventType.CONQUEST_COMPLETED))
	assert_eq(banner.state.mode, State.Mode.ADVANCE_BANNER)
	assert_eq(director.transition(banner.state, State.Event.event(State.EventType.CHECKPOINT_FAILED)).state.mode, State.Mode.FARM)
	var go: State.Result = director.transition(banner.state, State.Event.event(State.EventType.GO))
	assert_true(go.accepted)
	assert_eq(director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED)).state.mode, State.Mode.CONQUEST)
	assert_false(director.transition(go.state, State.Event.event(State.EventType.GO)).accepted)

func test_t4_uses_fresh_level_and_post_clear_facts_without_mutating_catalog() -> void:
	var areas := _areas()
	areas[&"area_02"].cleared = false
	var director := Director.new(areas)
	var state := _state(State.Mode.BOSS, &"area_01", 30)
	state.level = 1
	var clear := State.Event.authoritative({&"area_01": {"cleared": true}, &"area_02": {"unlocked": true, "cleared": false, "requires": &"area_01", "band_start": 10}}, 10)
	var result: State.Result = director.transition(state, clear)
	assert_true(result.accepted)
	assert_eq(result.state.level, 10)
	assert_eq(result.state.mode, State.Mode.ADVANCE_BANNER)
	assert_false(areas[&"area_02"].cleared)

func test_progression_aliases_are_normalized_and_detached_without_overwriting_static_facts() -> void:
	var areas := _areas()
	var director := Director.new(areas)
	var state := _state(State.Mode.BOSS, &"area_01", 30)
	var payload := {"areas": {&"area_01": {"cleared": true, "final_wave": 1}, &"area_02": {"unlocked": true, "next_wave": 19, "band_start": 1}}}
	var result := director.transition(state, State.Event.authoritative(payload, 20))
	assert_true(result.accepted)
	assert_eq(result.state.progression_facts[&"area_02"]["next_wave"], 19)
	assert_eq(director.areas[&"area_02"]["final_wave"], 21)
	payload["areas"][&"area_02"]["next_wave"] = 2
	assert_eq(result.state.progression_facts[&"area_02"]["next_wave"], 19)
	result.state.progression_facts[&"area_02"]["next_wave"] = 3
	assert_eq(payload["areas"][&"area_02"]["next_wave"], 2)

func test_invalid_progression_is_rejected_without_state_or_effect_changes() -> void:
	var director := Director.new(_areas())
	var state := _state(State.Mode.BOSS, &"area_01", 30)
	var result := director.transition(state, State.Event.authoritative({"areas": {&"area_02": 7}}, 20))
	assert_false(result.accepted)
	assert_eq(result.reason, &"invalid_progression")
	assert_eq(result.state.to_dict(), state.to_dict())
	assert_eq(result.effects.size(), 0)

func test_terminal_wave_and_clear_pair_is_consumed_and_stale_pair_rejected() -> void:
	var director := Director.new(_areas())
	var state := _state(State.Mode.BOSS, &"area_01", 30)
	var pair := State.Event.event(State.EventType.WAVE_COMPLETED, &"area_01", 30)
	var clear := State.Event.event(State.EventType.CONQUEST_COMPLETED, &"area_01", 30)
	var result := director.transition_events(state, [pair, clear])
	assert_true(result.accepted)
	assert_eq(result.state.mode, State.Mode.ADVANCE_BANNER)
	var stale := State.Event.event(State.EventType.WAVE_COMPLETED, &"area_01", 29)
	var stale_result := director.transition_events(state, [stale, clear])
	assert_false(stale_result.accepted)
	assert_eq(stale_result.reason, &"stale_terminal_pair")

func test_t8_t9_t10_retry_modes_and_guards() -> void:
	var director := Director.new(_areas(), {"retry_limit": 1})
	var retry: State.Result = director.transition(_state(State.Mode.CONQUEST, &"area_03", 12), State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(retry.state.mode, State.Mode.RETRY_COUNTDOWN)
	assert_eq(retry.state.retry_ticks_left, 180)
	var resumed: State.Result = director.transition(retry.state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
	assert_eq(resumed.state.mode, State.Mode.CONQUEST)
	assert_eq(director.transition(resumed.state, State.Event.event(State.EventType.PLAYER_DIED)).state.mode, State.Mode.FARM)
	assert_false(director.transition(_state(State.Mode.CONQUEST), State.Event.ticks(State.EventType.RETRY_TICK, 180)).accepted)

func test_t11_t12_t13_farm_cycles_deaths_and_retry_reset() -> void:
	var director := Director.new(_areas())
	var farm := _state(State.Mode.FARM, &"area_02")
	var cycle: State.Result = director.transition(farm, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(cycle.state.cycle, 2)
	var death: State.Result = director.transition(cycle.state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(death.state.mode, State.Mode.RETRY_COUNTDOWN)
	var retry: State.Result = director.transition(death.state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
	assert_eq(retry.state.mode, State.Mode.FARM)
	var third: State.Result = director.transition(retry.state, State.Event.event(State.EventType.PLAYER_DIED))
	var after_third: State.Result = director.transition(third.state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
	assert_eq(after_third.state.mode, State.Mode.FARM)
	var fourth: State.Result = director.transition(after_third.state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(fourth.state.area_id, &"area_01")
	assert_eq(director.transition(fourth.state, State.Event.event(State.EventType.PLAYER_DIED)).state.mode, State.Mode.RETRY_COUNTDOWN)

func test_t14_t15_t16_menu_rematch_and_simultaneous_death_priority() -> void:
	var director := Director.new(_areas())
	var farm := _state(State.Mode.FARM)
	assert_eq(director.transition(farm, State.Event.event(State.EventType.RETURN_TO_MENU)).state.mode, State.Mode.IDLE_MENU)
	var rematch: State.Result = director.transition(farm, State.Event.event(State.EventType.BOSS_REMATCH, &"area_01"))
	assert_eq(rematch.state.mode, State.Mode.BOSS_REMATCH)
	assert_eq(director.transition(rematch.state, State.Event.event(State.EventType.PLAYER_DIED)).state.mode, State.Mode.FARM)
	var simultaneous: State.Result = director.transition_events(_state(State.Mode.BOSS, &"area_01", 30), [State.Event.event(State.EventType.CONQUEST_COMPLETED), State.Event.event(State.EventType.PLAYER_DIED)])
	assert_true(simultaneous.accepted)
	assert_eq(simultaneous.state.mode, State.Mode.RETRY_COUNTDOWN)

func test_all_event_guards_reject_incompatible_idle_inputs() -> void:
	var director := Director.new(_areas())
	for event_type in [State.EventType.WAVE_COMPLETED, State.EventType.CONQUEST_COMPLETED, State.EventType.PLAYER_DIED, State.EventType.RETRY_TICK, State.EventType.BANNER_TICK, State.EventType.GO, State.EventType.FARM_CYCLE_COMPLETED, State.EventType.BOSS_REMATCH, State.EventType.CHECKPOINT_FAILED]:
		var result: State.Result = director.transition(State.new(), State.Event.event(event_type))
		assert_false(result.accepted, "IDLE guard for %s" % event_type)

func test_mode_event_matrix_covers_every_mode_and_guard_path() -> void:
	var event_types := [State.EventType.START, State.EventType.WAVE_COMPLETED, State.EventType.CONQUEST_COMPLETED, State.EventType.PLAYER_DIED, State.EventType.RETRY_TICK, State.EventType.BANNER_TICK, State.EventType.GO, State.EventType.FARM_CYCLE_COMPLETED, State.EventType.RETURN_TO_MENU, State.EventType.BOSS_REMATCH, State.EventType.CHECKPOINT_FAILED, State.EventType.PAUSE, State.EventType.CONTINUE]
	var expected := {
		State.Mode.IDLE_MENU: [State.EventType.START, State.EventType.BOSS_REMATCH, State.EventType.PAUSE, State.EventType.CONTINUE],
		State.Mode.CONQUEST: [State.EventType.WAVE_COMPLETED, State.EventType.PLAYER_DIED, State.EventType.RETURN_TO_MENU, State.EventType.PAUSE],
		State.Mode.BOSS: [State.EventType.CONQUEST_COMPLETED, State.EventType.PLAYER_DIED, State.EventType.RETURN_TO_MENU, State.EventType.PAUSE],
		State.Mode.RETRY_COUNTDOWN: [State.EventType.RETRY_TICK, State.EventType.RETURN_TO_MENU, State.EventType.PAUSE],
		State.Mode.FARM: [State.EventType.PLAYER_DIED, State.EventType.FARM_CYCLE_COMPLETED, State.EventType.RETURN_TO_MENU, State.EventType.BOSS_REMATCH, State.EventType.CHECKPOINT_FAILED, State.EventType.PAUSE],
		State.Mode.BOSS_REMATCH: [State.EventType.CONQUEST_COMPLETED, State.EventType.PLAYER_DIED, State.EventType.RETURN_TO_MENU, State.EventType.PAUSE],
		State.Mode.ADVANCE_BANNER: [State.EventType.PLAYER_DIED, State.EventType.BANNER_TICK, State.EventType.GO, State.EventType.FARM_CYCLE_COMPLETED, State.EventType.RETURN_TO_MENU, State.EventType.CHECKPOINT_FAILED, State.EventType.PAUSE]
	}
	for mode in [State.Mode.IDLE_MENU, State.Mode.CONQUEST, State.Mode.BOSS, State.Mode.RETRY_COUNTDOWN, State.Mode.FARM, State.Mode.BOSS_REMATCH, State.Mode.ADVANCE_BANNER]:
		var state := _state(mode, &"area_01", 1)
		if mode == State.Mode.RETRY_COUNTDOWN:
			state.retry_ticks_left = 180
		if mode == State.Mode.ADVANCE_BANNER:
			state.banner_to = &"area_02"
			state.banner_ticks_left = 600
		for event_type in event_types:
			var event := State.Event.event(event_type)
			if event_type == State.EventType.START:
				event = State.Event.start(&"area_01", false, 20)
			elif event_type == State.EventType.WAVE_COMPLETED:
				event = State.Event.event(event_type, &"area_01", state.wave)
			elif event_type == State.EventType.CONQUEST_COMPLETED:
				event = State.Event.event(event_type, &"area_01", state.wave)
			elif event_type == State.EventType.PLAYER_DIED:
				event = State.Event.event(event_type, &"area_01", state.wave)
			elif event_type == State.EventType.BOSS_REMATCH:
				event = State.Event.event(event_type, &"area_01")
			elif event_type == State.EventType.CONTINUE:
				event = State.Event.continue_run(&"IDLE_MENU", &"area_01", 20)
			elif event_type == State.EventType.RETRY_TICK or event_type == State.EventType.BANNER_TICK:
				event = State.Event.ticks(event_type, 1)
			var result: State.Result = Director.new(_areas()).transition(state, event)
			assert_eq(result.accepted, event_type in expected[mode], "%s × %s" % [mode, event_type])
