class_name Equipment
extends RefCounted
## Per-character equipment (D09, D14, D07): slots weapon/armor/trinket, one item each. Equipped
## items are held here, not in the Inventory (D06: they do not count toward capacity). Every
## transaction splices the Inventory through its own snapshot/restore, so it is all-or-nothing:
## unequip needs a free slot; a swap puts the old item at the new item's inventory position.

const SLOT_ORDER: Array[StringName] = [
	ItemTemplate.SLOT_WEAPON, ItemTemplate.SLOT_ARMOR, ItemTemplate.SLOT_TRINKET
]

var _inventory: Inventory
var _catalog: ItemCatalog
var _character_id: StringName = &""
## slot -> {"item_instance_id": String, "template_id": StringName}
var _equipped: Dictionary = {}


static func create(p_inventory: Inventory, p_catalog: ItemCatalog, p_character_id: StringName) -> Equipment:
	if p_inventory == null or p_catalog == null or p_character_id == &"":
		return null
	var equipment := Equipment.new()
	equipment._character_id = p_character_id
	equipment._inventory = p_inventory
	equipment._catalog = p_catalog
	return equipment


func item_in(slot: StringName) -> String:
	return _equipped[slot]["item_instance_id"] if _equipped.has(slot) else ""


func template_in(slot: StringName) -> StringName:
	return _equipped[slot]["template_id"] if _equipped.has(slot) else &""


func is_equipped(item_instance_id: String) -> bool:
	for slot: StringName in _equipped:
		if _equipped[slot]["item_instance_id"] == item_instance_id:
			return true
	return false


## For Inventory.discard(id, equipment.equipped_query()).
func equipped_query() -> Callable:
	return Callable(self, "is_equipped")


## One contribution per equipped item in fixed slot order; source_id is the item instance id.
func contributions() -> Array[StatContribution]:
	var result: Array[StatContribution] = []
	for slot: StringName in SLOT_ORDER:
		if _equipped.has(slot):
			var template: ItemTemplate = _catalog.find_template(_equipped[slot]["template_id"])
			result.append(ModifierContribution.from_item(_equipped[slot]["item_instance_id"], template))
	return result


## Equips an inventory item into its template slot (an explicit `slot` must match). If the slot is
## occupied the old item takes the new item's inventory position.
func equip(item_instance_id: String, slot: StringName = &"") -> EquipmentResult:
	var result := EquipmentResult.new()
	result.item_instance_id = item_instance_id
	if is_equipped(item_instance_id):
		result.error = EquipmentResult.ERROR_ALREADY_EQUIPPED
		return result
	if not _inventory.has_item(item_instance_id):
		result.error = EquipmentResult.ERROR_UNKNOWN_ITEM
		return result
	var template_id: StringName = _inventory.template_of(item_instance_id)
	var template: ItemTemplate = _catalog.find_template(template_id)
	if template == null or not ItemTemplate.KNOWN_SLOTS.has(template.slot):
		result.error = EquipmentResult.ERROR_UNKNOWN_ITEM
		return result
	if slot != &"":
		if not ItemTemplate.KNOWN_SLOTS.has(slot):
			result.error = EquipmentResult.ERROR_UNKNOWN_SLOT
			return result
		if slot != template.slot:
			result.error = EquipmentResult.ERROR_WRONG_SLOT
			return result
	result.slot = template.slot
	var data: Dictionary = _inventory.snapshot()
	var items: Array = data["inventory"]
	var index: int = _index_of(items, item_instance_id)
	var old: Dictionary = _equipped.get(template.slot, {})
	if old.is_empty():
		items.remove_at(index)
	else:
		items[index] = {
			"item_instance_id": old["item_instance_id"], "template_id": String(old["template_id"])
		}
		result.replaced_item_instance_id = old["item_instance_id"]
	# Defensive: the splice is built from a valid snapshot, so this should be unreachable.
	if not _inventory.restore(data).is_valid():
		result.replaced_item_instance_id = ""
		result.error = EquipmentResult.ERROR_INVENTORY_REJECTED
		return result
	_equipped[template.slot] = {"item_instance_id": item_instance_id, "template_id": template_id}
	result.ok = true
	return result


## Moves the slot's item into the inventory; fails with no change if the inventory is full.
func unequip(slot: StringName) -> EquipmentResult:
	var result := EquipmentResult.new()
	result.slot = slot
	if not ItemTemplate.KNOWN_SLOTS.has(slot):
		result.error = EquipmentResult.ERROR_UNKNOWN_SLOT
		return result
	if not _equipped.has(slot):
		result.error = EquipmentResult.ERROR_SLOT_EMPTY
		return result
	if _inventory.is_full():
		result.error = EquipmentResult.ERROR_INVENTORY_FULL
		return result
	var entry: Dictionary = _equipped[slot]
	var data: Dictionary = _inventory.snapshot()
	var items: Array = data["inventory"]
	items.append({"item_instance_id": entry["item_instance_id"], "template_id": String(entry["template_id"])})
	if not _inventory.restore(data).is_valid():
		result.error = EquipmentResult.ERROR_INVENTORY_REJECTED
		return result
	result.item_instance_id = entry["item_instance_id"]
	_equipped.erase(slot)
	result.ok = true
	return result


