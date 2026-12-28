class_name ConquestRun
extends RefCounted
## Pure run state machine (D01/D02/D03/D04). The application calls step() once per host step
## in D11-b phase 5(d) with the observed facts; it returns the events to publish. Wave 1..29
## are ordinary, `final_wave` is the boss wave, afterwards farm cycles of WaveFixture.FARM_WAVE.

enum Phase { WAVE, INTERMISSION, FAILED }

var phase: Phase = Phase.WAVE
var attempt_id: int = 0
var wave: int = 1
var cycle: int = 0
var final_wave: int = WaveFixture.FINAL_WAVE
var farm_wave: int = WaveFixture.FARM_WAVE
var area_id: StringName = &""
var character_id: StringName = &""
var session_generation: int = 0
var repeating_chapters := false
var farm: bool = false
var wave_tick: int = 0
var intermission_left: int = 0
var enraged: bool = false
var tick: int = 0
var _event_id: int = 0
var _completed: ConquestEvent = null
var _last_wave_completed: ConquestEvent = null


## Starts the run at `start_wave`; returns the wave_started event.
func begin(p_attempt_id: int, start_wave: int = 1, p_final_wave: int = WaveFixture.FINAL_WAVE, p_farm_wave: int = WaveFixture.FARM_WAVE, p_area_id: StringName = &"", p_character_id: StringName = &"", p_session_generation: int = 0) -> Array[ConquestEvent]:
	final_wave = p_final_wave
	farm_wave = p_farm_wave
	area_id = p_area_id
	character_id = p_character_id
	session_generation = p_session_generation
	wave = start_wave
	cycle = 0
	farm = false
	_completed = null
	return _start_attempt(p_attempt_id)


## Starts the endless farm after a persisted conquest outcome in a fresh session/attempt.
func begin_farm(p_attempt_id: int, p_farm_wave: int = WaveFixture.FARM_WAVE, p_final_wave: int = WaveFixture.FINAL_WAVE, p_area_id: StringName = &"", p_character_id: StringName = &"", p_session_generation: int = 0) -> Array[ConquestEvent]:
	final_wave = p_final_wave
	farm_wave = p_farm_wave
	area_id = p_area_id
	character_id = p_character_id
	session_generation = p_session_generation
	wave = farm_wave
	cycle = 1
	farm = true
	_completed = null
	return _start_attempt(p_attempt_id)


func is_boss_wave() -> bool:
	return not farm and wave == final_wave


func conquered() -> bool:
	return _completed != null or farm


## The single logical ConquestCompleted event, or null before conquest. Same instance every call.
func completed_event() -> ConquestEvent:
	return _completed

func last_wave_completed() -> ConquestEvent:
	return _last_wave_completed


## Retry (D02/D03): only from FAILED; same wave/cycle, new attempt, fresh per-attempt state.
func retry(p_attempt_id: int, p_session_generation: int = -1) -> Array[ConquestEvent]:
	if phase != Phase.FAILED or p_attempt_id <= attempt_id:
		return []
	if p_session_generation >= 0 and p_session_generation <= session_generation:
		return []
	if p_session_generation >= 0:
		session_generation = p_session_generation
	return _start_attempt(p_attempt_id)


## D15-j: true exactly once per attempt when the living boss reaches hp*2 <= max_hp.
func check_enrage(boss_hp: int, boss_max_hp: int) -> Array[ConquestEvent]:
	if phase != Phase.WAVE or not is_boss_wave() or enraged or boss_hp <= 0:
		return []
	if boss_hp * 2 > boss_max_hp:
		return []
	enraged = true
	return [_event(ConquestEvent.BOSS_ENRAGED, &"enraged")]


## Phase 5(d): player death first, then wave completion, then conquest completion.
func step(player_alive: bool, pending: int, live: int, boss_dead: bool) -> Array[ConquestEvent]:
	var events: Array[ConquestEvent] = []
	if phase == Phase.FAILED:
		return events
	tick += 1
	if not player_alive:
		phase = Phase.FAILED
		events.append(_failed_event(&"player_died"))
		return events
	if phase == Phase.INTERMISSION:
		intermission_left -= 1
		if intermission_left <= 0:
			_last_wave_completed = null
			_advance_wave()
			phase = Phase.WAVE
			wave_tick = 0
			events.append(_event(ConquestEvent.WAVE_STARTED, &"started"))
		return events
	wave_tick += 1
	var done: bool = boss_dead if is_boss_wave() else (pending == 0 and live == 0)
	if not done:
		return events
	events.append(_event(ConquestEvent.WAVE_COMPLETED, &"completed"))
	phase = Phase.INTERMISSION
	_last_wave_completed = events.back()
	intermission_left = WaveFixture.FARM_INTERMISSION_TICKS if (farm and area_id != &"") else WaveFixture.INTERMISSION_TICKS
	if repeating_chapters:
		intermission_left = 120
	elif is_boss_wave() and _completed == null:
		_completed = _event(ConquestEvent.CONQUEST_COMPLETED, &"")
		_completed.identity = StringName("conquest_completed|a%d|w%d" % [attempt_id, wave])
		events.append(_completed)
		intermission_left = WaveFixture.FARM_INTERMISSION_TICKS
	return events


## Fails the attempt for a non-combat reason (for example a scheduled spawn that could not be
## placed). Never completes the wave. Retry is allowed afterwards.
func fail(reason: StringName) -> Array[ConquestEvent]:
	if phase == Phase.FAILED:
		return []
	phase = Phase.FAILED
	return [_failed_event(reason)]


func _failed_event(reason: StringName) -> ConquestEvent:
	var event: ConquestEvent = _event(ConquestEvent.RUN_FAILED, &"failed")
	event.reason = reason
	return event


func _advance_wave() -> void:
	if farm:
		cycle += 1
	elif repeating_chapters and wave >= final_wave:
		enraged = false
		cycle += 1
		wave = 1
	elif wave >= final_wave:
		farm = true
		wave = farm_wave
		cycle = 1
		_last_wave_completed = null
	else:
		wave += 1


func _start_attempt(p_attempt_id: int) -> Array[ConquestEvent]:
	attempt_id = p_attempt_id
	phase = Phase.WAVE
	wave_tick = 0
	intermission_left = 0
	enraged = false
	_event_id = 0
	_last_wave_completed = null
	return [_event(ConquestEvent.WAVE_STARTED, &"started")]


func _event(type: StringName, tag: StringName) -> ConquestEvent:
	_event_id += 1
	var event := ConquestEvent.new()
	event.type = type
	event.attempt_id = attempt_id
	event.event_id = _event_id
	event.tick = tick
	event.wave = wave
	event.cycle = cycle
	event.area_id = area_id
	event.character_id = character_id
	event.session_generation = session_generation
	event.identity = StringName("%s|a%d|w%d|c%d" % [tag, attempt_id, wave, cycle])
	return event
