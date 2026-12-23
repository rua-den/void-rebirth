class_name FloorLoot
extends RefCounted
## Run-only drops that found the Pack full. Holds the exact rolled offer; an item ID is minted
## only at pickup, so nothing here spends the item counter. Bounded, oldest first out, never saved.

const CAPACITY: int = 20

class Entry extends RefCounted:
	var floor_id: int = 0
	var character_id: StringName = &""
	var template_id: StringName = &""
	var quality_id: StringName = &""
	var family_id: StringName = &""
	var slot_id: StringName = &""
	var position: Vector2 = Vector2.ZERO
	var main: Array[ItemRolledValue] = []
	var affixes: Array[ItemRolledValue] = []


var _entries: Array[Entry] = []
## Never reused, also across clear(), so a stale view can never name a newer drop.
var _last_id: int = 0


## Takes a filled entry, numbers it and drops the oldest one beyond the cap.
func add(entry: Entry) -> int:
	_last_id += 1
	entry.floor_id = _last_id
	_entries.append(entry)
	if _entries.size() > CAPACITY:
		_entries.pop_front()
	return entry.floor_id


## Oldest first.
func entries() -> Array[Entry]:
	return _entries.duplicate()


func find(floor_id: int) -> Entry:
	for entry: Entry in _entries:
		if entry.floor_id == floor_id:
			return entry
	return null


func remove(floor_id: int) -> void:
	var entry := find(floor_id)
	if entry != null:
		_entries.erase(entry)


func clear() -> void:
	_entries.clear()
