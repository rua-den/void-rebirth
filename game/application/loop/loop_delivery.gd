class_name LoopDelivery
extends RefCounted
## Delivery for the pure Loop Director (LOOP_SYSTEMS 1.6): feeds it committed run events,
## persists character.loop.director through the profile runtime and hands the host one pending
## command at a time. It holds no game reference and issues no command itself; MvpGame runs the
## command at a frame boundary through its existing lifecycle paths.

## Loop events of LOOP_SYSTEMS 1.7; the host republishes them.
signal announced(event: Dictionary)

const Director = preload("res://game/application/loop/loop_director.gd")
const State = preload("res://game/application/loop/loop_director_state.gd")

const TICKS_PER_SECOND: float = 60.0
## A hitch never swallows more than this much of the retry countdown.
const MAX_FRAME_SECONDS: float = 0.25

var state := State.new()
var _runtime: V101ProfileRuntime
var _catalog: WorldCatalog
## Static rows of every area that can run, keyed by area id. New areas join by data only.
var _areas: Dictionary = {}
var _observed: Array[Dictionary] = []
var _command: Dictionary = {}
var _countdown_ticks: float = 0.0
var _hold_seconds: float = 0.0
## The area whose deaths raised the "get stronger" hint.
var _hint_area: StringName = &""
## Selection facts that on_step needs, copied out of the profile once per revision.
var _cache_key: Array = []
var _cache_active: bool = false
var _cache_settings: Dictionary = {}
## Diagnostic: how often the character row was copied for `active` and `settings`.
var profile_reads: int = 0


func _init(p_catalog: WorldCatalog, p_runtime: V101ProfileRuntime) -> void:
	_catalog = p_catalog
	_runtime = p_runtime
	for area: AreaDefinition in _catalog.areas:
		if area.playable or (_catalog is AreaCatalog and area.populated):
			_areas[area.id] = {"band_start": area.unlock_min_level, "final_wave": area.final_wave,
				"farm_wave": area.farm_wave, "requires": area.unlock_requires_area_id}


func active() -> bool:
	_refresh_cache()
	return _cache_active


func reset() -> void:
	state = State.new()
	_observed.clear()
	_command.clear()
	_countdown_ticks = 0.0
	_hold_seconds = 0.0
	_hint_area = &""
	_cache_key.clear()


func settings() -> Dictionary:
	_refresh_cache()
	return _cache_settings.duplicate()


func _refresh_cache() -> void:
	var key: Array = [_runtime.is_ready(), _runtime.selected_id(), _runtime.revision()]
	if key == _cache_key:
		return
	_cache_key = key
	profile_reads += 1
	_cache_active = _runtime.has_selected_playable()
	_cache_settings = Director.DEFAULT_SETTINGS.duplicate()
	_cache_settings.merge(_runtime.loop_director_record().get("settings", {}), true)


func record() -> Dictionary:
	return _runtime.loop_director_record()


## Fresh authoritative facts, restricted to the runnable areas. `unlocked` follows the area
## selector: the stored unlock, or the gate of LOOP_SYSTEMS 1.5 (predecessor cleared and level).
func facts() -> Dictionary:
	var character := _runtime.selected_row()
	var level: int = int(character.get("level", 1))
	var rank_id := StringName(character.get("rank_id", "base"))
	var world: Dictionary = _runtime.loop_world()
	var rows: Dictionary = world.get("areas", {})
	var unlocks: Array = world.get("area_unlocks", ["area_01"])
	var progression: Dictionary = {}
	for id: StringName in _areas:
		var row: Dictionary = rows.get(String(id), {})
		progression[id] = {"cleared": bool(row.get("cleared", false)),
			"next_wave": int(row.get("next_wave", 1)), "unlocked": unlocks.has(String(id))}
	for id: StringName in _areas:
		var required: StringName = _areas[id]["requires"]
		if not _catalog.find(id).meets_rank_gate(rank_id):
			progression[id]["unlocked"] = false
		elif required != &"" and progression.has(required) and progression[required]["cleared"] \
				and level >= int(_areas[id]["band_start"]):
			progression[id]["unlocked"] = true
	return {"progression": progression, "level": level}


