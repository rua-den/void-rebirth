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
## slot -> {"item_instance_id": String, "template_id": StringName}
var _equipped: Dictionary = {}


static func create(p_inventory: Inventory, p_catalog: ItemCatalog) -> Equipment:
	if p_inventory == null or p_catalog == null:
		return null
	var equipment := Equipment.new()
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


## D07 shape {"equipment": {slot: item_instance_id}}. `equipped_templates` carries template ids
## because the D07 inventory array no longer lists equipped items (gap reported to the Orchestrator).
func snapshot() -> Dictionary:
	var equipment: Dictionary = {}
	var templates: Dictionary = {}
	for slot: StringName in SLOT_ORDER:
		if _equipped.has(slot):
			equipment[String(slot)] = _equipped[slot]["item_instance_id"]
			templates[_equipped[slot]["item_instance_id"]] = String(_equipped[slot]["template_id"])
	return {"equipment": equipment, "equipped_templates": templates}


## Validates against the catalog and inventory ownership; on any issue nothing changes.
func restore(data: Dictionary) -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = "equipment"
	if not data.get("equipment") is Dictionary or not data.get("equipped_templates") is Dictionary:
		result.add(ValidationResult.CODE_NULL_VALUE, source, "equipment", "Needs equipment and equipped_templates.")
		return result
	var staged: Dictionary = {}
	var seen: Dictionary = {}
	var counter: int = _inventory.item_counter()
	for key: Variant in data["equipment"]:
		var slot := StringName(str(key))
		var path: String = "equipment.%s" % slot
		if not ItemTemplate.KNOWN_SLOTS.has(slot):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path, "Unknown slot.")
			continue
		var id: String = str(data["equipment"][key])
		var template_id := StringName(str(data["equipped_templates"].get(id, "")))
		var template: ItemTemplate = _catalog.find_template(template_id)
		if template == null:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path, "Unknown or missing template for item.")
		elif template.slot != slot:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path, "Item template belongs to another slot.")
		if seen.has(id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, source, path, "Item equipped in two slots.")
		seen[id] = true
		if _inventory.has_item(id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, source, path, "Item is also in the inventory.")
		var parts: PackedStringArray = id.rsplit("#", true, 1)
		if parts.size() != 2 or parts[0] == "" or not parts[1].is_valid_int() or int(parts[1]) < 1 or int(parts[1]) > counter:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path, "Id must be character#n with 1 <= n <= item_counter.")
		staged[slot] = {"item_instance_id": id, "template_id": template_id}
	if result.is_valid():
		_equipped = staged
	return result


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
		return result
	result.stat_change = change
	return result


static func _index_of(items: Array, item_instance_id: String) -> int:
	for index: int in items.size():
		if items[index]["item_instance_id"] == item_instance_id:
			return index
	return -1
