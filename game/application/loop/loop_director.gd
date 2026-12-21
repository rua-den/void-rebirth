class_name LoopDirector
extends RefCounted
const State = preload("res://game/application/loop/loop_director_state.gd")

const DEFAULT_SETTINGS := {"auto_advance": true, "auto_retry": true, "retry_limit": 2, "retry_delay_ticks": 180, "fallback_mode": "best_farm", "banner_ticks": 600, "resume_on_launch": false}
const DEFAULT_FINAL_WAVES := {&"area_01": 30, &"area_02": 21, &"area_03": 21}

var settings: Dictionary
var areas: Dictionary
var current: State
var character_level: int = 1

func _init(p_areas: Dictionary = {}, p_settings: Dictionary = {}) -> void:
	settings = DEFAULT_SETTINGS.duplicate(true)
	for key in p_settings:
		settings[key] = p_settings[key]
	_normalize_settings()
	areas = p_areas.duplicate(true)
	current = State.new()
	current.resume_on_launch = bool(settings.resume_on_launch)

func _normalize_settings() -> void:
	settings.auto_advance = bool(settings.get("auto_advance", true))
	settings.auto_retry = bool(settings.get("auto_retry", true))
	settings.retry_limit = clampi(int(settings.get("retry_limit", 2)), 0, 5)
	settings.retry_delay_ticks = 180
	settings.banner_ticks = 600
	settings.fallback_mode = "best_farm" if String(settings.get("fallback_mode", "best_farm")) != "stay_menu" else "stay_menu"
	settings.resume_on_launch = bool(settings.get("resume_on_launch", false))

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
	if state.paused and input.type in [State.EventType.RETRY_TICK, State.EventType.BANNER_TICK]:
		result.reason = &"paused"
		return result
	match input.type:
		State.EventType.START: _start(result, input)
		State.EventType.WAVE_COMPLETED: _wave_completed(result, input)
		State.EventType.CONQUEST_COMPLETED: _boss_completed(result)
		State.EventType.PLAYER_DIED: _died(result)
		State.EventType.RETRY_TICK: _retry_tick(result, input.tick_count)
		State.EventType.BANNER_TICK: _banner_tick(result, input.tick_count)
		State.EventType.GO: _go(result)
		State.EventType.FARM_CYCLE_COMPLETED: _farm_cycle(result)
		State.EventType.RETURN_TO_MENU: _menu(result)
		State.EventType.BOSS_REMATCH: _rematch(result, input.area_id)
		State.EventType.CHECKPOINT_FAILED: _checkpoint_failed(result)
		_: result.reason = &"unsupported"
	return result
	result.accepted = true

func _start(result: State.Result, input: State.Event) -> void:
	if result.state.mode != State.Mode.IDLE_MENU:
		result.reason = &"not_menu"
		return
	character_level = maxi(1, input.level)
	var area: StringName = input.selected_area
	if not _selectable(area, input.level):
		result.reason = &"area_not_selectable"
		return
	result.state.area_id = area
	result.state.death_streak = 0
	result.state.retry_count = 0
	if input.farm:
		if not _cleared(area):
			result.reason = &"farm_not_cleared"
			return
		_to_farm(result.state, area, 1)
		_effect(result, &"start_farm", area)
	else:
		result.state.wave = maxi(1, int(_row(area).get("next_wave", 1)))
		result.state.mode = State.Mode.BOSS if result.state.wave >= _final_wave(area) else State.Mode.CONQUEST
		_effect(result, &"start_conquest", area, result.state.wave)
	result.accepted = true
func _wave_completed(result: State.Result, input: State.Event) -> void:
	if result.state.mode != State.Mode.CONQUEST or (input.area_id != &"" and input.area_id != result.state.area_id): result.reason = &"not_conquest"; return
	var done_wave: int = input.wave if input.wave > 0 else result.state.wave
	if done_wave != result.state.wave: result.reason = &"stale_wave"; return
	if done_wave + 1 >= _final_wave(result.state.area_id): result.state.mode = State.Mode.BOSS; result.state.wave = _final_wave(result.state.area_id)
	else: result.state.wave = done_wave + 1
	result.state.retry_count = 0; result.state.death_streak = 0; _effect(result, &"checkpoint", result.state.area_id, result.state.wave); result.accepted = true

