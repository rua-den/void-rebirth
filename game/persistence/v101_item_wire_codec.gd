class_name V101ItemWireCodec
extends RefCounted
## C04/C11: wire adapter for the item graph only. Full profile envelope, character
## progression, settings, durable claims and checkpoint policy belong to the enclosing
## profile codec/store. Never publish the returned owner before those checks pass.
## Wire values are plain JSON strings/arrays/objects and exact safe integers.
## No sanitizing, reroll, gameplay mutation, file I/O or legacy import.

## Versions accepted by the profile codec share the same item graph.
const SAVE_VERSIONS: Array[int] = [2, 4, 5, 6, 7, 8, 9]
const CODE_MISSING_TEMPLATE: StringName = &"v101_item_template_missing"
const ITEM_FIELDS: Array[String] = ["instance_id", "template_id", "quality_id",
	"roll_schema_version", "main_stats", "affixes"]
const GEAR_FIELDS: Array[String] = ["enhancement", "spent_cogs", "locked"]
const MAIN_FIELDS: Array[String] = ["stat_id", "kind", "value"]
const AFFIX_FIELDS: Array[String] = ["affix_id", "stat_id", "kind", "value"]


## Called only with a validated current owner, before a whole-profile checkpoint.
## The enclosing codec must join the location fields to the same character set.
static func encode_item_fields(owner: V101ProfileItems, diag: ValidationResult) -> Dictionary:
	if owner == null:
		_problem(diag, "item_instances", "Item owner required.")
		return {}
	var items: Dictionary = {}
	for id: StringName in owner.item_ids():
		var item := owner.item(id)
		if item == null:
			_problem(diag, "item_instances", "Invalid owned item or changed catalog.")
			return {}
		items[String(id)] = {
			"instance_id": String(item.instance_id()),
			"template_id": String(item.template_id()),
			"quality_id": String(item.quality_id()),
			"roll_schema_version": item.roll_schema_version(),
			"enhancement": item.enhancement, "spent_cogs": item.spent_cogs, "locked": item.locked,
			"main_stats": _encode_rows(item.main_stats(), false),
			"affixes": _encode_rows(item.affixes(), true),
		}
	return {"next_item_counter": owner.next_item_counter(), "item_instances": items,
		"shared_stash": _strings(owner.shared_stash())}


## Caller authenticates character identity against the enclosing profile.
static func encode_location(owner: V101ProfileItems, character: StringName) -> Dictionary:
	var equipment: Dictionary = {}
	var occupied := owner.equipment(character)
	for slot: StringName in V101ItemTemplate.SLOT_ORDER:
		if occupied.has(slot):
			equipment[String(slot)] = String(occupied[slot])
	return {"inventory": _strings(owner.inventory(character)), "equipment": equipment}


## The enclosing codec validates all other fields and character counter/ID policy.
## This adapter validates consumed wire fields independently and delegates ownership,
## roll rules and equipped eligibility to the existing domain owners.
## `catalog_detached`: see V101ProfileItems.restore. Every item and roll is still checked.
static func decode(profile: Dictionary, catalog: Dictionary, diag: ValidationResult,
		catalog_detached: bool = false) -> V101ProfileItems:
	if not SaveWireNumbers.is_safe_integer(profile.get("save_version")) \
			or not SAVE_VERSIONS.has(int(profile["save_version"])):
		_problem(diag, "save_version", "Unsupported item graph version.")
		return null
	if not SaveWireNumbers.is_safe_integer(profile.get("next_item_counter")) \
			or not profile.get("item_instances") is Dictionary \
			or not profile.get("characters") is Dictionary \
			or not profile.get("shared_stash") is Array:
		_problem(diag, "profile", "Invalid item graph field types.")
		return null
	var items: Dictionary = {}
	var checked_templates: Dictionary = {}
	if catalog_detached:
		for template_id: Variant in catalog:
			checked_templates[template_id] = true
	var raw_items: Dictionary = profile["item_instances"]
	for key: Variant in raw_items:
		if not key is String or not raw_items[key] is Dictionary:
			_problem(diag, "item_instances", "Expected string ID and item object.")
			return null
		var item := _decode_item(key, raw_items[key], catalog, diag, checked_templates, int(profile["save_version"]) >= 7)
		if item == null:
			return null
		items[StringName(key)] = item
	var locations: Dictionary = {}
	var characters: Dictionary = profile["characters"]
	for key: Variant in characters:
		if not key is String or not characters[key] is Dictionary:
			_problem(diag, "characters", "Expected string ID and character object.")
			return null
		var rec: Dictionary = characters[key]
		if not rec.get("inventory") is Array or not rec.get("equipment") is Dictionary \
				or not rec.get("class_id") is String or not rec.get("rank_id") is String \
				or not SaveWireNumbers.is_safe_integer(rec.get("level")):
			_problem(diag, "characters." + key, "Invalid location or eligibility field types.")
			return null
		var bag: Array[StringName] = _decode_ids(rec["inventory"], "inventory", diag)
		if not diag.is_valid():
			return null
		var slots: Dictionary = {}
		var raw_slots: Dictionary = rec["equipment"]
		for slot: Variant in raw_slots:
			if not slot is String or not raw_slots[slot] is String:
				_problem(diag, "equipment", "Expected slot and instance strings.")
				return null
			slots[StringName(slot)] = StringName(raw_slots[slot])
		locations[StringName(key)] = {"inventory": bag, "equipment": slots}
	var stash := _decode_ids(profile["shared_stash"], "shared_stash", diag)
	if not diag.is_valid():
		return null
	var owner := V101ProfileItems.restore(catalog, items, locations, stash,
		int(profile["next_item_counter"]), diag, catalog_detached)
	if owner == null:
		return null
	for key: String in characters:
		var rec: Dictionary = characters[key]
		if not owner.validate_eligibility(StringName(key), StringName(rec["class_id"]),
				StringName(rec["rank_id"]), int(rec["level"]), diag):
			return null
	return owner


