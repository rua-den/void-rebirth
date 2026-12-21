extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _director() -> Director:
	return Director.new({
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 12, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 10, "requires": &"area_01"},
		&"area_03": {"unlocked": false, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	})

func test_start_uses_authoritative_next_wave() -> void:
	var d := _director()
	var result = d.transition(State.new(), State.Event.start(&"area_01"))
	assert_true(result.accepted)
	assert_eq(result.state.mode, State.Mode.CONQUEST)
	assert_eq(result.state.wave, 12)

func test_retry_limit_two_allows_two_retries_then_defeat() -> void:
	var d := _director()
	var state := State.new(); state.mode = State.Mode.CONQUEST; state.area_id = &"area_01"; state.wave = 12
	for n in 2:
		var died = d.transition(state, State.Event.event(State.EventType.PLAYER_DIED)); assert_eq(died.state.mode, State.Mode.RETRY_COUNTDOWN); state = died.state
		state = d.transition(state, State.Event.ticks(State.EventType.RETRY_TICK, 180)).state
	var third = d.transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	assert_eq(third.state.mode, State.Mode.FARM)
	assert_eq(third.state.area_id, &"area_01")
	assert_true(third.effects.any(func(effect): return effect.kind == &"fallback"))

func test_farm_tenth_cycle_emits_periodic_effects() -> void:
	var d := _director()
	var state := State.new(); state.mode = State.Mode.FARM; state.area_id = &"area_01"; state.cycle = 9
	var result = d.transition(state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(result.state.cycle, 10)
	assert_true(result.effects.any(func(effect): return effect.kind == &"auto_claim_bounties"))
	assert_true(result.effects.any(func(effect): return effect.kind == &"merchant_cycle"))
