class_name V101ProfileItems
extends RefCounted
## C04 profile-wide item ownership. Inventory/stash hold ordered IDs; equipment
## holds slot -> ID. The item map is the only durable roll store.
## Staging returns an isolated candidate, never mutates the current owner.
## Application must serialize commands, validate the current profile/attempt context,
## reconcile complete stats and publish/checkpoint the accepted profile transaction.

const PACK_CAPACITY: int = 50
const SHARED_STASH_CAPACITY: int = 24
const MAX_SAFE_COUNTER: int = 9007199254740991
const CODE_FULL: StringName = &"inventory_full"
const CODE_BOUNDARY: StringName = &"unsafe_boundary"
const CODE_INELIGIBLE: StringName = &"ineligible_item"

var _catalog: Dictionary = {} # private detached catalog, shared only between staged owners
var _items: Dictionary = {}
var _locations: Dictionary = {}
var _stash: Array[StringName] = []
var _next_item_counter: int = 1


## Internal runtime DTO (not JSON): character IDs -> {inventory:Array, equipment:Dictionary}.
## Codec normalizes strings/integers first and checks each character's rank eligibility.
## Strictly reject the whole ownership graph on corruption; never drop entries.
## `catalog_detached`: `catalog` is a detach_catalog output the caller keeps private and
## unchanged, so it is used as it is instead of being validated and copied again.
static func restore(catalog: Dictionary, items: Dictionary, locations: Dictionary,
		stash: Array[StringName], next_counter: int, diag: ValidationResult,
		catalog_detached: bool = false) -> V101ProfileItems:
	if next_counter < 1 or next_counter > MAX_SAFE_COUNTER or stash.size() > SHARED_STASH_CAPACITY:
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "ownership", "Counter or stash capacity invalid.")
		return null
	var out := V101ProfileItems.new()
	out._catalog = catalog if catalog_detached else detach_catalog(catalog, diag)
	if not diag.is_valid():
		return null
	out._next_item_counter = next_counter
	for raw_id: Variant in items:
		if not _is_id(raw_id) or not items[raw_id] is V101ItemInstance:
			_problem(diag, ValidationResult.CODE_UNKNOWN_KIND, "item_instances", "Invalid item key/value.")
			return null
		var id := StringName(raw_id)
		var item: V101ItemInstance = items[raw_id]
		var n := _item_number(id)
		if n < 1 or n >= next_counter or item.instance_id() != id or out._items.has(id):
			_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "item_instances", "ID/counter mismatch.")
			return null
		var template := out._template(item.template_id())
		var copy := V101ItemInstance.create(id, template, item.quality_id(), item.roll_schema_version(),
			item.main_stats(), item.affixes(), diag, true, item.enhancement, item.spent_cogs, item.locked)
		if copy == null:
			return null
		out._items[id] = copy
	var seen: Dictionary = {}
	for raw_char: Variant in locations:
		if not _is_id(raw_char) or not V101ItemTemplate.valid_id(StringName(raw_char)) \
				or not locations[raw_char] is Dictionary:
			_problem(diag, ValidationResult.CODE_UNKNOWN_KIND, "characters", "Invalid character location record.")
			return null
		var character := StringName(raw_char)
		var record: Dictionary = locations[raw_char]
		if out._locations.has(character) or record.size() != 2 or not record.get("inventory") is Array \
				or not record.get("equipment") is Dictionary:
			_problem(diag, ValidationResult.CODE_UNKNOWN_KIND, "characters", "Invalid location shape.")
			return null
		var inventory: Array[StringName] = []
		var equipment: Dictionary = {}
		var raw_inventory: Array = record["inventory"]
		if raw_inventory.size() > PACK_CAPACITY:
			_problem(diag, CODE_FULL, "inventory", "Inventory exceeds capacity.")
			return null
		for raw_item: Variant in raw_inventory:
			if not out._claim(raw_item, seen, diag):
				return null
			inventory.append(StringName(raw_item))
		var raw_equipment: Dictionary = record["equipment"]
		for raw_slot: Variant in raw_equipment:
			if not _is_id(raw_slot) or not V101ItemTemplate.SLOT_ORDER.has(StringName(raw_slot)) \
					or equipment.has(StringName(raw_slot)):
				_problem(diag, ValidationResult.CODE_UNKNOWN_KIND, "equipment", "Invalid slot.")
				return null
			var raw_item: Variant = raw_equipment[raw_slot]
			if not out._claim(raw_item, seen, diag):
				return null
			var id := StringName(raw_item)
			var item: V101ItemInstance = out._items[id]
			var definition := out._template(item.template_id())
			if definition == null or definition.slot_id != StringName(raw_slot):
				_problem(diag, CODE_INELIGIBLE, "equipment", "Template slot mismatch.")
				return null
			equipment[StringName(raw_slot)] = id
		out._locations[character] = {"inventory": inventory, "equipment": equipment}
	for id: StringName in stash:
		if not out._claim(id, seen, diag):
			return null
		out._stash.append(id)
	if seen.size() != out._items.size():
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "ownership", "Unowned durable item.")
		return null
	return out


