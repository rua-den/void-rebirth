class_name LoopDirector
extends RefCounted
const State = preload("res://game/application/loop/loop_director_state.gd")
const DEFAULT_SETTINGS := {"auto_advance": true, "auto_retry": true, "retry_limit": 2, "retry_delay_ticks": 180, "fallback_mode": "best_farm", "banner_ticks": 600, "resume_on_launch": false}
const DEFAULT_FINAL_WAVES := {&"area_01": 30, &"area_02": 21, &"area_03": 21}
var settings: Dictionary
var areas: Dictionary

func _init(p_areas: Dictionary = {}, p_settings: Dictionary = {}) -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	for key in p_settings:
		settings[key] = p_settings[key]
	settings["auto_advance"] = bool(settings.get("auto_advance", true))
	settings["auto_retry"] = bool(settings.get("auto_retry", true))
	settings["retry_limit"] = clampi(int(settings.get("retry_limit", 2)), 0, 5)
	settings["retry_delay_ticks"] = 180
	settings["banner_ticks"] = 600
	settings["fallback_mode"] = "stay_menu" if String(settings.get("fallback_mode", "best_farm")) == "stay_menu" else "best_farm"
	settings["resume_on_launch"] = bool(settings.get("resume_on_launch", false))
	areas = p_areas.duplicate(true)

## Pure: only the detached result is mutated; self and input state are read-only.
func transition(state: State, input: State.Event) -> State.Result:
	var result := State.Result.new()
	if state == null or input == null:
		result.reason = &"invalid_input"
		return result
	result.state = state.copy()
	if input.type == State.EventType.PAUSE:
		result.state.paused = not state.paused
		result.accepted = true
		return result
	if state.paused and input.type in [State.EventType.RETRY_TICK, State.EventType.BANNER_TICK, State.EventType.FARM_CYCLE_COMPLETED]:
		result.reason = &"paused"
		return result
	match input.type:
		State.EventType.START: _start(result, input)
		State.EventType.WAVE_COMPLETED: _wave(result, input)
		State.EventType.CONQUEST_COMPLETED: _boss_clear(result)
		State.EventType.PLAYER_DIED: _death(result)
		State.EventType.RETRY_TICK: _retry_tick(result, input.tick_count)
		State.EventType.BANNER_TICK: _banner_tick(result, input.tick_count)
		State.EventType.GO: _go(result)
		State.EventType.FARM_CYCLE_COMPLETED: _farm_cycle(result)
		State.EventType.RETURN_TO_MENU: _menu(result)
		State.EventType.BOSS_REMATCH: _rematch(result, input.area_id)
		State.EventType.CHECKPOINT_FAILED: _checkpoint_failed(result)
		_: result.reason = &"unsupported"
	return result

func transition_events(state: State, inputs: Array[State.Event]) -> State.Result:
	var death := false
	var clear := false
	for input in inputs:
		death = death or input.type == State.EventType.PLAYER_DIED
		clear = clear or input.type == State.EventType.CONQUEST_COMPLETED
	if death and clear:
		return transition(state, State.Event.event(State.EventType.PLAYER_DIED))
	var result := State.Result.new()
	result.state = state.copy()
	for input in inputs:
		result = transition(result.state, input)
		if not result.accepted:
			return result
	return result

func transition_batch(state: State, inputs: Array[State.Event]) -> State.Result:
	return transition_events(state, inputs)

func _start(r: State.Result, e: State.Event) -> void:
	if r.state.mode != State.Mode.IDLE_MENU:
		return _reject(r, &"not_menu")
	if not _selectable(e.selected_area, e.level):
		return _reject(r, &"area_not_selectable")
	r.state.area_id = e.selected_area
	r.state.level = maxi(1, e.level)
	r.state.retry_count = 0
	r.state.retry_death_streak = 0
	r.state.farm_death_streak = 0
	r.state.death_streak = 0
	r.state.hint_id = &""
	if e.farm:
		if not _cleared(e.selected_area):
			return _reject(r, &"farm_not_cleared")
		_to_farm(r.state, e.selected_area, 1)
		_effect(r, &"start_farm", e.selected_area)
		return _accept(r)
	r.state.wave = maxi(1, int(_row(e.selected_area).get("next_wave", 1)))
	r.state.mode = State.Mode.BOSS if r.state.wave >= _final_wave(e.selected_area) else State.Mode.CONQUEST
	_effect(r, &"start_conquest", e.selected_area, r.state.wave)
	_accept(r)

