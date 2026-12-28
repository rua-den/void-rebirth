extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas(cleared_01: bool = true, cleared_02: bool = true) -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": cleared_01, "next_wave": 1, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": cleared_02, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func _effect(result: State.Result, kind: StringName) -> State.Effect:
	for effect in result.effects:
		if effect.kind == kind:
			return effect
	return null

func test_two_retries_then_best_cleared_farm() -> void:
	var director := Director.new(_areas(), {"retry_limit": 2, "auto_retry": true, "fallback_mode": "best_farm"})
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_03", false, 20))
	var state := started.state
	for death_number in [1, 2]:
		var died: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
		assert_eq(died.state.mode, State.Mode.RETRY_COUNTDOWN)
		assert_eq(died.state.retry_count, death_number)
		assert_eq(died.state.retry_ticks_left, 180)
		state = director.transition(died.state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state
		assert_eq(state.mode, State.Mode.CONQUEST)
	var fallback: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(fallback.state.mode, State.Mode.FARM)
	assert_eq(fallback.state.area_id, &"area_02")
	assert_eq(_effect(fallback, &"fallback").hint_id, &"get_stronger")

func test_no_cleared_area_uses_existing_defeat_screen() -> void:
	var director := Director.new(_areas(false, false), {"fallback_mode": "best_farm", "retry_limit": 0})
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_01", false, 1))
	assert_true(started.accepted)
	var died: State.Result = director.transition(started.state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(died.state.mode, State.Mode.IDLE_MENU)
	assert_eq(_effect(died, &"defeat_screen").hint_id, &"get_stronger")

func test_retry_limit_zero_or_auto_retry_off_falls_back_immediately() -> void:
	for settings in [{"retry_limit": 0}, {"auto_retry": false, "retry_limit": 2}]:
		var director := Director.new(_areas(), settings)
		var started: State.Result = director.transition(State.new(), State.Event.start(&"area_03", false, 20))
		var died: State.Result = director.transition(started.state, State.Event.event(State.EventType.PLAYER_DIED))
		assert_eq(died.state.mode, State.Mode.FARM)
		assert_eq(died.state.area_id, &"area_02")

func test_pause_freezes_retry_countdown_and_return_keeps_streak() -> void:
	var director := Director.new(_areas())
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_03", false, 20))
	var died: State.Result = director.transition(started.state, State.Event.event(State.EventType.PLAYER_DIED))
	var paused: State.Result = director.transition(died.state, State.Event.event(State.EventType.PAUSE))
	var ticked: State.Result = director.transition(paused.state, State.Event.ticks(State.EventType.RETRY_TICK, 180))
	assert_true(paused.accepted)
	assert_false(ticked.accepted)
	assert_eq(ticked.reason, &"paused")
	assert_eq(ticked.state.retry_ticks_left, 180)
	var menu: State.Result = director.transition(paused.state, State.Event.event(State.EventType.RETURN_TO_MENU))
	assert_eq(menu.state.mode, State.Mode.IDLE_MENU)
	assert_eq(menu.state.death_streak, 1)

func test_farm_deaths_countdown_then_demote_and_area_one_retries() -> void:
	var director := Director.new(_areas())
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_02", true, 10))
	var state := started.state
	for _index in range(2):
		var died: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
		assert_eq(died.state.mode, State.Mode.RETRY_COUNTDOWN)
		state = director.transition(died.state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state
	var demoted: State.Result = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(demoted.state.area_id, &"area_01")
	var area_one: State.Result = director.transition(demoted.state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(area_one.state.mode, State.Mode.RETRY_COUNTDOWN)
	assert_eq(area_one.state.area_id, &"area_01")
	assert_eq(director.transition(area_one.state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state.mode, State.Mode.FARM)

func test_cycle_ten_claim_is_independent_of_merchant_rotation() -> void:
	var director := Director.new(_areas())
	var state := director.transition(State.new(), State.Event.start(&"area_01", true, 1)).state
	var tenth: State.Result
	for _index in range(10):
		tenth = director.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
		assert_eq(_effect(tenth, &"farm_cycle").cycle, _index + 1)
		assert_eq(_effect(tenth, &"farm_cycle").area_id, &"area_01")
		assert_null(_effect(tenth, &"merchant_cycle"))
		if _index < 9:
			assert_null(_effect(tenth, &"auto_claim_bounties"))
		state = tenth.state
	assert_eq(state.cycle, 11)
	assert_true(_effect(tenth, &"auto_claim_bounties") != null)
	assert_eq(_effect(tenth, &"auto_claim_bounties").cycle, 10)

func test_checkpoint_failure_stays_in_farm_and_duplicate_go_is_ignored() -> void:
	var areas := _areas()
	areas[&"area_01"].next_wave = 30
	var director := Director.new(areas)
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_01", false, 10))
	var banner: State.Result = director.transition(started.state, State.Event.event(State.EventType.CONQUEST_COMPLETED))
	var go: State.Result = director.transition(banner.state, State.Event.event(State.EventType.GO))
	assert_false(director.transition(go.state, State.Event.event(State.EventType.GO)).accepted)
	assert_eq(director.transition(go.state, State.Event.event(State.EventType.CHECKPOINT_FAILED)).state.mode, State.Mode.FARM)
	assert_eq(director.transition(banner.state, State.Event.event(State.EventType.CHECKPOINT_FAILED)).state.mode, State.Mode.FARM)

func test_farm_deaths_use_authored_farm_wave_and_area_one_retries_wave_20() -> void:
	var director := Director.new({
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 30, "farm_wave": 20, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 21, "farm_wave": 15, "band_start": 10, "requires": &"area_01"}
	})
	var state := director.transition(State.new(), State.Event.start(&"area_02", true, 10)).state
	assert_eq(state.wave, 15)
	for _index in range(3):
		state = director.transition(state, State.Event.event(State.EventType.PLAYER_DIED, &"area_02", state.wave)).state
		if state.mode == State.Mode.RETRY_COUNTDOWN:
			state = director.transition(state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state
	assert_eq(state.area_id, &"area_01")
	assert_eq(state.wave, 20)
	var died_again := director.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(died_again.state.mode, State.Mode.RETRY_COUNTDOWN)
	assert_eq(died_again.state.wave, 20)

func test_checkpoint_failure_resumes_after_completed_cycle_ten() -> void:
	var director := Director.new(_areas())
	var state := director.transition(State.new(), State.Event.start(&"area_01", false, 1)).state
	state.mode = State.Mode.BOSS
	state.wave = 30
	state.cycle = 10
	state.level = 10
	var cleared := director.transition(state, State.Event.event(State.EventType.CONQUEST_COMPLETED, &"area_01", 30))
	assert_eq(cleared.state.mode, State.Mode.ADVANCE_BANNER)
	var t4_failed := director.transition(cleared.state, State.Event.event(State.EventType.CHECKPOINT_FAILED))
	assert_eq(t4_failed.state.cycle, 1)
	var banner := cleared.state
	banner.cycle = 10
	var go := director.transition(banner, State.Event.event(State.EventType.GO))
	var boundary := director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(_effect(boundary, &"farm_cycle").area_id, banner.area_id)
	assert_eq(_effect(boundary, &"farm_cycle").cycle, 10)
	assert_ne(boundary.state.area_id, banner.area_id)
	assert_eq(boundary.state.checkpoint_farm_cycle, 10)
	var failed := director.transition(boundary.state, State.Event.event(State.EventType.CHECKPOINT_FAILED))
	assert_eq(failed.state.mode, State.Mode.FARM)
	assert_eq(failed.state.cycle, 11)

func test_boss_rematch_clear_and_death_return_to_farm_without_retry() -> void:
	var director := Director.new(_areas())
	var farm := director.transition(State.new(), State.Event.start(&"area_01", true, 1)).state
	var rematch := director.transition(farm, State.Event.event(State.EventType.BOSS_REMATCH, &"area_01")).state
	assert_eq(rematch.mode, State.Mode.BOSS_REMATCH)
	assert_eq(director.transition(rematch, State.Event.event(State.EventType.PLAYER_DIED)).state.mode, State.Mode.FARM)
	assert_eq(director.transition(rematch, State.Event.event(State.EventType.CONQUEST_COMPLETED)).state.mode, State.Mode.FARM)

func test_authoritative_progression_overrides_constructor_for_start_continue_banner_and_farm() -> void:
	var areas := {
		&"area_01": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": false, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"}
	}
	var director := Director.new(areas)
	var state := director.transition(State.new(), State.Event.start(&"area_01", false, 20)).state
	state.mode = State.Mode.BOSS
	state.wave = 30
	var clear := State.Event.authoritative({&"area_01": {"cleared": true, "next_wave": 30}, &"area_02": {"unlocked": true, "next_wave": 19}}, 20)
	var banner_result := director.transition(state, clear)
	assert_true(banner_result.accepted)
	assert_eq(banner_result.state.mode, State.Mode.ADVANCE_BANNER)
	var menu := director.transition(banner_result.state, State.Event.event(State.EventType.RETURN_TO_MENU)).state
	var farm := director.transition(menu, State.Event.start(&"area_01", true, 20))
	assert_true(farm.accepted)
	assert_eq(farm.state.mode, State.Mode.FARM)
	var conquest := director.transition(menu, State.Event.start(&"area_02", false, 20))
	assert_true(conquest.accepted)
	assert_eq(conquest.state.wave, 19)
	var continued := director.transition(menu, State.Event.continue_run(&"CONQUEST", &"area_02", 20))
	assert_true(continued.accepted)
	assert_eq(continued.state.wave, 19)
	var continued_farm := director.transition(menu, State.Event.continue_run(&"FARM", &"area_01", 20))
	assert_true(continued_farm.accepted)
	assert_eq(continued_farm.state.mode, State.Mode.FARM)
	assert_true(continued_farm.state.progression_facts[&"area_01"][&"cleared"])

	var expired := director.transition(banner_result.state, State.Event.ticks(State.EventType.BANNER_TICK, 300))
	assert_eq(expired.state.banner_ticks_left, 300)
	var boundary := director.transition(expired.state, State.Event.ticks(State.EventType.BANNER_TICK, 300))
	assert_true(boundary.accepted)
	var entered := director.transition(boundary.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(entered.state.area_id, &"area_02")
	assert_eq(entered.state.wave, 19)

func test_progression_dynamic_fact_types_are_validated() -> void:
	var director := Director.new(_areas())
	for facts in [
		{&"area_01": {"cleared": 1}},
		{&"area_01": {"unlocked": "true"}},
		{&"area_01": {"next_wave": "19"}},
		{&"area_01": {"next_wave": true}}
	]:
		var event := State.Event.authoritative(facts, 10)
		var result := director.transition(State.new(), event)
		assert_false(result.accepted)
		assert_eq(result.reason, &"invalid_progression")

func test_level_only_farm_event_uses_existing_progression_facts() -> void:
	var areas := _areas()
	areas[&"area_02"].unlocked = false
	var director := Director.new(areas)
	var farm := director.transition(State.new(), State.Event.start(&"area_01", true, 9)).state
	farm.progression_facts = {&"area_02": {"unlocked": true, "cleared": false}}
	var level_up := State.Event.event(State.EventType.FARM_CYCLE_COMPLETED)
	level_up.level = 10
	var result := director.transition(farm, level_up)
	assert_true(result.accepted)
	assert_eq(result.state.mode, State.Mode.ADVANCE_BANNER)

func test_farm_boundary_opens_only_on_newly_met_gate() -> void:
	var areas := _areas()
	areas[&"area_02"].unlocked = false
	var director := Director.new(areas)
	var farm := director.transition(State.new(), State.Event.start(&"area_01", true, 20)).state
	var already := State.Event.event(State.EventType.FARM_CYCLE_COMPLETED)
	already.progression = {&"area_02": {"unlocked": true, "cleared": false}}
	var first := director.transition(farm, already)
	assert_eq(first.state.mode, State.Mode.ADVANCE_BANNER)
	var ordinary := director.transition(first.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(ordinary.state.banner_ticks_left, first.state.banner_ticks_left)
