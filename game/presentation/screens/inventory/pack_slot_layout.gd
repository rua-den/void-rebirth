extends RefCounted
## Personal layout of committed Pack IDs. Item ownership stays with the profile.
const PATH := "user://pack_slot_layout.cfg"
const SLOT_KEY := "slots"
const WORN_KEY := "equipped"

var slots: PackedStringArray
var _character: String
var _path: String
var _capacity: int


func _init(character: String, capacity: int, path: String = PATH) -> void:
	_character = character
	_capacity = capacity
	_path = path


func reconcile(owned: PackedStringArray, equipped: Dictionary) -> void:
	var config := _load()
	var saved: Variant = config.get_value(_character, SLOT_KEY, PackedStringArray())
	var old_equipped: Variant = config.get_value(_character, WORN_KEY, {})
	slots = PackedStringArray()
	slots.resize(_capacity)
	var pending := {}
	for id: String in owned:
		if not id.is_empty():
			pending[id] = true
	if saved is PackedStringArray:
		for index: int in mini(_capacity, saved.size()):
			var id: String = saved[index]
			if pending.erase(id):
				slots[index] = id
			elif old_equipped is Dictionary and not id.is_empty():
				# Preserve the source cell on a committed equipment swap even if earlier cells are empty.
				var slot: Variant = equipped.find_key(id)
				var previous: String = old_equipped.get(slot, "")
				if slot != null and pending.erase(previous):
					slots[index] = previous
	var next_open := 0
	for id: String in pending:
		next_open = slots.find("", next_open)
		if next_open < 0:
			break
		slots[next_open] = id
	if slots != saved or equipped != old_equipped:
		_save(config, equipped)


func arrange(source: String, destination: int) -> bool:
	var origin := slots.find(source)
	if source.is_empty() or origin < 0 or destination < 0 or destination >= slots.size() or destination == origin:
		return false
	var ordered := slots.duplicate()
	ordered[origin] = slots[destination]
	ordered[destination] = source
	return _commit_order(ordered)


## Apply a complete sort only to this character's UI layout, not to inventory ownership.
func set_sorted_order(ordered: PackedStringArray) -> bool:
	if ordered.size() != slots.size():
		return false
	var owned := slots.duplicate()
	var proposed := ordered.duplicate()
	owned.sort()
	proposed.sort()
	if owned != proposed:
		return false
	return _commit_order(ordered)


func _commit_order(ordered: PackedStringArray) -> bool:
	if ordered == slots:
		return true
	var previous := slots
	slots = ordered.duplicate()
	var config := _load()
	var equipped: Variant = config.get_value(_character, WORN_KEY, {})
	if _save(config, equipped if equipped is Dictionary else {}) != OK:
		slots = previous
		return false
	return true


func _load() -> ConfigFile:
	var config := ConfigFile.new()
	if not _character.is_empty() and FileAccess.file_exists(_path):
		if config.load(_path) != OK:
			config.clear()
	return config


func _save(config: ConfigFile, equipped: Dictionary) -> Error:
	if _character.is_empty():
		return OK
	config.set_value(_character, SLOT_KEY, slots)
	config.set_value(_character, WORN_KEY, equipped)
	return config.save(_path)