## Equip plus F02 reconciliation as one transaction. A dead actor is rejected before anything
## changes (no revival, D15-h); if F02 rejects the new inputs everything is rolled back.
func equip_on(state: ActorCombatState, level: int, item_instance_id: String, slot: StringName = &"") -> EquipmentResult:
	return _on_actor(state, level, func() -> EquipmentResult: return equip(item_instance_id, slot))


func unequip_on(state: ActorCombatState, level: int, slot: StringName) -> EquipmentResult:
	return _on_actor(state, level, func() -> EquipmentResult: return unequip(slot))


## Reapplies the current contributions to the actor (e.g. after restore); F02 stays the authority.
func apply_to(state: ActorCombatState, level: int) -> StatChangeResult:
	return state.change_stat_inputs(level, contributions())


## D07 addendum shape: {"equipment": {slot: {"item_instance_id", "template_id"}}}, occupied slots only.
func snapshot() -> Dictionary:
	var equipment: Dictionary = {}
	for slot: StringName in SLOT_ORDER:
		if _equipped.has(slot):
			equipment[String(slot)] = {
				"item_instance_id": _equipped[slot]["item_instance_id"],
				"template_id": String(_equipped[slot]["template_id"]),
			}
	return {"equipment": equipment}


## Call after Inventory.restore (ownership uniqueness and the item counter are checked against the
## restored inventory). An invalid entry is dropped with a notice and the rest are kept; a
## malformed container changes nothing (loaded == false).
func restore(data: Dictionary) -> EquipmentRestoreResult:
	var result := EquipmentRestoreResult.new()
	if not data.get("equipment") is Dictionary:
		result.notices.add(ValidationResult.CODE_NULL_VALUE, "equipment", "equipment", "Missing equipment object.")
		return result
	var staged: Dictionary = {}
	var seen: Dictionary = {}
	for key: Variant in data["equipment"]:
		var slot := StringName(str(key))
		var path: String = "equipment.%s" % slot
		var reason: String = _entry_problem(slot, data["equipment"][key], seen)
		if reason != "":
			result.notices.add(ValidationResult.CODE_OUT_OF_RANGE, "equipment", path, reason)
			result.dropped_slots.append(slot)
			continue
		var entry: Dictionary = data["equipment"][key]
		var id: String = str(entry["item_instance_id"])
		seen[id] = true
		staged[slot] = {"item_instance_id": id, "template_id": StringName(str(entry["template_id"]))}
	_equipped = staged
	result.loaded = true
	return result


func _entry_problem(slot: StringName, entry: Variant, seen: Dictionary) -> String:
	if not ItemTemplate.KNOWN_SLOTS.has(slot):
		return "Unknown slot."
	if not entry is Dictionary or not entry.has("item_instance_id") or not entry.has("template_id"):
		return "Entry needs item_instance_id and template_id."
	var id: String = str(entry["item_instance_id"])
	var template: ItemTemplate = _catalog.find_template(StringName(str(entry["template_id"])))
	if template == null:
		return "Unknown template."
	if template.slot != slot:
		return "Item template belongs to another slot."
	if seen.has(id) or _inventory.has_item(id):
		return "Item id is not unique across inventory and equipment."
	var prefix: String = "%s#" % _character_id
	var suffix: String = id.trim_prefix(prefix)
	if not id.begins_with(prefix) or not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > _inventory.item_counter():
		return "Id must be character#n with 1 <= n <= item_counter."
	return ""


func _on_actor(state: ActorCombatState, level: int, action: Callable) -> EquipmentResult:
	if state.hp() <= 0:
		var dead := EquipmentResult.new()
		dead.error = EquipmentResult.ERROR_ACTOR_DEAD
		return dead
	var inventory_before: Dictionary = _inventory.snapshot()
	var equipped_before: Dictionary = _equipped.duplicate(true)
	var result: EquipmentResult = action.call()
	if not result.ok:
		return result
	var change: StatChangeResult = apply_to(state, level)
	if not change.accepted:
		_inventory.restore(inventory_before)
		_equipped = equipped_before
		result.ok = false
		result.error = EquipmentResult.ERROR_STAT_REJECTED
		result.replaced_item_instance_id = ""
		result.stat_change = change
		return result
	result.stat_change = change
	return result


static func _index_of(items: Array, item_instance_id: String) -> int:
	for index: int in items.size():
		if items[index]["item_instance_id"] == item_instance_id:
			return index
	return -1
