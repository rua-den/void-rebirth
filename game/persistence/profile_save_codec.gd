class_name ProfileSaveCodec
extends RefCounted
## D07 version-1 JSON schema and structural validation. Content references can be
## additionally checked by F15 against its validated item/area catalogs before apply.

const SAVE_VERSION: int = 1
const KNOWN_CLASSES: Array[String] = ["warrior", "mage"]
const KNOWN_AREAS: Array[String] = ["area_01", "area_02"]
const KNOWN_SLOTS: Array[String] = ["weapon", "armor", "trinket"]
const MAX_LEVEL: int = 30
const MAX_INVENTORY: int = 24
## JSON number values are accepted only inside IEEE-754's exact integer range.
const MAX_SAFE_INTEGER: int = 9007199254740991


static func new_profile() -> Dictionary:
	return {"save_version": SAVE_VERSION, "last_character_id": "", "characters": {}}


static func encode(snapshot: SaveSnapshot) -> String:
	return JSON.stringify(snapshot.duplicate_data(), "\t", false)


static func decode(json_text: String, template_slots: Dictionary = {}) -> Dictionary:
	var parser := JSON.new()
	var parse_error := parser.parse(json_text)
	var diagnostics := ValidationResult.new()
	if parse_error != OK:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "profile", "$", "Invalid JSON at line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return {"data": {}, "diagnostics": diagnostics}
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "profile", "$", "Root must be a JSON object.")
		return {"data": {}, "diagnostics": diagnostics}
	var normalized: Dictionary = _normalize(parsed)
	var notices: Array[String] = []
	_sanitize_equipment(normalized, template_slots, notices)
	diagnostics = validate(normalized, template_slots)
	return {"data": normalized if diagnostics.is_valid() else {}, "diagnostics": diagnostics, "notices": notices}


static func validate(profile: Dictionary, template_slots: Dictionary = {}) -> ValidationResult:
	var out := ValidationResult.new()
	_check_exact_keys(profile, ["save_version", "last_character_id", "characters"], "profile", out)
	if not profile.has("save_version") or not _is_integer(profile["save_version"]):
		out.add(ValidationResult.CODE_NULL_VALUE, "profile", "save_version", "Required integer.")
	elif not _is_safe_integer(profile["save_version"]):
		out.add(ValidationResult.CODE_OUT_OF_RANGE, "profile", "save_version", "Integer is outside the exact JSON-safe range.")
	elif int(profile["save_version"]) > SAVE_VERSION:
		out.add(ValidationResult.CODE_OUT_OF_RANGE, "profile", "save_version", "Unsupported future save version.")
	elif int(profile["save_version"]) != SAVE_VERSION:
		out.add(ValidationResult.CODE_OUT_OF_RANGE, "profile", "save_version", "Unsupported save version.")
	if not profile.get("last_character_id", "") is String:
		out.add(ValidationResult.CODE_NULL_VALUE, "profile", "last_character_id", "Must be a string.")
	if not profile.get("characters") is Dictionary:
		out.add(ValidationResult.CODE_NULL_VALUE, "profile", "characters", "Must be an object.")
		return out
	var chars: Dictionary = profile["characters"]
	for id_variant: Variant in chars:
		var id: String = str(id_variant)
		var path := "characters.%s" % id
		var rec: Variant = chars[id_variant]
		if not rec is Dictionary:
			out.add(ValidationResult.CODE_NULL_VALUE, "profile", path, "Character record must be an object.")
			continue
		_validate_character(id, rec, path, out, template_slots)
	var last_id: String = str(profile.get("last_character_id", ""))
	if last_id != "" and not chars.has(last_id):
		out.add(ValidationResult.CODE_UNKNOWN_KIND, "profile", "last_character_id", "Must reference an existing character.")
	return out