func _wave(r: State.Result, e: State.Event) -> void:
	if r.state.mode != State.Mode.CONQUEST:
		return _reject(r, &"not_conquest")
	if e.area_id != &"" and e.area_id != r.state.area_id:
		return _reject(r, &"stale_area")
	var done := e.wave if e.wave > 0 else r.state.wave
	if done != r.state.wave:
		return _reject(r, &"stale_wave")
	if done + 1 >= _final_wave(r.state.area_id):
		r.state.mode = State.Mode.BOSS
		r.state.wave = _final_wave(r.state.area_id)
	else:
		r.state.wave = done + 1
	r.state.retry_death_streak = 0
	r.state.death_streak = 0
	_effect(r, &"checkpoint", r.state.area_id, r.state.wave)
	_accept(r)

func _boss_clear(r: State.Result) -> void:
	if r.state.mode == State.Mode.BOSS_REMATCH:
		var rematch_area := r.state.area_id
		_to_farm(r.state, rematch_area, 1)
		_effect(r, &"rematch_clear", rematch_area)
		return _accept(r)
	if r.state.mode != State.Mode.BOSS:
		return _reject(r, &"not_boss")
	var area := r.state.area_id
	_to_farm(r.state, area, 1)
	_effect(r, &"record_boss_clear", area)
	_effect(r, &"checkpoint", area)
	var next := _next_area(area)
	if next != &"" and _gate(next, r.state.level):
		r.state.mode = State.Mode.ADVANCE_BANNER
		r.state.banner_from = area
		r.state.banner_to = next
		r.state.banner_ticks_left = int(settings["banner_ticks"])
		r.state.banner_go_requested = false
		_effect(r, &"advance_banner", area, 0, next, r.state.banner_ticks_left)
	_accept(r)

func _death(r: State.Result) -> void:
	if r.state.mode == State.Mode.BOSS_REMATCH:
		_to_farm(r.state, r.state.area_id, 1)
		_effect(r, &"rematch_failed", r.state.area_id)
		return _accept(r)
	if r.state.mode == State.Mode.FARM or r.state.mode == State.Mode.ADVANCE_BANNER:
		var area := r.state.area_id
		r.state.mode = State.Mode.FARM
		r.state.banner_ticks_left = 0
		r.state.banner_go_requested = false
		r.state.farm_death_streak += 1
		r.state.death_streak = r.state.farm_death_streak
		r.state.retry_farm = true
		if r.state.farm_death_streak >= 3 and area != &"area_01":
			var lower := _lower_cleared(area)
			if lower == &"":
				_menu(r)
			else:
				_to_farm(r.state, lower, 1)
				r.state.farm_death_streak = 0
				_effect(r, &"farm_demote", area, 0, lower, 0, &"get_stronger")
			return _accept(r)
		r.state.mode = State.Mode.RETRY_COUNTDOWN
		r.state.retry_ticks_left = int(settings["retry_delay_ticks"])
		_effect(r, &"farm_retry_countdown", area, 0, &"", r.state.retry_ticks_left)
		return _accept(r)
	if r.state.mode != State.Mode.CONQUEST and r.state.mode != State.Mode.BOSS:
		return _reject(r, &"not_running")
	r.state.retry_death_streak += 1
	r.state.death_streak = r.state.retry_death_streak
	r.state.retry_count += 1
	if bool(settings["auto_retry"]) and r.state.retry_count <= int(settings["retry_limit"]):
		r.state.retry_farm = false
		r.state.mode = State.Mode.RETRY_COUNTDOWN
		r.state.retry_ticks_left = int(settings["retry_delay_ticks"])
		_effect(r, &"retry_countdown", r.state.area_id, r.state.wave, &"", r.state.retry_ticks_left)
		return _accept(r)
	r.state.hint_id = &"get_stronger"
	var fallback := _best_farm(r.state.level)
	if String(settings["fallback_mode"]) == "best_farm" and fallback != &"":
		var from := r.state.area_id
		_to_farm(r.state, fallback, 1)
		_effect(r, &"fallback", from, 0, fallback, 0, r.state.hint_id)
	else:
		var from := r.state.area_id
		_menu(r)
		_effect(r, &"defeat_screen", from, 0, &"", 0, r.state.hint_id)
	_accept(r)