func next_item_counter() -> int:
	return _next_item_counter


func inventory(character: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if _locations.has(character):
		result.assign(_locations[character]["inventory"])
	return result


func equipment(character: StringName) -> Dictionary:
	if not _locations.has(character):
		return {}
	var slots: Dictionary = _locations[character]["equipment"]
	return slots.duplicate()


func shared_stash() -> Array[StringName]:
	return _stash.duplicate()


func item(id: StringName) -> V101ItemInstance:
	if not _items.has(id):
		return null
	var stored: V101ItemInstance = _items[id]
	return V101ItemInstance.create(id, _template(stored.template_id()), stored.quality_id(),
		stored.roll_schema_version(), stored.main_stats(), stored.affixes(), ValidationResult.new(),
		true, stored.enhancement, stored.spent_cogs, stored.locked)


func character_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_locations.keys())
	ids.sort()
	return ids


func item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_items.keys())
	ids.sort()
	return ids


## Caller uses actual character profile values, not command-supplied rank/class/level.
## Codec calls this for every character before publishing a restored profile.
func validate_eligibility(character: StringName, class_id: StringName, rank_id: StringName,
		level: int, diag: ValidationResult) -> bool:
	if not _locations.has(character) or AttributeAllocation.earned_for(level, rank_id) < 0 \
			or not V101ItemTemplate.CLASSES.has(class_id) or ((rank_id == &"base") != (class_id == &"base")):
		_problem(diag, CODE_INELIGIBLE, "character", "Invalid character eligibility context.")
		return false
	var slots := equipment(character)
	for slot: StringName in slots:
		var stored: V101ItemInstance = _items.get(slots[slot])
		var definition := _template(stored.template_id()) if stored != null else null
		if definition == null or definition.slot_id != slot or not definition.is_eligible(class_id, rank_id, level):
			_problem(diag, CODE_INELIGIBLE, "equipment", "Equipped item is not eligible.")
			return false
	return true


## Derived from the equipped instance, never from an external command or art key.
func weapon_family(character: StringName) -> StringName:
	var slots := equipment(character)
	if not slots.has(&"weapon"):
		return &""
	var stored: V101ItemInstance = _items.get(slots[&"weapon"])
	var definition := _template(stored.template_id()) if stored != null else null
	return definition.weapon_family_id if definition != null and definition.slot_id == &"weapon" else &""


func contributions(character: StringName) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	var slots := equipment(character)
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		if slots.has(slot):
			var stored: V101ItemInstance = _items[slots[slot]]
			rows.append_array(stored.contributions())
	return rows


## Loot/reward owner supplies resolved rolls; no RNG or entitlement is duplicated here.
## May stage at an existing committed reward boundary during combat.
func stage_admit(character: StringName, template_id: StringName, quality: StringName,
		main: Array[ItemRolledValue], affixes: Array[ItemRolledValue],
		diag: ValidationResult) -> V101ProfileItems:
	if not _locations.has(character) or _next_item_counter >= MAX_SAFE_COUNTER:
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "admit", "Unknown character or exhausted counter.")
		return null
	if inventory(character).size() >= PACK_CAPACITY:
		_problem(diag, CODE_FULL, "inventory", "Inventory full.")
		return null
	var id := StringName("item_%d" % _next_item_counter)
	var template := _template(template_id)
	var schema_version := template.roll_schema_version if template != null else V101ItemInstance.ROLL_SCHEMA_VERSION
	var created := V101ItemInstance.create(id, template, quality, schema_version, main, affixes, diag)
	if created == null:
		return null
	var out := _stage()
	out._items[id] = created
	out._locations[character]["inventory"].append(id)
	out._next_item_counter += 1
	return out


