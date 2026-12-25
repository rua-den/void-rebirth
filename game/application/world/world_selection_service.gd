class_name WorldSelectionService
extends RefCounted
## Per-character selection boundary. Presentation may query rows, but all mutations pass here.

enum Result { OK, INVALID_CATALOG, UNKNOWN_AREA, LOCKED_AREA, UNPLAYABLE_AREA, NOT_MENU, INVALID_COMPLETION, LEVEL_GATE }
enum AppState { MENU, RUN_ACTIVE }
enum RunMode { NONE, CONQUEST, FARM }

var catalog: WorldCatalog
var progression: WorldProgressionState
var selected_area_id: StringName = &"area_01"
var app_state: AppState = AppState.MENU
var active_area_id: StringName = &""
var active_attempt_id: int = 0
var active_run_mode: RunMode = RunMode.NONE
var _completion_ids: Dictionary = {}
var character_level: int = 1
var character_rank: StringName = AttributeAllocation.BASE
var owner_character_id: StringName = &""
var owner_session_generation: int = 0
var _bound_run: ConquestRun = null


func _init(p_catalog: WorldCatalog, p_progression: WorldProgressionState) -> void:
	catalog = p_catalog
	progression = p_progression
	if catalog is AreaCatalog and progression != null:
		progression.ensure_catalog(catalog)


func is_valid() -> bool:
	return catalog != null and catalog.configure() and progression != null and progression.validate(catalog).is_valid() and _catalog_shapes_valid()


func can_display(area_id: StringName) -> bool:
	return is_valid() and catalog.find(area_id) != null


func can_select(area_id: StringName) -> bool:
	var area: AreaDefinition = catalog.find(area_id) if is_valid() else null
	return app_state == AppState.MENU and area != null and _is_selectable_content(area) and progression.contains(area_id) and _level_gate_met(area)


func select(area_id: StringName) -> Result:
	if not is_valid():
		return Result.INVALID_CATALOG
	if app_state != AppState.MENU:
		return Result.NOT_MENU
	var area: AreaDefinition = catalog.find(area_id)
	if area == null:
		return Result.UNKNOWN_AREA
	if not progression.contains(area_id):
		return Result.LOCKED_AREA
	if not _is_selectable_content(area):
		return Result.UNPLAYABLE_AREA
	if not _valid_area_shape(area):
		return Result.INVALID_CATALOG
	if not _level_gate_met(area):
		return Result.LEVEL_GATE
	selected_area_id = area_id
	return Result.OK


func start(attempt_id: int, level: int = -1) -> Result:
	if not is_valid():
		return Result.INVALID_CATALOG
	if app_state != AppState.MENU:
		return Result.NOT_MENU
	var area: AreaDefinition = catalog.find(selected_area_id)
	if area == null:
		return Result.UNKNOWN_AREA
	if not progression.contains(selected_area_id):
		return Result.LOCKED_AREA
	if not _is_selectable_content(area):
		return Result.UNPLAYABLE_AREA
	if not _valid_area_shape(area):
		return Result.INVALID_CATALOG
	if attempt_id < 1:
		return Result.INVALID_COMPLETION
	var proposed_level := character_level if level < 0 else maxi(1, level)
	if not _level_gate_met(area, proposed_level):
		return Result.LEVEL_GATE
	if level >= 0:
		set_character_level(level)
	active_area_id = selected_area_id
	active_attempt_id = attempt_id
	active_run_mode = RunMode.CONQUEST
	app_state = AppState.RUN_ACTIVE
	owner_character_id = &""
	owner_session_generation = 0
	_bound_run = null
	return Result.OK


## D04: a character with completed conquest starts directly in farm from the menu.
func start_farm(attempt_id: int, conquest_complete: bool = false, level: int = -1) -> Result:
	if not is_valid():
		return Result.INVALID_CATALOG
	if app_state != AppState.MENU:
		return Result.NOT_MENU
	var area: AreaDefinition = catalog.find(selected_area_id)
	if area == null:
		return Result.UNKNOWN_AREA
	# W2's fixture has no per-area rows; retain its explicit legacy argument.
	var policy: FarmEntryPolicy.Result
	if _has_area_rows():
		policy = FarmEntryPolicy.can_start_from_progression(selected_area_id, _is_selectable_content(area) and progression.contains(selected_area_id), progression)
	else:
		policy = FarmEntryPolicy.can_start_from_menu(selected_area_id, _is_selectable_content(area) and progression.contains(selected_area_id), conquest_complete)
	if policy == FarmEntryPolicy.Result.NOT_CONQUERED or policy == FarmEntryPolicy.Result.AREA_NOT_PLAYABLE:
		return Result.LOCKED_AREA if policy == FarmEntryPolicy.Result.NOT_CONQUERED else Result.UNPLAYABLE_AREA
	var result: Result = start(attempt_id, level)
	if result == Result.OK:
		active_run_mode = RunMode.FARM
	return result


