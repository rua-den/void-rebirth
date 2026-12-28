class_name LoopDirector
extends RefCounted
const State = preload("res://game/application/loop/loop_director_state.gd")
const DEFAULT_SETTINGS := {"auto_advance": true, "auto_retry": true, "retry_limit": 2, "retry_delay_ticks": 180, "fallback_mode": "best_farm", "banner_ticks": 600, "resume_on_launch": false}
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
	result.state.gate_became_eligible = false
	var was_eligible := false
	var candidate := &""
	if not input.progression.is_empty():
		var incoming_facts: Variant = _normalise_progression(input.progression)
		if incoming_facts == null:
			result.reason = &"invalid_progression"
			return result
		candidate = _next_area(state.area_id)
		was_eligible = candidate != &"" and _gate_with_facts(candidate, state.level, state.progression_facts)
		result.state.progression_facts = _merge_progression(result.state.progression_facts, incoming_facts)
	if input.level > 0:
		result.state.level = maxi(1, input.level)
	if input.type == State.EventType.FARM_CYCLE_COMPLETED:
		if candidate == &"":
			candidate = _next_area(state.area_id)
		if candidate != &"":
			if input.progression.is_empty():
				was_eligible = _gate_with_facts(candidate, state.level, state.progression_facts)
			var reached := not was_eligible and _gate_with_facts(candidate, result.state.level, result.state.progression_facts)
			# A gate reached during a Farm retry is parked by _park_gate_during_retry and still owed a banner.
			var parked := candidate == state.banner_to and not state.banner_ready_emitted and not state.banner_go_requested and _gate_with_facts(candidate, result.state.level, result.state.progression_facts)
			result.state.gate_became_eligible = state.mode == State.Mode.FARM and (reached or parked)
	if input.type == State.EventType.PAUSE:
		result.state.paused = not state.paused
		result.accepted = true
		return result
	if state.paused and input.type in [State.EventType.RETRY_TICK, State.EventType.BANNER_TICK, State.EventType.FARM_CYCLE_COMPLETED]:
		result.reason = &"paused"
		return result
	match input.type:
		State.EventType.START: _start(result, input)
		State.EventType.CONTINUE: _continue(result, input)
		State.EventType.WAVE_COMPLETED: _wave(result, input)
		State.EventType.CONQUEST_COMPLETED: _boss_clear(result, input)
		State.EventType.PLAYER_DIED: _death(result, input)
		State.EventType.RETRY_TICK: _retry_tick(result, input.tick_count)
		State.EventType.BANNER_TICK: _banner_tick(result, input.tick_count)
		State.EventType.GO: _go(result)
		State.EventType.FARM_CYCLE_COMPLETED: _farm_cycle(result)
		State.EventType.RETURN_TO_MENU: _menu(result)
		State.EventType.BOSS_REMATCH: _rematch(result, input)
		State.EventType.CHECKPOINT_FAILED: _checkpoint_failed(result)
		_: result.reason = &"unsupported"
	if result.accepted and input.type != State.EventType.FARM_CYCLE_COMPLETED:
		_park_gate_during_retry(state, result.state)
	if not result.accepted:
		result.state = state.copy()
		result.effects.clear()
	return result

## Fresh facts can land while a Farm death retries. Remember the reached gate in
## the existing banner target so the next Farm boundary still opens the banner.
func _park_gate_during_retry(before: State, after: State) -> void:
	if not (before.retry_farm or after.retry_farm) or after.area_id != before.area_id:
		return
	if after.mode != State.Mode.RETRY_COUNTDOWN and after.mode != State.Mode.FARM:
		return
	var next := _next_area(after.area_id)
	if next == &"" or after.banner_to == next:
		return
	if _gate_with_facts(next, before.level, before.progression_facts) or not _gate_with_facts(next, after.level, after.progression_facts):
		return
	after.banner_from = after.area_id
	after.banner_to = next
	after.banner_ticks_left = 0
	after.banner_go_requested = false
	after.banner_ready_emitted = false