## The stored area when it can run, else the best selectable one. Never writes the profile.
func resume_area() -> StringName:
	var f := facts()
	var stored := StringName(record().get("last_area", "area_01"))
	if _selectable(stored, f):
		return stored
	var best := &"area_01"
	for area: AreaDefinition in _catalog.areas:
		if _selectable(area.id, f):
			best = area.id
	return best


## T1/T15: validates a start with the Director. `kind`: &"" (menu START), &"farm",
## &"conquest" or &"rematch". An empty result means the Director refuses the start.
func plan_start(area: StringName, kind: StringName = &"") -> Dictionary:
	var f := facts()
	if not f.progression.has(area):
		return {}
	var cleared: bool = f.progression[area]["cleared"]
	if kind == &"" and cleared and record().get("last_state") == "BOSS_REMATCH":
		kind = &"rematch"
	var event: State.Event
	if kind == &"rematch":
		event = State.Event.event(State.EventType.BOSS_REMATCH, area)
		event.level = f.level
	else:
		var farm: bool = kind == &"farm" or (kind == &"" and cleared)
		event = State.Event.start(area, farm, f.level)
	event.progression = f.progression
	var result: State.Result = _director().transition(State.new(), event)
	if not result.accepted:
		return {}
	var next: State = result.state
	if kind == &"farm":
		# A Director-issued farm (T10, T13, post-boss retry) is the same auto run: the death streak
		# and its hint go with it. A menu START passes no kind and resets them.
		next.death_streak = state.death_streak
		next.hint_id = state.hint_id
		if next.area_id == state.area_id:
			next.farm_death_streak = state.farm_death_streak
	return {"state": next, "farm": next.mode == State.Mode.FARM,
		"rematch": next.mode == State.Mode.BOSS_REMATCH, "cleared": cleared, "wave": next.wave,
		"final_wave": int(_areas[area]["final_wave"])}


## Adopts a planned state and records it. Take a capture() first if the start can still fail.
func commit_start(plan: Dictionary) -> void:
	_observed.clear()
	_command.clear()
	_countdown_ticks = 0.0
	state = (plan["state"] as State).copy()
	_offer_open_gate()
	# A gate that opened by level is stored when the run enters it, or last_area would not be
	# a valid record and a quit could not resume there.
	if gate_open(state.area_id):
		_runtime.note_area_unlocked(state.area_id)
	_persist()


## Everything a failed save or start must give back: the state, what is still due to run and the
## stored record itself (the state before a first START cannot rewrite the record).
func capture() -> Dictionary:
	return {"state": state.copy(), "command": _command.duplicate(), "hold": _hold_seconds,
		"countdown": _countdown_ticks, "hint_area": _hint_area, "record": record().duplicate(true)}


func recover(captured: Dictionary) -> void:
	_command = (captured["command"] as Dictionary).duplicate()
	_hold_seconds = captured["hold"]
	_countdown_ticks = captured["countdown"]
	_hint_area = captured["hint_area"]
	state = (captured["state"] as State).copy()
	var stored: Dictionary = (captured["record"] as Dictionary).duplicate(true)
	stored.erase("settings")
	if not stored.is_empty():
		_runtime.note_loop_director(stored)


## True when the Director's next run of this area is a farm, although the failed run is not.
func farms_next() -> bool:
	return state.mode == State.Mode.FARM or (state.mode == State.Mode.RETRY_COUNTDOWN and state.retry_farm)


func farm_command() -> Dictionary:
	# Explicit Retry may retry a held departure, using the original death scope.
	var queued := _scoped_pending_command()
	if queued.has("fallback_generation") and queued.get("kind") == &"farm" \
			and queued.get("area") == state.area_id:
		return queued.duplicate()
	return {"kind": &"farm", "area": state.area_id, "rollback": state.copy(),
		"character": _runtime.selected_id(), "attempt": _runtime.selected_attempt_counter()}


## An advance that could not reserve its attempt stays on the running farm; the next farm
## boundary asks for it again.
func defer(command: Dictionary) -> void:
	_command.clear()
	state = (command["rollback"] as State).copy()
	_persist()