static func _decode_item(id: String, rec: Dictionary, catalog: Dictionary,
		diag: ValidationResult, checked_templates: Dictionary, modern: bool) -> V101ItemInstance:
	var fields := ITEM_FIELDS.duplicate()
	if modern:
		fields.append_array(GEAR_FIELDS)
		if not SaveWireNumbers.is_safe_integer(rec.get("enhancement")) or not SaveWireNumbers.is_safe_integer(
				rec.get("spent_cogs")) or not rec.get("locked") is bool:
			_problem(diag, "item_instances." + id, "Invalid enhancement fields.")
			return null
	if not _exact_keys(rec, fields) or not rec.get("instance_id") is String \
			or rec["instance_id"] != id or not rec.get("template_id") is String \
			or not rec.get("quality_id") is String \
			or not SaveWireNumbers.is_safe_integer(rec.get("roll_schema_version")) \
			or not rec.get("main_stats") is Array or not rec.get("affixes") is Array:
		_problem(diag, "item_instances." + id, "Invalid closed item record.")
		return null
	var template_id := StringName(rec["template_id"])
	if not V101ItemTemplate.valid_id(template_id):
		_problem(diag, "item_instances." + id + ".template_id", "Invalid template ID.")
		return null
	var main := _decode_rows(rec["main_stats"], false, diag)
	var affixes := _decode_rows(rec["affixes"], true, diag)
	if not diag.is_valid():
		return null
	var template: Variant = catalog.get(template_id)
	if not template is V101ItemTemplate or template.template_id != template_id:
		diag.add(CODE_MISSING_TEMPLATE, "v101_item_wire", "item_instances." + id + ".template_id",
			"Saved item requires template '%s', unavailable in the bound catalog." % template_id)
		return null
	var already_checked: bool = checked_templates.has(template_id)
	var created := V101ItemInstance.create(StringName(id), template, StringName(rec["quality_id"]),
		int(rec["roll_schema_version"]), main, affixes, diag, already_checked,
		int(rec.get("enhancement", 0)), int(rec.get("spent_cogs", 0)), rec.get("locked", false))
	if created != null:
		checked_templates[template_id] = true  # create ran template.validate() or it was already checked
	return created


static func _decode_rows(raw: Array, affix: bool, diag: ValidationResult) -> Array[ItemRolledValue]:
	var rows: Array[ItemRolledValue] = []
	for entry: Variant in raw:
		if not entry is Dictionary:
			_problem(diag, "rolls", "Expected roll object.")
			rows.clear()
			return rows
		var rec: Dictionary = entry
		if not _exact_keys(rec, AFFIX_FIELDS if affix else MAIN_FIELDS) \
				or not rec.get("stat_id") is String or not rec.get("kind") is String \
				or not SaveWireNumbers.is_safe_integer(rec.get("value")) \
				or (affix and not rec.get("affix_id") is String):
			_problem(diag, "rolls", "Invalid closed roll record.")
			rows.clear()
			return rows
		rows.append(ItemRolledValue.create(StringName(rec.get("affix_id", "")),
			StringName(rec["stat_id"]), StringName(rec["kind"]), int(rec["value"])))
	return rows


static func _encode_rows(rows: Array[ItemRolledValue], affix: bool) -> Array:
	var encoded: Array = []
	for row: ItemRolledValue in rows:
		var record := {"stat_id": String(row.stat_id), "kind": String(row.kind), "value": row.value}
		if affix:
			record["affix_id"] = String(row.affix_id)
		encoded.append(record)
	return encoded


static func _decode_ids(raw: Array, path: String, diag: ValidationResult) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: Variant in raw:
		if not id is String:
			_problem(diag, path, "Expected instance ID string.")
			result.clear()
			return result
		result.append(StringName(id))
	return result


static func _strings(ids: Array[StringName]) -> Array:
	var result: Array = []
	for id: StringName in ids:
		result.append(String(id))
	return result


static func _exact_keys(rec: Dictionary, fields: Array[String]) -> bool:
	if rec.size() != fields.size():
		return false
	for key: Variant in rec:
		if not key is String or not fields.has(key):
			return false
	return true


static func _problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(ValidationResult.CODE_UNKNOWN_KIND, "v101_item_wire", path, message)