func stage_equip(character: StringName, id: StringName, class_id: StringName,
		rank_id: StringName, level: int, safe_boundary: bool,
		diag: ValidationResult) -> V101ProfileItems:
	if not _check_boundary(character, safe_boundary, diag):
		return null
	var index := inventory(character).find(id)
	if index < 0:
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "inventory", "Item is not in character inventory.")
		return null
	var stored: V101ItemInstance = _items[id]
	var template := _template(stored.template_id())
	if template == null or not template.is_eligible(class_id, rank_id, level):
		_problem(diag, CODE_INELIGIBLE, "equipment", "Item is not eligible.")
		return null
	var out := _stage()
	var bag: Array = out._locations[character]["inventory"]
	var slots: Dictionary = out._locations[character]["equipment"]
	if slots.has(template.slot_id):
		bag[index] = slots[template.slot_id] # Full swap uses the incoming item's slot.
	else:
		bag.remove_at(index)
	slots[template.slot_id] = id
	if not out.validate_eligibility(character, class_id, rank_id, level, diag):
		return null
	return out


func stage_unequip(character: StringName, slot: StringName, safe_boundary: bool,
		diag: ValidationResult) -> V101ProfileItems:
	if not _check_boundary(character, safe_boundary, diag):
		return null
	var slots := equipment(character)
	if not slots.has(slot):
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "equipment", "Slot is empty or unknown.")
		return null
	if inventory(character).size() >= PACK_CAPACITY:
		_problem(diag, CODE_FULL, "inventory", "Inventory full.")
		return null
	var out := _stage()
	out._locations[character]["inventory"].append(slots[slot])
	out._locations[character]["equipment"].erase(slot)
	return out


## Both directions preserve the same item ID and rolls. Equipped items must first
## be unequipped; destination eligibility is enforced on equip, not on storage.
func stage_transfer(character: StringName, id: StringName, to_stash: bool,
		safe_boundary: bool, diag: ValidationResult) -> V101ProfileItems:
	if not _check_boundary(character, safe_boundary, diag):
		return null
	var source: Array[StringName] = inventory(character) if to_stash else shared_stash()
	var destination: Array[StringName] = shared_stash() if to_stash else inventory(character)
	var index := source.find(id)
	if index < 0:
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "transfer", "Item is not in source container.")
		return null
	var capacity := SHARED_STASH_CAPACITY if to_stash else PACK_CAPACITY
	if destination.size() >= capacity:
		_problem(diag, CODE_FULL, "transfer", "Destination full.")
		return null
	source.remove_at(index)
	destination.append(id)
	var out := _stage()
	out._stash = destination if to_stash else source
	out._locations[character]["inventory"] = source if to_stash else destination
	return out


## Stage the removal of an exact unequipped Pack copy. The application must
## commit the matching wallet credit with removal in one profile checkpoint.
func stage_salvage_pack(character: StringName, id: StringName, safe_boundary: bool,
		diag: ValidationResult) -> V101ProfileItems:
	if not diag.is_valid() or not _check_boundary(character, safe_boundary, diag):
		return null
	var pack := inventory(character)
	var index := pack.find(id)
	if index < 0 or not _items.has(id):
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "salvage", "Item is not in the selected character's Pack.")
		return null
	if _items[id].locked:
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "salvage", "Unlock the item before salvaging.")
		return null
	var staged := _stage()
	pack.remove_at(index)
	staged._locations[character]["inventory"] = pack
	staged._items.erase(id)
	return staged


## Run-only admission alternative. No Pack slot is borrowed, even at capacity.
func stage_filtered(character: StringName, template_id: StringName, main: Array[ItemRolledValue],
		affixes: Array[ItemRolledValue]) -> V101ProfileItems:
	if _next_item_counter >= MAX_SAFE_COUNTER:
		return null
	var template := _template(template_id)
	if template == null:
		return null
	var equipped: V101ItemInstance = _items.get(equipment(character).get(template.slot_id, &""))
	if equipped == null or _template(equipped.template_id()).weapon_family_id != template.weapon_family_id:
		return null
	var candidate := V101ItemInstance.create(StringName("item_%d" % _next_item_counter), template,
		&"bronze", template.roll_schema_version, main, affixes, ValidationResult.new())
	if candidate == null or candidate.score() >= equipped.score():
		return null
	var staged := _stage()
	staged._next_item_counter += 1
	return staged