func transition_events(state: State, inputs: Array[State.Event]) -> State.Result:
	var death := false
	var clear := false
	for input in inputs:
		death = death or input.type == State.EventType.PLAYER_DIED
		clear = clear or input.type == State.EventType.CONQUEST_COMPLETED
	if death and clear:
		for input in inputs:
			if input.type == State.EventType.PLAYER_DIED:
				return transition(state, input)
	# ConquestRun publishes the terminal WAVE_COMPLETED and CONQUEST_COMPLETED
	# together. The terminal wave is already represented by BOSS, so consume the
	# validated pair as one clear event; a death in the same batch still wins.
	var terminal_wave: State.Event = null
	var terminal_clear: State.Event = null
	for input in inputs:
		if input.type == State.EventType.WAVE_COMPLETED: terminal_wave = input
		if input.type == State.EventType.CONQUEST_COMPLETED: terminal_clear = input
	if terminal_wave != null and terminal_clear != null and not death:
		var expected_area := state.area_id
		var expected_wave := state.wave
		if state.mode != State.Mode.BOSS and state.mode != State.Mode.BOSS_REMATCH:
			var rejected := State.Result.new()
			rejected.state = state.copy()
			rejected.reason = &"terminal_pair_not_boss"
			return rejected
		if (terminal_wave.area_id != &"" and terminal_wave.area_id != expected_area) or (terminal_clear.area_id != &"" and terminal_clear.area_id != expected_area) or terminal_wave.wave != expected_wave or (terminal_clear.wave > 0 and terminal_clear.wave != expected_wave):
			var stale := State.Result.new()
			stale.state = state.copy()
			stale.reason = &"stale_terminal_pair"
			return stale
		return transition(state, terminal_clear)
	var result := State.Result.new()
	result.state = state.copy()
	var original := state.copy()
	var all_effects: Array[State.Effect] = []
	for input in inputs:
		result = transition(result.state, input)
		if not result.accepted:
			result.state = original
			result.effects.clear()
			return result
		all_effects.append_array(result.effects)
	result.effects = all_effects
	return result

func _start(r: State.Result, e: State.Event) -> void:
	if r.state.mode != State.Mode.IDLE_MENU:
		return _reject(r, &"not_menu")
	if not _selectable(e.selected_area, e.level, r.state.progression_facts):
		return _reject(r, &"area_not_selectable")
	var selected := e.selected_area
	var selected_level := maxi(1, e.level)
	# Validate farm eligibility before touching any run fields.
	if e.farm and not _cleared_with_facts(selected, r.state.progression_facts):
		return _reject(r, &"farm_not_cleared")
	if not e.farm:
		var start_wave := _next_wave(selected, r.state.progression_facts)
		if start_wave <= 0 or start_wave > _final_wave(selected):
			return _reject(r, &"invalid_next_wave")
	r.state.area_id = selected
	r.state.paused = false
	r.state.level = selected_level
	r.state.retry_count = 0
	r.state.farm_death_streak = 0
	r.state.retry_ticks_left = 0
	r.state.death_streak = 0
	r.state.hint_id = &""
	r.state.cycle = 0
	r.state.retry_farm = false
	r.state.checkpoint_farm_area = &""
	r.state.checkpoint_farm_cycle = 0
	r.state.checkpoint_after_clear = false
	_clear_banner(r.state)
	if e.farm:
		_to_farm(r.state, selected, 1)
		_effect(r, &"start_farm", selected)
		return _accept(r)
	var next_wave := _next_wave(selected, r.state.progression_facts)
	r.state.wave = next_wave
	r.state.mode = State.Mode.BOSS if r.state.wave == _final_wave(selected) else State.Mode.CONQUEST
	_effect(r, &"start_conquest", selected, r.state.wave)
	_accept(r)

func _continue(r: State.Result, e: State.Event) -> void:
	if r.state.mode != State.Mode.IDLE_MENU:
		return _reject(r, &"not_menu")
	var projected := reopen(e.last_state, e.selected_area, e.level, r.state.death_streak, r.state.progression_facts)
	if projected == null:
		return _reject(r, &"invalid_continue")
	r.state = projected
	r.state.paused = false
	if r.state.mode == State.Mode.CONQUEST or r.state.mode == State.Mode.BOSS:
		_effect(r, &"start_conquest", r.state.area_id, r.state.wave)
	elif r.state.mode == State.Mode.BOSS_REMATCH:
		_effect(r, &"start_boss_rematch", r.state.area_id, r.state.wave)
	elif r.state.mode == State.Mode.IDLE_MENU:
		pass
	else:
		_effect(r, &"start_farm", r.state.area_id)
	_accept(r)