func _retry_tick(r: State.Result, ticks: int) -> void:
	if r.state.mode != State.Mode.RETRY_COUNTDOWN:
		return _reject(r, &"not_countdown")
	r.state.retry_ticks_left = maxi(0, r.state.retry_ticks_left - maxi(0, ticks))
	if r.state.retry_ticks_left > 0:
		return _accept(r)
	if r.state.retry_farm:
		r.state.mode = State.Mode.FARM
		_effect(r, &"farm_retry", r.state.area_id)
	else:
		r.state.mode = State.Mode.BOSS if r.state.wave >= _final_wave(r.state.area_id) else State.Mode.CONQUEST
		_effect(r, &"retry", r.state.area_id, r.state.wave)
	_accept(r)

func _banner_tick(r: State.Result, ticks: int) -> void:
	if r.state.mode != State.Mode.ADVANCE_BANNER:
		return _reject(r, &"not_banner")
	r.state.banner_ticks_left = maxi(0, r.state.banner_ticks_left - maxi(0, ticks))
	if r.state.banner_ticks_left == 0:
		if bool(settings["auto_advance"]) and _gate(r.state.banner_to, r.state.level):
			r.state.banner_go_requested = true
		else:
			r.state.mode = State.Mode.FARM
		_effect(r, &"banner_ready", r.state.banner_from, 0, r.state.banner_to)
	_accept(r)

func _go(r: State.Result) -> void:
	if r.state.banner_go_requested:
		return _reject(r, &"duplicate_go")
	if r.state.banner_to == &"" or not _gate(r.state.banner_to, r.state.level):
		return _reject(r, &"advance_gate")
	if r.state.mode != State.Mode.ADVANCE_BANNER and r.state.mode != State.Mode.FARM:
		return _reject(r, &"advance_gate")
	r.state.banner_go_requested = true
	_accept(r)

func _farm_cycle(r: State.Result) -> void:
	if r.state.mode != State.Mode.FARM and r.state.mode != State.Mode.ADVANCE_BANNER:
		return _reject(r, &"not_farm")
	if r.state.mode == State.Mode.ADVANCE_BANNER and r.state.banner_ticks_left == 0 and r.state.banner_go_requested and _gate(r.state.banner_to, r.state.level):
		var target := r.state.banner_to
		r.state.mode = State.Mode.CONQUEST
		r.state.area_id = target
		r.state.wave = maxi(1, int(_row(target).get("next_wave", 1)))
		r.state.banner_go_requested = false
		_effect(r, &"start_conquest", target, r.state.wave)
		return _accept(r)
	r.state.mode = State.Mode.FARM
	r.state.cycle += 1
	r.state.farm_death_streak = 0
	r.state.death_streak = 0
	_effect(r, &"farm_cycle", r.state.area_id, 0, &"", r.state.cycle)
	if r.state.cycle % 10 == 0:
		_effect(r, &"auto_claim_bounties", r.state.area_id, 0, &"", r.state.cycle)
		_effect(r, &"merchant_cycle", r.state.area_id, 0, &"", r.state.cycle)
	_accept(r)

func _menu(r: State.Result) -> void:
	if not r.state.is_running() and r.state.mode != State.Mode.RETRY_COUNTDOWN:
		return _reject(r, &"not_running")
	r.state.mode = State.Mode.IDLE_MENU
	r.state.retry_ticks_left = 0
	r.state.banner_ticks_left = 0
	r.state.banner_go_requested = false
	_effect(r, &"return_to_menu", r.state.area_id)
	_accept(r)

