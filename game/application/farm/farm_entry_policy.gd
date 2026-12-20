class_name FarmEntryPolicy
extends RefCounted
## F09 boundary adapter only. ConquestRun owns the actual fixed farm schedule and transitions.

enum Result { OK, NOT_MENU, AREA_NOT_PLAYABLE, NOT_CONQUERED, INVALID_RUN }


static func can_start_from_menu(area_id: StringName, area_playable: bool, conquered: Variant) -> Result:
	if not area_playable:
		return Result.AREA_NOT_PLAYABLE
	var cleared := bool(conquered)
	if conquered is WorldProgressionState:
		cleared = conquered.is_cleared(area_id)
	if not cleared:
		return Result.NOT_CONQUERED
	return Result.OK


static func validate_active_run(run: ConquestRun, area_id: StringName, area_playable: bool) -> Result:
	if run == null or not area_playable or area_id == &"":
		return Result.INVALID_RUN
	if run.farm and not run.conquered():
		return Result.INVALID_RUN
	return Result.OK