static func _validate_character(id: String, rec: Dictionary, path: String, out: ValidationResult, template_slots: Dictionary) -> void:
	var required := ["class_id", "level", "exp", "next_wave", "conquest_complete", "area_unlocks", "inventory", "equipment", "item_counter", "attempt_counter", "run_seed"]
	_check_exact_keys(rec, required, path, out)
	for key: String in required:
		if not rec.has(key):
			out.add(ValidationResult.CODE_NULL_VALUE, "profile", path + "." + key, "Required field missing.")
	var class_id: String = str(rec.get("class_id", ""))
	if not KNOWN_CLASSES.has(class_id):
		out.add(ValidationResult.CODE_UNKNOWN_CLASS, id, path + ".class_id", "Class must be warrior or mage.")
	for key: String in ["level", "exp", "next_wave", "item_counter", "attempt_counter", "run_seed"]:
		if rec.has(key) and not _is_safe_integer(rec[key]):
			out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + "." + key, "Must be an integer within the exact JSON-safe range.")
	var level_is_integer: bool = _is_safe_integer(rec.get("level", null))
	var exp_is_integer: bool = _is_safe_integer(rec.get("exp", null))
	var item_counter_is_integer: bool = _is_safe_integer(rec.get("item_counter", null))
	if level_is_integer and (int(rec["level"]) < 1 or int(rec["level"]) > MAX_LEVEL):
		out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".level", "Must be in 1..30.")
	if exp_is_integer and int(rec["exp"]) < 0:
		out.add(ValidationResult.CODE_NEGATIVE, id, path + ".exp", "Must be nonnegative.")
	if level_is_integer and exp_is_integer:
		var level: int = int(rec["level"])
		var exp: int = int(rec["exp"])
		if level == MAX_LEVEL and exp != 0:
			out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".exp", "Must be zero at level 30.")
		elif level >= 1 and level < MAX_LEVEL:
			var threshold: int = 15 + 8 * level + level * level
			if exp >= threshold:
				out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".exp", "EXP must be below the D10 threshold for this level.")
	if _is_safe_integer(rec.get("next_wave", null)) and (int(rec["next_wave"]) < 1 or int(rec["next_wave"]) > 30):
		out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".next_wave", "Must be in 1..30.")
	for key: String in ["item_counter", "attempt_counter"]:
		if _is_safe_integer(rec.get(key, null)) and int(rec[key]) < 0:
			out.add(ValidationResult.CODE_NEGATIVE, id, path + "." + key, "Must be nonnegative.")
	if typeof(rec.get("conquest_complete", false)) != TYPE_BOOL:
		out.add(ValidationResult.CODE_NULL_VALUE, id, path + ".conquest_complete", "Must be boolean.")
	_validate_areas(rec.get("area_unlocks"), id, path, out)
	if rec.get("area_unlocks") is Array and not rec["area_unlocks"].has("area_01"):
		out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".area_unlocks", "area_01 must always be unlocked.")
	if rec.get("area_unlocks") is Array and typeof(rec.get("conquest_complete")) == TYPE_BOOL:
		var has_second_area: bool = rec["area_unlocks"].has("area_02")
		if bool(rec["conquest_complete"]) != has_second_area:
			out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".area_unlocks", "area_02 unlock and conquest_complete must agree (D05).")
	var seen: Dictionary = {}
	_validate_items(rec.get("inventory"), id, path + ".inventory", MAX_INVENTORY, seen, out, template_slots)
	_validate_equipment(rec.get("equipment"), id, path + ".equipment", seen, out, template_slots)
	# Current D07 records use character ids as inventory ID prefixes. Preserve independent identity.
	for item_id: Variant in seen:
		var suffix := str(item_id).trim_prefix(id + "#")
		if not str(item_id).begins_with(id + "#") or not suffix.is_valid_int() or int(suffix) < 1 or not item_counter_is_integer or int(suffix) > int(rec["item_counter"]):
			out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path + ".item_counter", "Item ids must be character_id#n within item_counter.")


static func _is_integer(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value) and value == roundf(value))


static func _is_safe_integer(value: Variant) -> bool:
	return _is_integer(value) and abs(float(value)) <= float(MAX_SAFE_INTEGER)


static func _check_exact_keys(data: Dictionary, expected: Array, path: String, out: ValidationResult) -> void:
	for key: Variant in data:
		if not expected.has(str(key)):
			out.add(ValidationResult.CODE_UNKNOWN_KIND, "profile", path + "." + str(key), "Field is outside the approved version-1 schema.")


