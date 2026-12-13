class_name AreaDefinition
extends RefCounted
## Stable authored area entry. Order is authored and must not be inferred from the ID.

var id: StringName = &""
var order: int = -1
var playable: bool = false
var display_name: String = ""


static func create(p_id: StringName, p_order: int, p_playable: bool, p_display_name: String) -> AreaDefinition:
	var area := AreaDefinition.new()
	area.id = p_id
	area.order = p_order
	area.playable = p_playable
	area.display_name = p_display_name
	return area


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, "area", "id", "Area id is required.")
	if order < 0:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "area", "order", "Area order must be non-negative.")	
	if display_name.strip_edges().is_empty():
		result.add(ValidationResult.CODE_EMPTY_ID, "area", "display_name", "Display name is required.")
	return result