func reopen(last_state: StringName, area_id: StringName, level: int, death_streak: int = 0, facts: Dictionary = {}) -> State:
	var result := State.new()
	result.level = maxi(1, level)
	result.death_streak = clampi(death_streak, 0, 99)
	result.progression_facts = facts.duplicate(true)
	if not areas.has(area_id):
		return null
	var row := _row(area_id)
	if not row.has("next_wave") or not row.has("final_wave") or _final_wave(area_id) <= 0:
		return null
	result.area_id = area_id
	match last_state:
		&"CONQUEST":
			if not _selectable(area_id, result.level, facts): return null
			var wave_value := _next_wave(area_id, facts)
			if wave_value <= 0 or wave_value > _final_wave(area_id): return null
			result.wave = wave_value
			result.mode = State.Mode.BOSS if wave_value == _final_wave(area_id) else State.Mode.CONQUEST
		&"FARM":
			if not _cleared_with_facts(area_id, facts) or not _selectable(area_id, result.level, facts): return null
			_to_farm(result, area_id, 1)
		&"BOSS_REMATCH":
			if not _cleared_with_facts(area_id, facts) or not _selectable(area_id, result.level, facts): return null
			result.mode = State.Mode.BOSS_REMATCH
			result.wave = _final_wave(area_id)
		&"IDLE_MENU":
			result.mode = State.Mode.IDLE_MENU
		_:
			return null
	return result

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
	r.state.retry_count = 0
	r.state.death_streak = 0
	r.state.retry_farm = false
	r.state.checkpoint_farm_area = &""
	r.state.checkpoint_farm_cycle = 0
	r.state.checkpoint_after_clear = false
	_effect(r, &"checkpoint", r.state.area_id, r.state.wave)
	_accept(r)

func _boss_clear(r: State.Result, e: State.Event) -> void:
	if e.area_id != &"" and e.area_id != r.state.area_id:
		return _reject(r, &"stale_area")
	if e.wave > 0 and e.wave != r.state.wave:
		return _reject(r, &"stale_wave")
	r.state.checkpoint_farm_area = &""
	r.state.checkpoint_farm_cycle = 0
	if not e.confirmed_clear:
		return _reject(r, &"unconfirmed_clear")
	if r.state.mode == State.Mode.BOSS_REMATCH:
		var rematch_area := r.state.area_id
		_to_farm(r.state, rematch_area, 1)
		_effect(r, &"rematch_clear", rematch_area)
		return _accept(r)
	if r.state.mode != State.Mode.BOSS:
		return _reject(r, &"not_boss")
	var area := r.state.area_id
	var completed_farm_cycle := r.state.cycle
	_to_farm(r.state, area, 1)
	_effect(r, &"record_boss_clear", area)
	_effect(r, &"start_farm", area)
	_effect(r, &"checkpoint", area)
	var next := _next_area(area)
	var facts := r.state.progression_facts
	if next != &"" and _gate_with_facts(next, r.state.level, facts):
		r.state.mode = State.Mode.ADVANCE_BANNER
		r.state.banner_from = area
		r.state.banner_to = next
		r.state.banner_ticks_left = int(settings["banner_ticks"])
		r.state.banner_go_requested = false
		r.state.checkpoint_farm_area = area
		r.state.checkpoint_farm_cycle = completed_farm_cycle
		r.state.checkpoint_after_clear = true
		_effect(r, &"advance_banner", area, 0, next, r.state.banner_ticks_left)
	else:
		r.state.checkpoint_farm_area = &""
		r.state.checkpoint_farm_cycle = 0
	_accept(r)

