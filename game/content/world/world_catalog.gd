class_name WorldCatalog
extends RefCounted
## Validated ordered area definitions; the list order is canonical and IDs remain stable.

var areas: Array[AreaDefinition] = []
var _by_id: Dictionary = {}


static func create(p_areas: Array[AreaDefinition]) -> WorldCatalog:
	var catalog := WorldCatalog.new()
	catalog.areas = p_areas.duplicate()
	return catalog


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var ids: Dictionary = {}
	var orders: Dictionary = {}
	for area: AreaDefinition in areas:
		if area == null:
			result.add(ValidationResult.CODE_NULL_VALUE, "world_catalog", "areas", "Area entry cannot be null.")
			continue
		var area_result: ValidationResult = area.validate()
		result.merge(area_result)
		if ids.has(area.id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, "world_catalog", "areas", "Duplicate area id: %s" % area.id)
		else:
			ids[area.id] = true
		if orders.has(area.order):
			result.add(ValidationResult.CODE_DUPLICATE_SEQUENCE, "world_catalog", "areas", "Duplicate area order: %d" % area.order)
		else:
			orders[area.order] = true
	if areas.is_empty():
		result.add(ValidationResult.CODE_NULL_VALUE, "world_catalog", "areas", "At least one area is required.")
	return result


func configure() -> bool:
	if not validate().is_valid():
		return false
	_by_id.clear()
	for area: AreaDefinition in areas:
		_by_id[area.id] = area
	return true


func find(area_id: StringName) -> AreaDefinition:
	if _by_id.is_empty() and not configure():
		return null
	return _by_id.get(area_id) as AreaDefinition


func next_after(area_id: StringName) -> AreaDefinition:
	var source: AreaDefinition = find(area_id)
	if source == null:
		return null
	var candidate: AreaDefinition = null
	for area: AreaDefinition in areas:
		if area.order > source.order and (candidate == null or area.order < candidate.order):
			candidate = area
	return candidate


static func mvp_fixture() -> WorldCatalog:
	return create([
		AreaDefinition.create(&"area_01", 0, true, "The Hollow Reach"),
		AreaDefinition.create(&"area_02", 1, false, "Coming soon"),
	])