## A manual RETRY (the button) while the death screen shows. `run_*` describe the retried run.
func note_retry(run_area: StringName, run_farm: bool, run_wave: int) -> void:
	_command.clear()
	_countdown_ticks = 0.0
	if state.mode == State.Mode.RETRY_COUNTDOWN:
		_apply(State.Event.ticks(State.EventType.RETRY_TICK, state.retry_ticks_left))
		_command.clear()
		return
	var next := state.copy()
	next.area_id = run_area
	next.wave = run_wave
	next.level = facts().level
	next.progression_facts = facts().progression
	if run_farm:
		next.mode = State.Mode.FARM
		next.cycle = maxi(1, next.cycle)
	else:
		var last: bool = run_wave >= int(_areas.get(run_area, {}).get("final_wave", 30))
		next.mode = State.Mode.BOSS if last else State.Mode.CONQUEST
	state = next
	_persist()


func observe(type: StringName, wave: int, farm: bool) -> void:
	_observed.append({"type": type, "wave": wave, "farm": farm})


## LOOP_SYSTEMS 1.6 on_step_events: called once per resolved step, before the checkpoint.
func on_step(failed: bool, run: ConquestRun, generation: int) -> void:
	var observed := _observed.duplicate()
	_observed.clear()
	# Most steps carry nothing for the Director; leave before touching the profile.
	if state.mode == State.Mode.IDLE_MENU \
			or (observed.is_empty() and not failed and state.mode != State.Mode.ADVANCE_BANNER):
		return
	if not active():
		return
	var before := state.mode
	var inputs: Array[State.Event] = []
	if failed:
		# A death in the same step as a boss kill wins (LOOP_SYSTEMS 1.8a).
		# The player can die in an intermission, when the Director already counts the next wave;
		# the existing retry replays the run's wave, so follow it.
		if not run.farm and state.mode in [State.Mode.CONQUEST, State.Mode.BOSS]:
			state = state.copy()
			state.wave = run.wave
			state.mode = State.Mode.BOSS if run.is_boss_wave() else State.Mode.CONQUEST
		inputs.append(State.Event.event(State.EventType.PLAYER_DIED, state.area_id))
	else:
		for entry: Dictionary in observed:
			if entry["type"] == ConquestEvent.CONQUEST_COMPLETED:
				inputs.append(State.Event.event(State.EventType.CONQUEST_COMPLETED, state.area_id, entry["wave"]))
			elif entry["farm"]:
				inputs.append(State.Event.event(State.EventType.FARM_CYCLE_COMPLETED))
			else:
				inputs.append(State.Event.event(State.EventType.WAVE_COMPLETED, state.area_id, entry["wave"]))
	# The banner counts simulation ticks, starting with the step after it opened.
	if before == State.Mode.ADVANCE_BANNER and not failed:
		_apply(State.Event.ticks(State.EventType.BANNER_TICK, 1))
	if inputs.is_empty():
		return
	var f := facts()
	for input: State.Event in inputs:
		input.level = f.level
		input.progression = f.progression
		if input.type == State.EventType.CONQUEST_COMPLETED:
			input.confirmed_clear = bool(f.progression.get(state.area_id, {}).get("cleared", false))
	var fought := state.area_id
	var result: State.Result = _director().transition_events(state, inputs) if inputs.size() > 1 \
		else _director().transition(state, inputs[0])
	# The hint has done its job once a wave or farm cycle completes in the area that raised it.
	if _accept(result, generation) and not failed and fought == _hint_area:
		state.hint_id = &""
		_hint_area = &""


## Retry countdown (LOOP_SYSTEMS 1.6): presentation frames in real seconds, the same at every
## HUD speed, so CANCEL stays reachable (owner approved 2026-12-23).
func tick_frame(delta: float, _time_scale: int) -> void:
	_hold_seconds = maxf(0.0, _hold_seconds - clampf(delta, 0.0, MAX_FRAME_SECONDS))
	if state.mode != State.Mode.RETRY_COUNTDOWN:
		return
	_countdown_ticks += clampf(delta, 0.0, MAX_FRAME_SECONDS) * TICKS_PER_SECOND
	var whole := int(_countdown_ticks + 0.000001)
	if whole > 0:
		_countdown_ticks -= whole
		_apply(State.Event.ticks(State.EventType.RETRY_TICK, whole))