func stage_gear(character: StringName, id: StringName, operation: StringName,
		diag: ValidationResult) -> V101ProfileItems:
	if not diag.is_valid() or not _check_boundary(character, true, diag):
		return null
	var copy := item(id)
	if copy == null or not (inventory(character).has(id) or equipment(character).values().has(id)
			or shared_stash().has(id)):
		return null
	if operation == &"lock":
		copy.locked = not copy.locked
	elif operation == &"enhance" and copy.enhancement < copy.cap() and not shared_stash().has(id):
		copy.enhancement += 1
		copy.spent_cogs += V101ItemInstance.price(_template(copy.template_id()).tier, copy.enhancement).y
	else:
		return null
	var staged := _stage()
	staged._items[id] = copy
	return staged


func _stage() -> V101ProfileItems:
	var out := V101ProfileItems.new()
	out._catalog = _catalog # detached, private, read-only dictionary
	# Validated durable item values are immutable and not exposed; stage copies only
	# the ownership map and containers, not every roll for every transaction.
	out._items = _items.duplicate()
	out._locations = _locations.duplicate(true)
	out._stash = _stash.duplicate()
	out._next_item_counter = _next_item_counter
	return out


func matches_pickup(id: StringName, quality: StringName, rules: Dictionary) -> bool:
	if rules.is_empty():
		return true
	var template := _template(id)
	if template == null or not rules.get("enabled", true):
		return false
	var grades := [&"bronze", &"silver", &"gold"]
	var slot := StringName(rules.get("slot", ""))
	return grades.find(quality) >= int(rules.get("grade", 0)) \
		and template.tier >= int(rules.get("tier", 1)) and (slot == &"" or slot == template.slot_id)


func _template(id: StringName) -> V101ItemTemplate:
	var value: Variant = _catalog.get(id)
	if value is V101ItemTemplate and value.template_id == id:
		return value
	return null


func _claim(raw_id: Variant, seen: Dictionary, diag: ValidationResult) -> bool:
	if not _is_id(raw_id) or not _items.has(StringName(raw_id)):
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "ownership", "Dangling item reference.")
		return false
	var id := StringName(raw_id)
	if seen.has(id):
		_problem(diag, ValidationResult.CODE_DUPLICATE_ID, "ownership", "Item has multiple locations.")
		return false
	seen[id] = true
	return true


func _check_boundary(character: StringName, safe_boundary: bool, diag: ValidationResult) -> bool:
	if not safe_boundary:
		_problem(diag, CODE_BOUNDARY, "command", "Requires a safe non-combat boundary.")
		return false
	if not _locations.has(character):
		_problem(diag, ValidationResult.CODE_OUT_OF_RANGE, "character", "Unknown character.")
		return false
	return true


static func _is_id(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME


static func _item_number(id: StringName) -> int:
	var value := String(id)
	var suffix := value.trim_prefix("item_")
	if not value.begins_with("item_") or suffix.length() > 16 or not suffix.is_valid_int():
		return -1
	var n := int(suffix)
	return n if n > 0 and n <= MAX_SAFE_COUNTER and value == "item_%d" % n else -1


static func _problem(diag: ValidationResult, code: StringName, path: String, message: String) -> void:
	diag.add(code, "profile_items", path, message)


## Import a private authored snapshot once; never expose it to gameplay callers.
static func detach_catalog(catalog: Dictionary, diag: ValidationResult) -> Dictionary:
	var detached: Dictionary = {}
	# Validate every entry, including unused definitions. Copy nested authored
	# values once; staging never exposes or clones these private definitions.
	for raw_key: Variant in catalog:
		var value: Variant = catalog[raw_key]
		if not _is_id(raw_key) or not value is V101ItemTemplate:
			_problem(diag, ValidationResult.CODE_UNKNOWN_KIND, "catalog", "Invalid catalog entry.")
			return {}
		var key := StringName(raw_key)
		var definition: V101ItemTemplate = value
		if definition.template_id != key or detached.has(key):
			_problem(diag, ValidationResult.CODE_DUPLICATE_ID, "catalog", "Catalog key/identity mismatch.")
			return {}
		var issues := definition.validate()
		if not issues.is_valid():
			diag.merge(issues)
			return {}
		detached[key] = definition.duplicate_template()
	detached.make_read_only()
	return detached