func _death(r: State.Result, e: State.Event) -> void:
	if e.area_id != &"" and e.area_id != r.state.area_id:
		return _reject(r, &"stale_area")
	if e.wave > 0 and e.wave != r.state.wave:
		return _reject(r, &"stale_wave")
	if r.state.mode == State.Mode.BOSS_REMATCH:
		r.state.checkpoint_farm_area = &""
		r.state.checkpoint_farm_cycle = 0
		_to_farm(r.state, r.state.area_id, 1)
		_effect(r, &"rematch_failed", r.state.area_id)
		return _accept(r)
	if r.state.mode == State.Mode.FARM or r.state.mode == State.Mode.ADVANCE_BANNER:
		var area := r.state.area_id
		# Death cancels an active banner. An expired banner's Farm goal-chip target survives retry.
		if r.state.mode == State.Mode.ADVANCE_BANNER:
			_clear_banner(r.state)
		r.state.mode = State.Mode.FARM
		r.state.farm_death_streak = _cap99(r.state.farm_death_streak + 1)
		r.state.death_streak = r.state.farm_death_streak
		r.state.retry_farm = true
		if r.state.farm_death_streak >= 3 and area != &"area_01":
			var lower := _lower_cleared(area, r.state.progression_facts)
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
	r.state.retry_count = _cap99(r.state.retry_count + 1)
	r.state.death_streak = r.state.retry_count
	if bool(settings["auto_retry"]) and r.state.retry_count <= int(settings["retry_limit"]):
		r.state.retry_farm = false
		r.state.mode = State.Mode.RETRY_COUNTDOWN
		r.state.retry_ticks_left = int(settings["retry_delay_ticks"])
		_effect(r, &"retry_countdown", r.state.area_id, r.state.wave, &"", r.state.retry_ticks_left)
		return _accept(r)
	r.state.hint_id = &"get_stronger"
	var fallback := _best_farm_with_facts(r.state.level, r.state.progression_facts)
	if String(settings["fallback_mode"]) == "best_farm" and fallback != &"":
		var from := r.state.area_id
		_to_farm(r.state, fallback, 1)
		_effect(r, &"fallback", from, 0, fallback, 0, r.state.hint_id)
	else:
		var from := r.state.area_id
		r.state.mode = State.Mode.IDLE_MENU
		r.state.retry_ticks_left = 0
		_clear_banner(r.state)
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
		r.state.retry_farm = false
		_effect(r, &"farm_retry", r.state.area_id)
	else:
		r.state.mode = State.Mode.BOSS if r.state.wave >= _final_wave(r.state.area_id) else State.Mode.CONQUEST
		_effect(r, &"retry", r.state.area_id, r.state.wave)
	_accept(r)

func _banner_tick(r: State.Result, ticks: int) -> void:
	if r.state.mode != State.Mode.ADVANCE_BANNER:
		return _reject(r, &"not_banner")
	r.state.banner_ticks_left = maxi(0, r.state.banner_ticks_left - maxi(0, ticks))
	if r.state.banner_ticks_left == 0 and not r.state.banner_ready_emitted:
		r.state.banner_ready_emitted = true
		if bool(settings["auto_advance"]) and _gate_with_facts(r.state.banner_to, r.state.level, r.state.progression_facts):
			r.state.banner_go_requested = true
		else:
			r.state.mode = State.Mode.FARM
			# A manual Go requested before expiry remains pending.
		_effect(r, &"banner_ready", r.state.banner_from, 0, r.state.banner_to)
	_accept(r)

func _go(r: State.Result) -> void:
	if r.state.banner_go_requested:
		return _reject(r, &"duplicate_go")
	if r.state.banner_to == &"" or not _gate_with_facts(r.state.banner_to, r.state.level, r.state.progression_facts):
		return _reject(r, &"advance_gate")
	if r.state.mode != State.Mode.ADVANCE_BANNER and r.state.mode != State.Mode.FARM:
		return _reject(r, &"advance_gate")
	r.state.banner_go_requested = true
	_accept(r)

func _farm_cycle(r: State.Result) -> void:
	if r.state.mode != State.Mode.FARM and r.state.mode != State.Mode.ADVANCE_BANNER:
		return _reject(r, &"not_farm")
	var was_banner := r.state.mode == State.Mode.ADVANCE_BANNER
	var original_area := r.state.area_id
	var completed_cycle := r.state.cycle
	var advancing := r.state.banner_go_requested and _gate_with_facts(r.state.banner_to, r.state.level, r.state.progression_facts)
	r.state.cycle += 1
	r.state.farm_death_streak = 0
	r.state.death_streak = 0
	if not advancing:
		r.state.mode = State.Mode.ADVANCE_BANNER if was_banner else State.Mode.FARM
	# The next cycle may travel. Report the completed cycle in its original area.
	# Merchant stock already advances on each credited wave in the profile runtime.
	_effect(r, &"farm_cycle", original_area)
	r.effects[-1].cycle = completed_cycle
	if completed_cycle % 10 == 0 and completed_cycle > 0:
		_effect(r, &"auto_claim_bounties", original_area)
		r.effects[-1].cycle = completed_cycle
	if advancing:
		var target := r.state.banner_to
		var next_wave := _next_wave(target, r.state.progression_facts)
		if next_wave <= 0 or next_wave > _final_wave(target):
			return _reject(r, &"missing_next_wave")
		r.state.mode = State.Mode.CONQUEST if next_wave < _final_wave(target) else State.Mode.BOSS
		r.state.area_id = target
		r.state.wave = next_wave
		r.state.retry_count = 0
		r.state.retry_farm = false
		r.state.checkpoint_farm_area = original_area
		r.state.checkpoint_farm_cycle = completed_cycle
		r.state.checkpoint_after_clear = false
		_clear_banner(r.state)
		_effect(r, &"start_conquest", target, next_wave)
		_effect(r, &"checkpoint", target, next_wave)
	elif r.state.gate_became_eligible:
		var next_area := _next_area(r.state.area_id)
		r.state.mode = State.Mode.ADVANCE_BANNER
		r.state.banner_from = r.state.area_id
		r.state.banner_to = next_area
		r.state.banner_ticks_left = int(settings["banner_ticks"])
		r.state.checkpoint_farm_area = r.state.area_id
		r.state.checkpoint_farm_cycle = r.state.cycle
		r.state.checkpoint_after_clear = false
		_effect(r, &"advance_banner", r.state.area_id, 0, next_area, r.state.banner_ticks_left)
	_accept(r)