## Content of the run accepted by start()/start_farm(): pass its enemy_builder to
## CombatSession.start() and its leveling_table to the reward publisher.
func run_content() -> AreaRunContent:
	return null if app_state != AppState.RUN_ACTIVE else AreaRunContent.for_area(active_area_id)


## The one live entry for any area: starts the director on the accepted conquest or farm run
## and binds that run here so its clears are recorded. Call after the player is registered.
## `start_wave` 0 resumes the stored frontier (the boss once the area is cleared).
func launch(director: ConquestDirector, player: ActorRef, run_seed: int, start_wave: int = 0) -> bool:
	var area: AreaDefinition = catalog.find(active_area_id)
	if app_state != AppState.RUN_ACTIVE or area == null or _bound_run != null:
		return false
	if active_run_mode == RunMode.FARM:
		director.start_farm(player, run_seed, active_area_id)
	else:
		var row := progression.area_progress(active_area_id)
		var wave := start_wave
		if wave < 1:
			wave = area.boss_wave if bool(row.get("cleared", false)) else int(row.get("next_wave", 1))
		director.begin(player, run_seed, wave, _terminal_wave(area), active_area_id)
	if director.run.area_id != active_area_id:
		return false
	_bound_run = director.run
	owner_character_id = director.run.character_id
	owner_session_generation = director.run.session_generation
	return true


## Records a director event of the launched run: cleared waves and boss clears, with the
## level unlocks they allow. Other events, farm waves and rematch waves change nothing.
func record(event: ConquestEvent, level: int) -> Result:
	set_character_level(level)
	if event != null and event.type == ConquestEvent.CONQUEST_COMPLETED:
		return consume_conquest_completed(event, level)
	return consume_wave_completed(event)


## The saved world block of a v4 character (areas, unlocks). Null for a malformed or empty
## block: it must never stand in for a new character and be written back.
static func state_from_block(block: Dictionary, p_catalog: AreaCatalog) -> WorldProgressionState:
	return WorldProgressionState.from_wire_snapshot(block, p_catalog)


## Retries the director's failed run on the session's new attempt and follows it, so the clears
## of the retried run are still accepted.
func retry(director: ConquestDirector, player: ActorRef) -> bool:
	if not director.retry(player):
		return false
	active_attempt_id = director.run.attempt_id
	if _bound_run == director.run:
		owner_session_generation = director.run.session_generation
	return true


func stop_or_leave() -> void:
	app_state = AppState.MENU
	active_area_id = &""
	active_attempt_id = 0
	active_run_mode = RunMode.NONE
	owner_character_id = &""
	owner_session_generation = 0
	_bound_run = null


## Binds the authored per-area wave values to the existing pure run state machine.
## No run is allocated by this service; the caller owns its lifecycle.
func configure_run(run: ConquestRun, p_character_id: StringName = &"", p_session_generation: int = 0) -> Array[ConquestEvent]:
	if run == null or app_state != AppState.RUN_ACTIVE:
		return []
	# A run is a single immutable binding.  Reconfiguring even the same object
	# would let a caller rewrite the owner tuple after events were published.
	if _bound_run != null:
		return []
	var area := catalog.find(active_area_id)
	if area == null:
		return []
	if not _valid_area_shape(area):
		return []
	if _has_area_rows() and (p_character_id == &"" or p_session_generation < 1):
		return []
	owner_character_id = p_character_id
	owner_session_generation = p_session_generation
	var row := progression.area_progress(active_area_id)
	var next_wave := int(row.get("next_wave", 1))
	if active_run_mode == RunMode.CONQUEST and _has_area_rows() and bool(row.get("cleared", false)):
		next_wave = area.boss_wave
	var terminal_wave := _terminal_wave(area)
	# Legacy WorldCatalog runs retain ConquestRun's empty area ID.  That keeps
	# their Farm repeats on the D04 120-tick cadence; AreaCatalog is the opt-in
	# path for scoped 180-tick Farm repeats.
	var run_area_id: StringName = active_area_id if _has_area_rows() else &""
	if active_run_mode == RunMode.FARM:
		var farm_events := run.begin_farm(active_attempt_id, _farm_wave(area), terminal_wave, run_area_id, owner_character_id, owner_session_generation)
		_bound_run = run
		return farm_events
	else:
		var conquest_events := run.begin(active_attempt_id, next_wave, terminal_wave, _farm_wave(area), run_area_id, owner_character_id, owner_session_generation)
		_bound_run = run
		return conquest_events

func retry_bound_run(new_attempt_id: int, new_session_generation: int) -> Array[ConquestEvent]:
	if _bound_run == null or new_attempt_id <= active_attempt_id or new_session_generation <= owner_session_generation:
		return []
	if _bound_run.phase != ConquestRun.Phase.FAILED:
		return []
	var events := _bound_run.retry(new_attempt_id, new_session_generation)
	if events.is_empty():
		return []
	active_attempt_id = new_attempt_id
	owner_session_generation = new_session_generation
	return events