## The pending command, or empty until its retry delay expires.
func pending_command() -> Dictionary:
	var queued := _scoped_pending_command()
	return {} if _hold_seconds > 0.0 else queued


## A command made for another character or attempt is dropped even while held.
func _scoped_pending_command() -> Dictionary:
	if not _command.is_empty() and (_command["character"] != _runtime.selected_id()
			or _command["attempt"] != _runtime.selected_attempt_counter()):
		_command.clear()
	return _command


## A command that could not save yet is kept and offered again shortly.
func hold(command: Dictionary) -> void:
	_command = command
	_hold_seconds = float(settings()["retry_delay_ticks"]) / TICKS_PER_SECOND


func command_done() -> void:
	_command.clear()


## The retry could not start (for example a failed reservation save): count down again.
func retry_failed(command: Dictionary) -> void:
	_command.clear()
	state = command["rollback"]
	state.retry_ticks_left = int(settings()["retry_delay_ticks"])
	_persist()


func go() -> bool:
	if not _apply(State.Event.event(State.EventType.GO)):
		return false
	_persist()
	return true


## "Stay": close the banner now and keep the Go target on the HUD (T6).
func stay() -> bool:
	if state.mode != State.Mode.ADVANCE_BANNER or state.banner_go_requested:
		return false
	var quiet := settings()
	quiet["auto_advance"] = false
	var result: State.Result = Director.new(_areas, quiet).transition(state,
		State.Event.ticks(State.EventType.BANNER_TICK, state.banner_ticks_left))
	return _accept(result)


## Cancels the retry countdown; the death screen stays and the Director goes inactive.
func cancel_retry() -> bool:
	if state.mode != State.Mode.RETRY_COUNTDOWN:
		return false
	return menu()


## T14. The persisted state becomes IDLE_MENU; death_streak and last_area are kept.
func menu() -> bool:
	_command.clear()
	_observed.clear()
	if state.mode == State.Mode.IDLE_MENU:
		return false
	var accepted := _apply(State.Event.event(State.EventType.RETURN_TO_MENU))
	if accepted:
		_persist()
	return accepted


## T4/T5: a checkpoint that could not be written never advances; the run stays on Farm.
func checkpoint_failed() -> void:
	_command.clear()
	if _apply(State.Event.event(State.EventType.CHECKPOINT_FAILED)):
		_offer_open_gate()
		_persist()


func next_area(area: StringName) -> StringName:
	for definition: AreaDefinition in _catalog.areas:
		if _areas.has(definition.id) and _areas[definition.id]["requires"] == area:
			return definition.id
	return &""


func gate_open(area: StringName) -> bool:
	if not _areas.has(area) or _areas[area]["requires"] == &"":
		return false
	var f := facts()
	return _selectable(area, f)


func area_name(area: StringName) -> String:
	var definition := _catalog.find(area)
	return String(area) if definition == null else definition.display_name


## Detached values for the view model.
func read_model(attempt_id: int) -> Dictionary:
	var target := state.banner_to
	return {"mode": String(state.mode_name()), "area_id": String(state.area_id),
		"retry_farm": state.retry_farm, "cycle": state.cycle, "death_streak": state.death_streak,
		"retry_ticks_left": state.retry_ticks_left, "hint_id": String(state.hint_id),
		"target_area_id": String(target), "target_name": "" if target == &"" else area_name(target),
		"banner_ticks_left": state.banner_ticks_left, "go_requested": state.banner_go_requested,
		"go_available": target != &"" and gate_open(target),
		"settings": settings(), "scope": {"character_id": String(_runtime.selected_id()), "attempt": attempt_id}}


func _director() -> Director:
	return Director.new(_areas, settings())


