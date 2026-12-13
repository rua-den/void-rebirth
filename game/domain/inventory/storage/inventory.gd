class_name Inventory
extends RefCounted
## Per-character bounded item storage (D06, D14, D07 shape). Ordered slots hold
## {item_instance_id, template_id}. Equipped items are owned by equipment (F11) and do not count
## toward capacity; discard takes an `is_equipped` query so F11 can own equipment state.
## item_instance_id = "{character_id}#{n}", n from a monotonic item_counter (first id n=1).
## item_counter only advances when an item is accepted, so ids are never reused.

const DEFAULT_CAPACITY: int = 24

var _character_id: StringName = &""
var _capacity: int = DEFAULT_CAPACITY
var _item_counter: int = 0
var _catalog: ItemCatalog
## Ordered slots: Array of {"item_instance_id": String, "template_id": StringName}.
var _slots: Array[Dictionary] = []


static func create(
	p_character_id: StringName, p_catalog: ItemCatalog, p_capacity: int = DEFAULT_CAPACITY
) -> Inventory:
	if p_character_id == &"" or p_catalog == null or p_capacity < 1:
		return null
	var inventory := Inventory.new()
	inventory._character_id = p_character_id
	inventory._catalog = p_catalog
	inventory._capacity = p_capacity
	return inventory


func capacity() -> int:
	return _capacity


func size() -> int:
	return _slots.size()


func is_full() -> bool:
	return _slots.size() >= _capacity


func item_counter() -> int:
	return _item_counter


## True until the first item is ever accepted: the D06 starter-drop condition.
func is_first_kill() -> bool:
	return _item_counter == 0


func has_item(item_instance_id: String) -> bool:
	return _index_of(item_instance_id) >= 0


func template_of(item_instance_id: String) -> StringName:
	var index: int = _index_of(item_instance_id)
	return _slots[index]["template_id"] if index >= 0 else &""


func item_ids() -> Array[String]:
	var ids: Array[String] = []
	for slot: Dictionary in _slots:
		ids.append(slot["item_instance_id"])
	return ids


func admit(template_id: StringName) -> InventoryAdmitResult:
	var result := InventoryAdmitResult.new()
	result.template_id = template_id
	if not _catalog.has_template(template_id):
		result.status = InventoryAdmitResult.STATUS_REJECTED_INVALID
		return result
	if is_full():
		result.status = InventoryAdmitResult.STATUS_REJECTED_FULL
		result.event_type = InventoryAdmitResult.EVENT_LOOT_REJECTED
		return result
	_item_counter += 1
	var id: String = "%s#%d" % [_character_id, _item_counter]
	_slots.append({"item_instance_id": id, "template_id": template_id})
	result.status = InventoryAdmitResult.STATUS_ACCEPTED
	result.item_instance_id = id
	return result


## Atomic: any failure leaves slots and counter unchanged. `is_equipped` is a
## Callable(item_instance_id: String) -> bool supplied by the equipment owner.
func discard(item_instance_id: String, is_equipped: Callable) -> InventoryDiscardResult:
	var result := InventoryDiscardResult.new()
	result.item_instance_id = item_instance_id
	if not is_equipped.is_valid():
		result.error = InventoryDiscardResult.ERROR_NO_EQUIPPED_QUERY
		return result
	if bool(is_equipped.call(item_instance_id)):
		result.error = InventoryDiscardResult.ERROR_ITEM_EQUIPPED
		return result
	var index: int = _index_of(item_instance_id)
	if index < 0:
		result.error = InventoryDiscardResult.ERROR_UNKNOWN_ITEM
		return result
	result.template_id = _slots[index]["template_id"]
	_slots.remove_at(index)
	result.ok = true
	return result


## Plain JSON-friendly data in the D07 shape.
func snapshot() -> Dictionary:
	var items: Array = []
	for slot: Dictionary in _slots:
		items.append({"item_instance_id": slot["item_instance_id"], "template_id": String(slot["template_id"])})
	return {"inventory": items, "item_counter": _item_counter}


## Replaces state from a snapshot. Validates first; on any issue nothing is changed.
func restore(data: Dictionary) -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(_character_id)
	if not data.has("inventory") or not data["inventory"] is Array:
		result.add(ValidationResult.CODE_NULL_VALUE, source, "inventory", "Missing inventory array.")
		return result
	if not data.has("item_counter") or not (data["item_counter"] is int or data["item_counter"] is float):
		result.add(ValidationResult.CODE_NULL_VALUE, source, "item_counter", "Missing item_counter.")
		return result
	var counter: int = int(data["item_counter"])
	if counter < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source, "item_counter", "Must be nonnegative.")
	var items: Array = data["inventory"]
	if items.size() > _capacity:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "inventory", "Exceeds capacity.")
	var staged: Array[Dictionary] = []
	var seen: Dictionary = {}
	var prefix: String = "%s#" % _character_id
	for index: int in items.size():
		var path: String = "inventory[%d]" % index
		var entry: Variant = items[index]
		if not entry is Dictionary or not entry.has("item_instance_id") or not entry.has("template_id"):
			result.add(ValidationResult.CODE_NULL_VALUE, source, path, "Entry needs item_instance_id and template_id.")
			continue
		var id: String = str(entry["item_instance_id"])
		var template: StringName = StringName(str(entry["template_id"]))
		if not _catalog.has_template(template):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".template_id", "Unknown template id.")
		if seen.has(id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, source, path + ".item_instance_id", "Duplicate item instance id.")
		seen[id] = true
		var suffix: String = id.trim_prefix(prefix)
		if not id.begins_with(prefix) or not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > counter:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".item_instance_id", "Id must be character#n with 1 <= n <= item_counter.")
		staged.append({"item_instance_id": id, "template_id": template})
	if result.is_valid():
		_slots = staged
		_item_counter = counter
	return result


func _index_of(item_instance_id: String) -> int:
	for index: int in _slots.size():
		if _slots[index]["item_instance_id"] == item_instance_id:
			return index
	return -1