func _rematch(r: State.Result, area: StringName) -> void:
	if r.state.mode != State.Mode.FARM and r.state.mode != State.Mode.IDLE_MENU:
		return _reject(r, &"not_rematchable")
	var selected := area if area != &"" else r.state.area_id
	if not _cleared(selected):
		return _reject(r, &"rematch_not_cleared")
	r.state.mode = State.Mode.BOSS_REMATCH
	r.state.area_id = selected
	r.state.wave = _final_wave(selected)
	r.state.retry_count = 0
	_effect(r, &"start_boss_rematch", selected, r.state.wave)
	_accept(r)

func _checkpoint_failed(r: State.Result) -> void:
	if r.state.mode == State.Mode.ADVANCE_BANNER or r.state.mode == State.Mode.FARM:
		r.state.mode = State.Mode.FARM
		r.state.banner_ticks_left = 0
		r.state.banner_go_requested = false
		_effect(r, &"checkpoint_failed", r.state.area_id)
		return _accept(r)
	_reject(r, &"not_farm_checkpoint")

func _to_farm(s: State, area: StringName, cycle_value: int) -> void:
	s.mode = State.Mode.FARM
	s.area_id = area
	s.cycle = maxi(1, cycle_value)
	s.wave = _final_wave(area)
	s.retry_count = 0
	s.retry_farm = false
	s.banner_ticks_left = 0
	s.banner_go_requested = false

func _effect(r: State.Result, kind: StringName, area: StringName = &"", wave_value: int = 0, target: StringName = &"", ticks: int = 0, hint: StringName = &"") -> void:
	var e := State.Effect.new(kind)
	e.area_id = area
	e.wave = wave_value
	e.target_area_id = target
	e.ticks = ticks
	e.tick_count = ticks
	e.hint_id = hint
	e.cycle = r.state.cycle
	r.effects.append(e)

func _accept(r: State.Result) -> State.Result:
	r.accepted = true
	return r

func _reject(r: State.Result, reason: StringName) -> State.Result:
	r.reason = reason
	return r

func _row(area: StringName) -> Dictionary:
	var value = areas.get(area, {})
	return value if value is Dictionary else {}

func _cleared(area: StringName) -> bool:
	return bool(_row(area).get("cleared", false))

func _final_wave(area: StringName) -> int:
	return int(_row(area).get("final_wave", DEFAULT_FINAL_WAVES.get(area, 21)))

func _selectable(area: StringName, level_value: int) -> bool:
	return areas.has(area) and bool(_row(area).get("unlocked", true)) and level_value >= int(_row(area).get("band_start", 1))

func _gate(area: StringName, level_value: int) -> bool:
	if not areas.has(area):
		return false
	return _cleared(StringName(str(_row(area).get("requires", _previous(area))))) and _selectable(area, level_value)

func _previous(area: StringName) -> StringName:
	return StringName("area_%02d" % maxi(1, int(String(area).right(2)) - 1))

func _next_area(area: StringName) -> StringName:
	var next := StringName("area_%02d" % (int(String(area).right(2)) + 1))
	return next if areas.has(next) else &""

func _lower_cleared(area: StringName) -> StringName:
	var number := int(String(area).right(2)) - 1
	while number >= 1:
		var candidate := StringName("area_%02d" % number)
		if _cleared(candidate):
			return candidate
		number -= 1
	return &""

func _best_farm(level_value: int) -> StringName:
	var best := &""
	for key in areas:
		var area := StringName(str(key))
		if _cleared(area) and int(_row(area).get("band_start", 1)) <= level_value + 2 and (best == &"" or int(String(area).right(2)) > int(String(best).right(2))):
			best = area
	if best != &"":
		return best
	for key in areas:
		var area := StringName(str(key))
		if _cleared(area) and (best == &"" or int(String(area).right(2)) > int(String(best).right(2))):
			best = area
	return best
