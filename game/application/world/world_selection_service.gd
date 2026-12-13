class_name WorldSelectionService
extends RefCounted
## Per-character selection boundary. Presentation may query rows, but all mutations pass here.

enum Result { OK, INVALID_CATALOG, UNKNOWN_AREA, LOCKED_AREA, UNPLAYABLE_AREA, NOT_MENU, INVALID_COMPLETION }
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


func _init(p_catalog: WorldCatalog, p_progression: WorldProgressionState) -> void:
	catalog = p_catalog
	progression = p_progression


func is_valid() -> bool:
	return catalog != null and catalog.configure() and progression != null and progression.validate(catalog).is_valid()


func can_display(area_id: StringName) -> bool:
	return is_valid() and catalog.find(area_id) != null


func can_select(area_id: StringName) -> bool:
	var area: AreaDefinition = catalog.find(area_id) if is_valid() else null
	return app_state == AppState.MENU and area != null and area.playable and progression.contains(area_id)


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
	if not area.playable:
		return Result.UNPLAYABLE_AREA
	selected_area_id = area_id
	return Result.OK


func start(attempt_id: int) -> Result:
	if not is_valid():
		return Result.INVALID_CATALOG
	if app_state != AppState.MENU:
		return Result.NOT_MENU
	var area: AreaDefinition = catalog.find(selected_area_id)
	if area == null:
		return Result.UNKNOWN_AREA
	if not progression.contains(selected_area_id):
		return Result.LOCKED_AREA
	if not area.playable:
		return Result.UNPLAYABLE_AREA
	if attempt_id < 1:
		return Result.INVALID_COMPLETION
	active_area_id = selected_area_id
	active_attempt_id = attempt_id
	active_run_mode = RunMode.CONQUEST
	app_state = AppState.RUN_ACTIVE
	return Result.OK


## D04: a character with completed conquest starts directly in farm from the menu.
func start_farm(attempt_id: int, conquest_complete: bool) -> Result:
	if not is_valid():
		return Result.INVALID_CATALOG
	if app_state != AppState.MENU:
		return Result.NOT_MENU
	var area: AreaDefinition = catalog.find(selected_area_id)
	if area == null:
		return Result.UNKNOWN_AREA
	var policy: FarmEntryPolicy.Result = FarmEntryPolicy.can_start_from_menu(
		selected_area_id, area.playable and progression.contains(selected_area_id), conquest_complete
	)
	if policy == FarmEntryPolicy.Result.NOT_CONQUERED or policy == FarmEntryPolicy.Result.AREA_NOT_PLAYABLE:
		return Result.LOCKED_AREA if policy == FarmEntryPolicy.Result.NOT_CONQUERED else Result.UNPLAYABLE_AREA
	var result: Result = start(attempt_id)
	if result == Result.OK:
		active_run_mode = RunMode.FARM
	return result


func stop_or_leave() -> void:
	app_state = AppState.MENU
	active_area_id = &""
	active_attempt_id = 0
	active_run_mode = RunMode.NONE


## Accept only the current run's successful F07 terminal event. Unlock is idempotent and never
## changes selected_area_id; stopping/returning to menu remains an explicit application action.
func consume_conquest_completed(event: ConquestEvent) -> Result:
	if event == null or event.type != ConquestEvent.CONQUEST_COMPLETED:
		return Result.INVALID_COMPLETION
	var expected_identity := StringName("conquest_completed|a%d|w%d" % [event.attempt_id, event.wave])
	if app_state != AppState.RUN_ACTIVE or active_run_mode != RunMode.CONQUEST or event.attempt_id != active_attempt_id or event.wave != WaveFixture.FINAL_WAVE or event.identity != expected_identity:
		return Result.INVALID_COMPLETION
	if _completion_ids.has(event.identity):
		return Result.OK
	var next_area: AreaDefinition = catalog.next_after(active_area_id)
	if next_area == null:
		_completion_ids[event.identity] = true
		return Result.OK
	progression.unlock(next_area.id, catalog)
	_completion_ids[event.identity] = true
	return Result.OK