func _menu(r: State.Result) -> void:
	if not r.state.is_running() and r.state.mode != State.Mode.RETRY_COUNTDOWN:
		return _reject(r, &"not_running")
	r.state.mode = State.Mode.IDLE_MENU
	r.state.paused = false
	r.state.retry_ticks_left = 0
	_clear_banner(r.state)
	r.state.retry_farm = false
	r.state.checkpoint_farm_area = &""
	r.state.checkpoint_farm_cycle = 0
	_effect(r, &"return_to_menu", r.state.area_id)
	_accept(r)

func _rematch(r: State.Result, e: State.Event) -> void:
	if r.state.mode != State.Mode.FARM and r.state.mode != State.Mode.IDLE_MENU:
		return _reject(r, &"not_rematchable")
	var selected := e.area_id if e.area_id != &"" else r.state.area_id
	if not _cleared_with_facts(selected, r.state.progression_facts):
		return _reject(r, &"rematch_not_cleared")
	r.state.mode = State.Mode.BOSS_REMATCH
	r.state.area_id = selected
	r.state.wave = _final_wave(selected)
	if r.state.wave <= 0:
		return _reject(r, &"missing_final_wave")
	if e.wave > 0 and e.wave != r.state.wave:
		return _reject(r, &"stale_wave")
	r.state.retry_count = 0
	r.state.retry_farm = false
	r.state.checkpoint_farm_area = &""
	r.state.checkpoint_farm_cycle = 0
	r.state.checkpoint_after_clear = false
	_clear_banner(r.state)
	_effect(r, &"start_boss_rematch", selected, r.state.wave)
	_accept(r)

func _checkpoint_failed(r: State.Result) -> void:
	if r.state.checkpoint_farm_area != &"":
		var original := r.state.checkpoint_farm_area
		var original_cycle := r.state.checkpoint_farm_cycle
		var after_clear := r.state.checkpoint_after_clear
		_to_farm(r.state, original, 1)
		# The failed checkpoint was for the advance after this completed cycle;
		# resume the next unplayed cycle, including cycle 10's bounty/merchant run.
		r.state.cycle = 1 if after_clear else maxi(1, original_cycle + 1)
		r.state.checkpoint_farm_area = &""
		r.state.checkpoint_farm_cycle = 0
		r.state.checkpoint_after_clear = false
		_effect(r, &"checkpoint_failed", original)
		return _accept(r)
	if r.state.mode == State.Mode.ADVANCE_BANNER or r.state.mode == State.Mode.FARM:
		r.state.mode = State.Mode.FARM
		_clear_banner(r.state)
		_effect(r, &"checkpoint_failed", r.state.area_id)
		return _accept(r)
	_reject(r, &"not_farm_checkpoint")

func _to_farm(s: State, area: StringName, cycle_value: int) -> void:
	s.mode = State.Mode.FARM
	s.area_id = area
	s.cycle = maxi(1, cycle_value)
	s.wave = _farm_wave(area)
	s.retry_count = 0
	s.retry_farm = false
	_clear_banner(s)

func _clear_banner(s: State) -> void:
	s.banner_from = &""
	s.banner_to = &""
	s.banner_ticks_left = 0
	s.banner_go_requested = false
	s.banner_ready_emitted = false

func _normalise_progression(raw: Dictionary):
	var rows: Variant = raw.get("areas", raw)
	if not rows is Dictionary:
		return null
	var normalised := {}
	for key in rows:
		var area := StringName(str(key))
		if not areas.has(area):
			return null
		var row: Variant = rows[key]
		if not row is Dictionary:
			return null
		var dynamic := {}
		for field in [&"cleared", &"unlocked", &"next_wave"]:
			if row.has(field):
				var value: Variant = row[field]
				if field == &"next_wave":
					if not value is int or value is bool:
						return null
				else:
					if not value is bool:
						return null
				dynamic[field] = value
		if not dynamic.is_empty():
			normalised[area] = dynamic
	return normalised

