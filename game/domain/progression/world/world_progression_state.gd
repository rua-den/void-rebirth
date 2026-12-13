class_name WorldProgressionState
extends RefCounted
## Per-character in-memory unlock set. Persist only its validated ID snapshot in F13.

var unlocked_area_ids: Array[StringName] = []


static func initial() -> WorldProgressionState:
	var state := WorldProgressionState.new()
	state.unlocked_area_ids = [&"area_01"]
	return state


static func from_snapshot(ids: Array[StringName], catalog: WorldCatalog) -> WorldProgressionState:
	var state := WorldProgressionState.new()
	if state.restore(ids, catalog):
		return state
	return null


func contains(area_id: StringName) -> bool:
	return unlocked_area_ids.has(area_id)


func unlock(area_id: StringName, catalog: WorldCatalog) -> bool:
	var area: AreaDefinition = catalog.find(area_id)
	if area == null or contains(area_id):
		return false
	unlocked_area_ids.append(area_id)
	return true


func snapshot() -> Array[StringName]:
	return unlocked_area_ids.duplicate()


func validate(catalog: WorldCatalog) -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	for area_id: StringName in unlocked_area_ids:
		if catalog.find(area_id) == null:
			result.add(ValidationResult.CODE_EMPTY_ID, "world_progression", "unlocked_area_ids", "Unknown unlocked area: %s" % area_id)
		if seen.has(area_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, "world_progression", "unlocked_area_ids", "Duplicate unlocked area: %s" % area_id)
		seen[area_id] = true
	if not contains(&"area_01"):
		result.add(ValidationResult.CODE_EMPTY_ID, "world_progression", "unlocked_area_ids", "area_01 must remain unlocked.")
	return result


## Validate first and mutate second, so an invalid restored snapshot never partially replaces state.
func restore(ids: Array[StringName], catalog: WorldCatalog) -> bool:
	var candidate := WorldProgressionState.new()
	candidate.unlocked_area_ids = ids.duplicate()
	if not candidate.validate(catalog).is_valid():
		return false
	unlocked_area_ids = candidate.unlocked_area_ids
	return true