func _boss_completed(result: State.Result) -> void:
	if result.state.mode != State.Mode.BOSS and result.state.mode != State.Mode.BOSS_REMATCH: result.reason = &"not_boss"; return
	var area: StringName = result.state.area_id; _to_farm(result.state, area, 1); result.state.death_streak = 0
	_effect(result, &"record_boss_clear", area); _effect(result, &"checkpoint", area)
	var next := _next_area(area)
	if next != &"" and _gate(next):
		result.state.mode = State.Mode.ADVANCE_BANNER; result.state.banner_from = area; result.state.banner_to = next; result.state.banner_ticks_left = int(settings.banner_ticks); _effect(result, &"advance_banner", area, 0, next, int(settings.banner_ticks))
	result.accepted = true

func _died(result: State.Result) -> void:
	# This method is called before completion when a batch contains both events.
	if result.state.mode == State.Mode.BOSS_REMATCH:
		_to_farm(result.state, result.state.area_id, 1); _effect(result, &"rematch_failed", result.state.area_id); result.accepted = true; return
	if result.state.mode == State.Mode.FARM or result.state.mode == State.Mode.ADVANCE_BANNER:
		result.state.mode = State.Mode.FARM; result.state.banner_ticks_left = 0; result.state.banner_go_requested = false; result.state.death_streak += 1
		if result.state.death_streak >= 3 and result.state.area_id != &"area_01":
			var lower := _lower_cleared(result.state.area_id); result.state.death_streak = 0
			if lower == &"": _menu(result); _effect(result, &"fallback", result.state.area_id, 0, &"", 0, &"get_stronger")
			else: _to_farm(result.state, lower, 1); _effect(result, &"farm_demote", result.state.area_id, 0, lower, 0, &"get_stronger")
		else: _effect(result, &"farm_retry_countdown", result.state.area_id, 0, &"", int(settings.retry_delay_ticks))
		result.accepted = true; return
	result.state.retry_count += 1; result.state.death_streak += 1
	if bool(settings.auto_retry) and result.state.retry_count <= int(settings.retry_limit):
		result.state.mode = State.Mode.RETRY_COUNTDOWN; result.state.retry_ticks_left = int(settings.retry_delay_ticks); _effect(result, &"retry_countdown", result.state.area_id, result.state.wave, &"", result.state.retry_ticks_left)
	else:
		var fallback := _best_farm()
		if String(settings.fallback_mode) == "best_farm" and fallback != &"": _to_farm(result.state, fallback, 1); _effect(result, &"fallback", result.state.area_id, 0, fallback, 0, &"get_stronger")
		else: _menu(result); _effect(result, &"defeat_screen", result.state.area_id, 0, &"", 0, &"get_stronger")
	result.accepted = true

func _retry_tick(result: State.Result, ticks: int) -> void:
	if result.state.mode != State.Mode.RETRY_COUNTDOWN: result.reason = &"not_countdown"; return
	result.state.retry_ticks_left = maxi(0, result.state.retry_ticks_left - maxi(1, ticks))
	if result.state.retry_ticks_left == 0:
		result.state.mode = State.Mode.BOSS if result.state.wave >= _final_wave(result.state.area_id) else State.Mode.CONQUEST; _effect(result, &"retry", result.state.area_id, result.state.wave)
	result.accepted = true

func _banner_tick(result: State.Result, ticks: int) -> void:
	if result.state.mode != State.Mode.ADVANCE_BANNER: result.reason = &"not_banner"; return
	result.state.banner_ticks_left = maxi(0, result.state.banner_ticks_left - maxi(1, ticks)); result.accepted = true
	if result.state.banner_ticks_left == 0: result.state.banner_go_requested = bool(settings.auto_advance) and _gate(result.state.banner_to); _effect(result, &"banner_ready", result.state.banner_from, 0, result.state.banner_to)

func _go(result: State.Result) -> void:
	if result.state.mode != State.Mode.ADVANCE_BANNER or not _gate(result.state.banner_to): result.reason = &"advance_gate"; return
	result.state.banner_go_requested = true; result.accepted = true