func _merge_progression(existing: Dictionary, incoming: Dictionary) -> Dictionary:
	var merged := existing.duplicate(true)
	for key in incoming:
		var row: Dictionary = merged.get(key, {})
		row = row.duplicate(true)
		row.merge(incoming[key], true)
		merged[key] = row
	return merged

func _cap99(value: int) -> int:
	return clampi(value, 0, 99)

func _effect(r: State.Result, kind: StringName, area: StringName = &"", wave_value: int = 0, target: StringName = &"", ticks: int = 0, hint: StringName = &"") -> void:
	var e := State.Effect.new(kind)
	e.area_id = area
	e.wave = wave_value
	e.target_area_id = target
	e.ticks = ticks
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

func _cleared_with_facts(area: StringName, facts: Dictionary) -> bool:
	return bool(_merged_row(area, facts).get("cleared", false))

func _merged_row(area: StringName, facts: Dictionary = {}) -> Dictionary:
	var row := _row(area).duplicate(true)
	var dynamic: Variant = facts.get(area, {})
	if dynamic is Dictionary:
		for field in [&"cleared", &"unlocked", &"next_wave"]:
			if dynamic.has(field):
				row[field] = dynamic[field]
	return row

func _final_wave(area: StringName) -> int:
	var row := _row(area)
	return int(row.get("final_wave", 0)) if row.has("final_wave") else 0

func _farm_wave(area: StringName) -> int:
	var row := _row(area)
	if row.has("farm_wave"):
		return int(row["farm_wave"])
	return 20 if area == &"area_01" else 15

func _next_wave(area: StringName, facts: Dictionary = {}) -> int:
	var row := _merged_row(area, facts)
	return int(row.get("next_wave", 0)) if row.has("next_wave") else 0

func _selectable(area: StringName, level_value: int, facts: Dictionary = {}) -> bool:
	var row := _merged_row(area, facts)
	if not areas.has(area) or not row.has("unlocked") or not row.has("band_start"):
		return false
	if not bool(row["unlocked"]) or level_value < int(row["band_start"]):
		return false
	if row.has("requires") and StringName(str(row["requires"])) != &"":
		return _cleared_with_facts(StringName(str(row["requires"])), facts)
	return true

func _gate(area: StringName, level_value: int) -> bool:
	return _gate_with_facts(area, level_value, {})

func _gate_with_facts(area: StringName, level_value: int, facts: Dictionary) -> bool:
	if not areas.has(area):
		return false
	var row := _merged_row(area, facts)
	if not row.has("requires"):
		return false
	var requirement := StringName(str(row["requires"]))
	var required_cleared := _cleared_with_facts(requirement, facts)
	var unlocked := bool(row.get("unlocked", false))
	var band_start := int(row.get("band_start", 1))
	return requirement != &"" and required_cleared and unlocked and level_value >= band_start

func _next_area(area: StringName) -> StringName:
	var best := &""
	for key in areas:
		var candidate := StringName(str(key))
		var row := _row(candidate)
		if row.has("requires") and StringName(str(row["requires"])) == area and (best == &"" or String(candidate) < String(best)):
			best = candidate
	return best

func _lower_cleared(area: StringName, facts: Dictionary = {}) -> StringName:
	var candidate := area
	var visited: Dictionary = {}
	while areas.has(candidate) and not visited.has(candidate):
		visited[candidate] = true
		var row := _row(candidate)
		if not row.has("requires"):
			return &""
		var required := StringName(str(row["requires"]))
		if required == &"":
			return &""
		if _cleared_with_facts(required, facts):
			return required
		candidate = required
	return &""

func _best_farm(level_value: int) -> StringName:
	return _best_farm_with_facts(level_value, {})

func _best_farm_with_facts(level_value: int, facts: Dictionary) -> StringName:
	var best := &""
	for key in areas:
		var area := StringName(str(key))
		var row := _merged_row(area, facts)
		if _cleared_with_facts(area, facts) and int(row.get("band_start", 1)) <= level_value + 2 and (best == &"" or int(String(area).right(2)) > int(String(best).right(2))):
			best = area
	if best != &"":
		return best
	for key in areas:
		var area := StringName(str(key))
		if _cleared_with_facts(area, facts) and (best == &"" or int(String(area).right(2)) > int(String(best).right(2))):
			best = area
	return best
