extends GutTest

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

func _areas(level_02: int = 10) -> Dictionary:
	return {
		&"area_01": {"unlocked": true, "cleared": true, "next_wave": 1, "final_wave": 30, "band_start": 1},
		&"area_02": {"unlocked": true, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": level_02, "requires": &"area_01"},
		&"area_03": {"unlocked": false, "cleared": false, "next_wave": 1, "final_wave": 21, "band_start": 20, "requires": &"area_02"}
	}

func _banner_state(auto_advance: bool, level_02: int = 10) -> Array:
	var areas := _areas(level_02)
	areas[&"area_01"].next_wave = 30
	var director := Director.new(areas, {"auto_advance": auto_advance})
	var started: State.Result = director.transition(State.new(), State.Event.start(&"area_01", false, level_02))
	var cleared: State.Result = director.transition(started.state, State.Event.event(State.EventType.CONQUEST_COMPLETED))
	assert_true(cleared.accepted)
	assert_eq(cleared.state.mode, State.Mode.ADVANCE_BANNER)
	return [director, cleared.state]

func _has_effect(result: State.Result, kind: StringName) -> bool:
	for effect in result.effects:
		if effect.kind == kind:
			return true
	return false

func test_t5_auto_advance_waits_for_banner_and_farm_cycle_boundary() -> void:
	var pair := _banner_state(true)
	var director: Director = pair[0]
	var ticked: State.Result = director.transition(pair[1], State.Event.ticks(State.EventType.BANNER_TICK, 600))
	assert_true(ticked.accepted)
	assert_eq(ticked.state.mode, State.Mode.ADVANCE_BANNER)
	assert_true(ticked.state.banner_go_requested)
	var boundary: State.Result = director.transition(ticked.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.CONQUEST)
	assert_eq(boundary.state.area_id, &"area_02")
	assert_eq(boundary.state.wave, 1)
	assert_true(_has_effect(boundary, &"start_conquest"))
	var repeated: State.Result = director.transition(ticked.state, State.Event.ticks(State.EventType.BANNER_TICK, 1))
	assert_true(repeated.accepted)
	assert_false(_has_effect(repeated, &"banner_ready"))

func test_t6_auto_advance_off_closes_to_farm_and_go_is_deferred() -> void:
	var pair := _banner_state(false)
	var director: Director = pair[0]
	var ticked: State.Result = director.transition(pair[1], State.Event.ticks(State.EventType.BANNER_TICK, 600))
	assert_eq(ticked.state.mode, State.Mode.FARM)
	var go: State.Result = director.transition(ticked.state, State.Event.event(State.EventType.GO))
	assert_true(go.accepted)
	var boundary: State.Result = director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.CONQUEST)
	assert_eq(boundary.state.area_id, &"area_02")

func test_t7_manual_go_before_expiry_is_applied_at_boundary() -> void:
	var pair := _banner_state(true)
	var director: Director = pair[0]
	var go: State.Result = director.transition(pair[1], State.Event.event(State.EventType.GO))
	assert_true(go.accepted)
	var boundary: State.Result = director.transition(go.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(boundary.state.mode, State.Mode.CONQUEST)
	assert_eq(boundary.state.area_id, &"area_02")

func test_banner_gate_and_duplicate_go_are_rejected() -> void:
	var pair := _banner_state(true, 20)
	var director: Director = pair[0]
	pair[1].level = 10
	var ticked: State.Result = director.transition(pair[1], State.Event.ticks(State.EventType.BANNER_TICK, 600))
	assert_eq(ticked.state.mode, State.Mode.FARM)
	var rejected: State.Result = director.transition(ticked.state, State.Event.event(State.EventType.GO))
	assert_false(rejected.accepted)
	assert_eq(rejected.reason, &"advance_gate")
	var valid_pair := _banner_state(true)
	var first: State.Result = valid_pair[0].transition(valid_pair[1], State.Event.event(State.EventType.GO))
	var duplicate: State.Result = valid_pair[0].transition(first.state, State.Event.event(State.EventType.GO))
	assert_false(duplicate.accepted)
	assert_eq(duplicate.reason, &"duplicate_go")

func test_catalog_uses_final_wave_30_21_21() -> void:
	var areas := _areas()
	areas[&"area_02"].cleared = true
	areas[&"area_03"].unlocked = true
	var director := Director.new(areas)
	for row in [[&"area_01", 30], [&"area_02", 21], [&"area_03", 21]]:
		var started: State.Result = director.transition(State.new(), State.Event.start(row[0], false, 30))
		assert_true(started.accepted)
		assert_eq(started.state.wave, 1)
		var progressed: State.Result = director.transition(started.state, State.Event.event(State.EventType.WAVE_COMPLETED, row[0], 1))
		assert_eq(progressed.state.wave, 2)

func test_first_clear_uses_fresh_level_and_unlock_facts_through_t5() -> void:
	var areas := _areas()
	areas[&"area_01"].cleared = false
	areas[&"area_02"].unlocked = false
	areas[&"area_02"].cleared = false
	var director := Director.new(areas)
	var started := director.transition(State.new(), State.Event.start(&"area_01", false, 1)).state
	started.mode = State.Mode.BOSS
	started.wave = 30
	assert_eq(started.mode, State.Mode.BOSS)
	var facts := {&"area_01": {"cleared": true}, &"area_02": {"unlocked": true, "cleared": false, "requires": &"area_01", "band_start": 10}}
	var clear := State.Event.authoritative(facts, 10)
	var banner := director.transition(started, clear)
	assert_eq(banner.state.mode, State.Mode.ADVANCE_BANNER)
	var ready := director.transition(banner.state, State.Event.ticks(State.EventType.BANNER_TICK, 600))
	assert_true(ready.state.banner_go_requested)
	var entered := director.transition(ready.state, State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
	assert_eq(entered.state.area_id, &"area_02")
	assert_eq(entered.state.mode, State.Mode.CONQUEST)

func test_level_and_unlock_facts_arriving_during_farm_open_banner_at_boundary() -> void:
	var areas := _areas()
	areas[&"area_01"].cleared = false
	areas[&"area_02"].unlocked = false
	areas[&"area_02"].cleared = false
	var director := Director.new(areas)
	var state := director.transition(State.new(), State.Event.start(&"area_01", false, 1)).state
	state.mode = State.Mode.BOSS
	state.wave = 30
	var below := State.Event.authoritative({&"area_01": {"cleared": true}, &"area_02": {"unlocked": true, "cleared": false, "requires": &"area_01", "band_start": 10}}, 9)
	state = director.transition(state, below).state
	assert_eq(state.mode, State.Mode.FARM)
	var gained := State.Event.event(State.EventType.FARM_CYCLE_COMPLETED)
	gained.level = 10
	gained.progression = {&"area_02": {"unlocked": true, "cleared": false, "requires": &"area_01", "band_start": 10}}
	var banner := director.transition(state, gained)
	assert_eq(banner.state.mode, State.Mode.ADVANCE_BANNER)
	assert_eq(banner.state.banner_to, &"area_02")