func consume_wave_completed(event: ConquestEvent) -> Result:
	if event == null or event.type != ConquestEvent.WAVE_COMPLETED or app_state != AppState.RUN_ACTIVE or active_run_mode != RunMode.CONQUEST:
		return Result.INVALID_COMPLETION
	var area := catalog.find(active_area_id)
	if area == null or event.wave >= area.boss_wave or not _event_belongs(event) or event.attempt_id != active_attempt_id:
		return Result.INVALID_COMPLETION
	if _has_area_rows() and event != _bound_run.last_wave_completed():
		return Result.INVALID_COMPLETION
	var expected_identity := StringName("completed|a%d|w%d|c%d" % [event.attempt_id, event.wave, event.cycle])
	if event.identity != expected_identity:
		return Result.INVALID_COMPLETION
	return Result.OK if progression.record_wave_completed(active_area_id, event.wave, catalog) else Result.INVALID_COMPLETION


## Accept only the current run's successful F07 terminal event. Unlock is idempotent and never
## changes selected_area_id; stopping/returning to menu remains an explicit application action.
func consume_conquest_completed(event: ConquestEvent, level: int = -1) -> Result:
	if event == null or event.type != ConquestEvent.CONQUEST_COMPLETED:
		return Result.INVALID_COMPLETION
	var area := catalog.find(active_area_id)
	var expected_identity := StringName("conquest_completed|a%d|w%d" % [event.attempt_id, event.wave])
	if area == null or app_state != AppState.RUN_ACTIVE or active_run_mode != RunMode.CONQUEST or event.wave != _terminal_wave(area) or event.identity != expected_identity or not _event_belongs(event) or event.attempt_id != active_attempt_id:
		return Result.INVALID_COMPLETION
	if _has_area_rows() and event != _bound_run.completed_event():
		return Result.INVALID_COMPLETION
	var scoped_completion_id := StringName("%s|%s" % [active_area_id, event.identity])
	if _completion_ids.has(scoped_completion_id):
		return Result.OK
	var row := progression.area_progress(active_area_id)
	if _has_area_rows() and (row.is_empty() or (not bool(row.get("cleared", false)) and int(row.get("next_wave", 0)) != area.boss_wave)):
		return Result.INVALID_COMPLETION
	if _has_area_rows() and not progression.record_boss_clear(active_area_id, event.wave, catalog):
		return Result.INVALID_COMPLETION
	if level >= 0:
		set_character_level(level)
	var next_area: AreaDefinition = catalog.next_after(active_area_id)
	if next_area == null:
		_completion_ids[scoped_completion_id] = true
		return Result.OK
	if _has_area_rows():
		if level < 0:
			progression.unlock_eligible(catalog, character_level, character_rank)
	else:
		progression.unlock(next_area.id, catalog)
	_completion_ids[scoped_completion_id] = true
	return Result.OK


func set_character_progress(level: int, rank_id: StringName) -> void:
	character_rank = rank_id
	set_character_level(level)


func set_character_level(level: int) -> void:
	character_level = maxi(1, level)
	if _has_area_rows():
		progression.unlock_eligible(catalog, character_level, character_rank)


func _has_area_rows() -> bool:
	return catalog is AreaCatalog

func _terminal_wave(area: AreaDefinition) -> int:
	return area.final_wave if _has_area_rows() else WaveFixture.FINAL_WAVE

func _farm_wave(area: AreaDefinition) -> int:
	return area.farm_wave if _has_area_rows() else WaveFixture.FARM_WAVE

func _is_selectable_content(area: AreaDefinition) -> bool:
	return area != null and (area.playable or (_has_area_rows() and area.populated))

func _valid_area_shape(area: AreaDefinition) -> bool:
	return not _has_area_rows() or (area != null and area.boss_wave == area.final_wave)

func _catalog_shapes_valid() -> bool:
	if not _has_area_rows():
		return true
	for area: AreaDefinition in catalog.areas:
		if area != null and area.populated and not _valid_area_shape(area):
			return false
	return true


func _level_gate_met(area: AreaDefinition, proposed_level: int = -1) -> bool:
	if not _has_area_rows() or area.id == &"area_01":
		return true
	var effective_level := character_level if proposed_level < 0 else maxi(1, proposed_level)
	return area.meets_rank_gate(character_rank) and progression.is_cleared(area.unlock_requires_area_id) \
		and effective_level >= area.unlock_min_level

func _event_belongs(event: ConquestEvent) -> bool:
	if not _has_area_rows():
		return true
	# AreaCatalog events must come from the one run bound to this service.  The
	# attempt may advance on retry without rebinding the run; stale events from
	# the prior attempt must still fail closed.
	if _bound_run == null or event.attempt_id != _bound_run.attempt_id or event.cycle != 0:
		return false
	if event.area_id != active_area_id:
		return false
	if event.character_id != owner_character_id:
		return false
	if event.session_generation != _bound_run.session_generation:
		return false
	return true