func _farm_cycle(result: State.Result) -> void:
	if result.state.mode != State.Mode.FARM and result.state.mode != State.Mode.ADVANCE_BANNER: result.reason = &"not_farm"; return
	var area: StringName = result.state.area_id; var next: StringName = result.state.banner_to if result.state.banner_go_requested else &""
	if next != "": result.state.mode = State.Mode.CONQUEST; result.state.area_id = next; result.state.wave = maxi(1, int(_row(next).get("next_wave", 1))); _effect(result, &"start_conquest", next, result.state.wave)
	else: result.state.mode = State.Mode.FARM; result.state.cycle += 1; _effect(result, &"farm_cycle", area, 0, &"", result.state.cycle); if result.state.cycle % 10 == 0: _effect(result, &"auto_claim_bounties", area, 0, &"", result.state.cycle); _effect(result, &"merchant_cycle", area, 0, &"", result.state.cycle)
	result.state.death_streak = 0; result.accepted = true

func _menu(result: State.Result) -> void:
	result.state.mode = State.Mode.IDLE_MENU; result.state.retry_ticks_left = 0; result.state.banner_ticks_left = 0; result.state.banner_go_requested = false; _effect(result, &"return_to_menu", result.state.area_id); result.accepted = true

func _rematch(result: State.Result, area: StringName) -> void:
	var selected: StringName = area if area != &"" else result.state.area_id
	if not _cleared(selected): result.reason = &"rematch_not_cleared"; return
	result.state.mode = State.Mode.BOSS_REMATCH; result.state.area_id = selected; result.state.wave = _final_wave(selected); result.state.retry_count = 0; result.accepted = true; _effect(result, &"start_boss_rematch", selected, result.state.wave)

func _checkpoint_failed(result: State.Result) -> void:
	if result.state.mode == State.Mode.ADVANCE_BANNER: result.state.mode = State.Mode.FARM; result.state.banner_ticks_left = 0; result.state.banner_go_requested = false; _effect(result, &"checkpoint_failed", result.state.area_id)
	result.accepted = true

func _to_farm(value: State, area: StringName, cycle_value: int) -> void:
	value.mode = State.Mode.FARM; value.area_id = area; value.cycle = maxi(1, cycle_value); value.wave = _final_wave(area); value.retry_count = 0

func _effect(result: State.Result, kind: StringName, area: StringName = &"", wave_value: int = 0, target: StringName = &"", ticks: int = 0, hint: StringName = &"") -> void:
	var value := State.Effect.new(kind); value.area_id = area; value.wave = wave_value; value.target_area_id = target; value.ticks = ticks; value.hint_id = hint; value.cycle = result.state.cycle; result.effects.append(value)

func _row(area: StringName) -> Dictionary: return areas.get(area, {})
func _cleared(area: StringName) -> bool: return bool(_row(area).get("cleared", false))
func _final_wave(area: StringName) -> int: return int(_row(area).get("final_wave", DEFAULT_FINAL_WAVES.get(area, 21)))
func _selectable(area: StringName, level: int) -> bool: return areas.has(area) and bool(_row(area).get("unlocked", true)) and level >= int(_row(area).get("band_start", 1))
func _gate(area: StringName) -> bool: return areas.has(area) and _cleared(String(_row(area).get("requires", _previous(area)))) and _selectable(area, int(_row(area).get("level", 1)))
func _previous(area: StringName) -> StringName: return StringName("area_%02d" % maxi(1, int(String(area).right(2)) - 1))
func _next_area(area: StringName) -> StringName:
	var next := StringName("area_%02d" % (int(String(area).right(2)) + 1)); return next if areas.has(next) else &""
func _lower_cleared(area: StringName) -> StringName:
	var number := int(String(area).right(2)) - 1
	while number >= 1:
		var candidate := StringName("area_%02d" % number)
		if _cleared(candidate): return candidate
		number -= 1
	return &""
func _best_farm() -> StringName:
	var best := &""
	for key in areas:
		if _cleared(key) and (best == &"" or String(key) > String(best)): best = key
	return best
