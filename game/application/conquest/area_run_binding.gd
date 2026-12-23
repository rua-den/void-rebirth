class_name AreaRunBinding
extends RefCounted
## Which area a ConquestDirector runs: its data, and whether the caller named it. A named run
## records area, character and session on its events; an unnamed one is the stock route as before.

var content: AreaRunContent = AreaRunContent.for_area(&"area_01")
var recorded_id: StringName = &""


## Null restores Area 01.
func use(p_content: AreaRunContent) -> void:
	content = p_content if p_content != null else AreaRunContent.for_area(&"area_01")
	recorded_id = &"" if content.is_stock() else content.area.id


## True for an empty id (keeps the current data) and for any area with run content.
func select(area_id: StringName) -> bool:
	if area_id == &"":
		return true
	var found := AreaRunContent.for_area(area_id)
	if found == null:
		return false
	use(found)
	recorded_id = area_id
	return true


func character(id: StringName) -> StringName:
	return &"" if recorded_id == &"" else id


func generation(value: int) -> int:
	return 0 if recorded_id == &"" else value


func retry_generation(value: int) -> int:
	return -1 if recorded_id == &"" else value