func _selectable(area: StringName, f: Dictionary) -> bool:
	if not _areas.has(area) or not f.progression[area]["unlocked"]:
		return false
	var required: StringName = _areas[area]["requires"]
	return f.level >= int(_areas[area]["band_start"]) \
		and (required == &"" or bool(f.progression.get(required, {}).get("cleared", false)))


## A farm entered with the next gate already open keeps the "Go" target (T6). The banner
## itself is never restored from a save.
func _offer_open_gate() -> void:
	if state.mode != State.Mode.FARM or state.banner_to != &"":
		return
	var target := next_area(state.area_id)
	if target == &"" or not gate_open(target):
		return
	state.banner_from = state.area_id
	state.banner_to = target
	state.banner_ready_emitted = true


func _apply(input: State.Event) -> bool:
	return _accept(_director().transition(state, input))


func _accept(result: State.Result, generation: int = -1) -> bool:
	if not result.accepted:
		return false
	var before := state
	state = result.state
	for effect: State.Effect in result.effects:
		_deliver(effect, before, generation)
	if state.mode != before.mode or state.area_id != before.area_id:
		announced.emit({"type": "loop_transition", "from": String(before.mode_name()),
			"to": String(state.mode_name()), "reason": "" if result.effects.is_empty() else String(result.effects[0].kind)})
	if state.mode != before.mode or state.area_id != before.area_id or state.death_streak != before.death_streak:
		# A cross-area death still belongs to its source until the replacement is reserved.
		_persist(before if _command.has("fallback_generation") else state)
	return true


func _deliver(effect: State.Effect, before: State, generation: int) -> void:
	if effect.kind in [&"fallback", &"farm_demote", &"defeat_screen"]:
		_hint_area = effect.area_id
	match effect.kind:
		&"retry_countdown", &"farm_retry_countdown":
			_countdown_ticks = 0.0
			announced.emit({"type": "loop_retry_countdown", "ticks_left": effect.ticks,
				"death_streak": state.death_streak})
		&"auto_claim_bounties":
			_runtime.auto_claim_bounties()
		&"retry", &"farm_retry":
			_queue(&"retry", state.area_id, before)
		&"fallback", &"farm_demote":
			# T13 carries its hint on the effect only; keep it on the state so it can be shown.
			if effect.hint_id != &"":
				state.hint_id = effect.hint_id
			_queue(&"farm", effect.target_area_id, before)
			if effect.target_area_id != effect.area_id:
				_command["fallback_generation"] = generation
				_command["fallback_source_area"] = effect.area_id
			announced.emit({"type": "loop_fallback", "from_area": String(effect.area_id),
				"to_area": String(effect.target_area_id), "hint_id": String(effect.hint_id)})
		&"rematch_failed":
			_queue(&"farm", effect.area_id, before)
		&"start_conquest":
			_queue(&"conquest", effect.area_id, before)
		&"advance_banner":
			announced.emit({"type": "loop_advance_banner", "from_area": String(effect.area_id),
				"to_area": String(effect.target_area_id), "ticks_left": effect.ticks})
	# `checkpoint`, `record_boss_clear` and the farm that follows a clear already happen in the
	# existing run (ConquestRun schedules them). Merchant effects belong to later work.


func _queue(kind: StringName, area: StringName, rollback: State) -> void:
	_command = {"kind": kind, "area": area, "rollback": rollback,
		"character": _runtime.selected_id(), "attempt": _runtime.selected_attempt_counter()}


func _persist(source: State = null) -> void:
	var record_state := state if source == null else source
	if not active() or record_state.area_id == &"":
		return
	var last := "IDLE_MENU"
	match record_state.mode:
		State.Mode.CONQUEST, State.Mode.BOSS:
			last = "CONQUEST"
		State.Mode.RETRY_COUNTDOWN:
			last = "FARM" if record_state.retry_farm else "CONQUEST"
		State.Mode.FARM, State.Mode.ADVANCE_BANNER:
			last = "FARM"
		State.Mode.BOSS_REMATCH:
			last = "BOSS_REMATCH"
	_runtime.note_loop_director({"last_state": last, "last_area": String(record_state.area_id),
		"death_streak": clampi(state.death_streak, 0, V101LoopSaveBlocks.MAX_DEATH_STREAK)})