static func _normalize(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT and _is_safe_integer(value):
		return int(value)
	if value is Array:
		var array: Array = []
		for entry: Variant in value:
			array.append(_normalize(entry))
		return array
	if value is Dictionary:
		var dictionary: Dictionary = {}
		for key: Variant in value:
			dictionary[key] = _normalize(value[key])
		return dictionary
	return value


static func _validate_areas(value: Variant, id: String, path: String, out: ValidationResult) -> void:
	if not value is Array:
		out.add(ValidationResult.CODE_NULL_VALUE, id, path + ".area_unlocks", "Must be an array.")
		return
	var seen := {}
	for i: int in value.size():
		var area: String = str(value[i])
		if not KNOWN_AREAS.has(area):
			out.add(ValidationResult.CODE_UNKNOWN_KIND, id, "%s.area_unlocks[%d]" % [path, i], "Unknown area id.")
		if seen.has(area):
			out.add(ValidationResult.CODE_DUPLICATE_ID, id, "%s.area_unlocks[%d]" % [path, i], "Area unlocks are a set.")
		seen[area] = true


static func _validate_items(value: Variant, id: String, path: String, limit: int, seen: Dictionary, out: ValidationResult, template_slots: Dictionary) -> void:
	if not value is Array:
		out.add(ValidationResult.CODE_NULL_VALUE, id, path, "Must be an array.")
		return
	if value.size() > limit:
		out.add(ValidationResult.CODE_OUT_OF_RANGE, id, path, "Exceeds capacity.")
	for i: int in value.size():
		var entry: Variant = value[i]
		var entry_path := "%s[%d]" % [path, i]
		if not entry is Dictionary or not entry.has("item_instance_id") or not entry.has("template_id") or str(entry.get("template_id", "")) == "":
			out.add(ValidationResult.CODE_NULL_VALUE, id, entry_path, "Needs item_instance_id and template_id.")
			continue
		var item_id := str(entry["item_instance_id"])
		var template_id := str(entry["template_id"])
		if item_id == "" or seen.has(item_id):
			out.add(ValidationResult.CODE_DUPLICATE_ID, id, entry_path + ".item_instance_id", "Item id must be unique and nonempty.")
		if not template_slots.has(template_id):
			out.add(ValidationResult.CODE_UNKNOWN_KIND, id, entry_path + ".template_id", "Template id is missing from the validated item catalog.")
		seen[item_id] = true


static func _validate_equipment(value: Variant, id: String, path: String, seen: Dictionary, out: ValidationResult, template_slots: Dictionary) -> void:
	if not value is Dictionary:
		out.add(ValidationResult.CODE_NULL_VALUE, id, path, "Must be an object.")
		return
	for slot_variant: Variant in value:
		var slot := str(slot_variant)
		var entry: Variant = value[slot_variant]
		var entry_path := path + "." + slot
		if not KNOWN_SLOTS.has(slot):
			out.add(ValidationResult.CODE_UNKNOWN_KIND, id, entry_path, "Unknown equipment slot.")
		if not entry is Dictionary or not entry.has("item_instance_id") or not entry.has("template_id") or str(entry.get("template_id", "")) == "":
			out.add(ValidationResult.CODE_NULL_VALUE, id, entry_path, "Needs item_instance_id and template_id.")
			continue
		var item_id := str(entry["item_instance_id"])
		if item_id == "" or seen.has(item_id):
			out.add(ValidationResult.CODE_DUPLICATE_ID, id, entry_path + ".item_instance_id", "Item id must be unique across inventory and equipment.")
		if not template_slots.has(str(entry["template_id"])) or str(template_slots[str(entry["template_id"])]) != slot:
			out.add(ValidationResult.CODE_UNKNOWN_KIND, id, entry_path + ".template_id", "Template must exist and belong to this slot.")
		seen[item_id] = true


static func _sanitize_equipment(profile: Dictionary, template_slots: Dictionary, notices: Array[String]) -> void:
	if not profile.get("characters") is Dictionary:
		return
	for id_variant: Variant in profile["characters"]:
		var id := str(id_variant)
		var rec: Variant = profile["characters"][id_variant]
		if not rec is Dictionary or not rec.get("equipment") is Dictionary:
			continue
		var equipment: Dictionary = rec["equipment"]
		var item_counter_is_integer: bool = _is_safe_integer(rec.get("item_counter", null))
		var item_counter: int = int(rec["item_counter"]) if item_counter_is_integer else -1
		var inventory_ids: Dictionary = {}
		if rec.get("inventory") is Array:
			for item: Variant in rec["inventory"]:
				if item is Dictionary:
					inventory_ids[str(item.get("item_instance_id", ""))] = true
		var kept: Dictionary = {}
		var equipment_ids: Dictionary = {}
		for slot_variant: Variant in equipment:
			var slot := str(slot_variant)
			var entry: Variant = equipment[slot_variant]
			var reason := ""
			if not KNOWN_SLOTS.has(slot):
				reason = "unknown slot"
			elif not entry is Dictionary or not entry.has("item_instance_id") or not entry.has("template_id"):
				reason = "malformed equipment entry"
			else:
				var item_id := str(entry["item_instance_id"])
				var template_id := str(entry["template_id"])
				var suffix := item_id.trim_prefix(id + "#")
				if template_id == "" or item_id == "" or inventory_ids.has(item_id) or equipment_ids.has(item_id):
					reason = "duplicate or empty equipment identity"
				elif not item_id.begins_with(id + "#") or not suffix.is_valid_int() or int(suffix) < 1 or not item_counter_is_integer or int(suffix) > item_counter:
					reason = "equipment identity outside character counter"
				elif not template_slots.has(template_id) or str(template_slots[template_id]) != slot:
					reason = "unknown template or template slot mismatch"
				else:
					equipment_ids[item_id] = true
					kept[slot] = {"item_instance_id": item_id, "template_id": template_id}
			if reason != "":
				notices.append("%s.equipment.%s dropped: %s." % [id, slot, reason])
		rec["equipment"] = kept
