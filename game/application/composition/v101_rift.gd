extends RefCounted
## Durable high-water marks per character. A closed run cannot resume from a save.
const LIMIT := 130 # By this floor every offset has met a >1M HP Gearwright.


static func initial() -> Dictionary:
	return {"runs": 0, "best_floor": 0, "start": 0, "last_floor": 0, "pending": {}}


static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 5 or not value.get("pending") is Dictionary:
		return false
	for key: String in ["runs", "start", "best_floor", "last_floor"]:
		if not SaveWireNumbers.is_safe_integer(value.get(key)) or value[key] < 0:
			return false
	if value.runs == 0:
		return value.start == 0 and value.last_floor == 0 and value.best_floor == 0 and value.pending.is_empty()
	if value.start < 1 or int(value.start) % 10 != 1 or value.start > value.best_floor + 1 \
			or value.best_floor >= LIMIT or value.last_floor > value.best_floor:
		return false
	if value.last_floor != 0 and value.last_floor < value.start:
		return false
	if value.runs == 1 and (value.start != 1 or value.last_floor != value.best_floor):
		return false
	return value.pending.is_empty() or (value.last_floor > 0 and int(value.last_floor) % 10 == 0)


static func unlocked(row: Dictionary) -> bool:
	return row.world_progress.areas.get("area_08", {}).get("cleared", false)


static func valid_row(row: Dictionary, catalog: Dictionary) -> bool:
	if not valid(row.get("rift")):
		return false
	var state: Dictionary = row.rift
	if state.runs == 0:
		return true
	if not unlocked(row):
		return false
	for floor_id: int in range(10, int(state.best_floor) + 1, 10):
		if not representable(row, floor_id):
			return false
	if state.pending.is_empty():
		return true
	# A waiting offer may predate a promotion, so any tier up to the current one is its own.
	for tier: int in range(3, silver_tier(row, catalog) + 1):
		if _matches(state.pending, silver(row, catalog, int(state.last_floor), tier)):
			return true
	return false


static func _matches(pending: Dictionary, expected: Dictionary) -> bool:
	# Godot JSON reads integers back as floats.
	if pending.size() != expected.size() or pending.get("template_id") != expected.get("template_id"):
		return false
	for key: String in ["main", "affixes"]:
		var rows: Variant = pending.get(key)
		if not rows is Array or rows.size() != expected[key].size():
			return false
		for i: int in rows.size():
			if not rows[i] is Dictionary or not SaveWireNumbers.is_safe_integer(rows[i].get("value")):
				return false
			var normalized: Dictionary = rows[i].duplicate()
			normalized.value = int(normalized.value)
			if normalized != expected[key][i]:
				return false
	return true


static func _seed(row: Dictionary, purpose: String) -> int:
	return ("rift|1|%s|%d|%s" % [row.character_id, int(row.run_seed), purpose]).hash()


static func boss_area(row: Dictionary, floor_id: int) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(row, "boss")
	@warning_ignore("integer_division")
	return AreaCatalog.AREA_IDS[(rng.randi_range(0, 7) + floor_id / 10 - 1) % 8]


static func modifiers(row: Dictionary, floor_id: int) -> Dictionary:
	var pool := EliteAffixes.AFFIX_IDS.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(row, "affixes")
	var order: Array[StringName] = []
	var result := {}
	@warning_ignore("integer_division")
	for i: int in floor_id / 5:
		if not pool.is_empty():
			var id: StringName = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			order.append(id)
			result[id] = 10000
		else:
			result[order[i % order.size()]] += 2500
	return result


@warning_ignore("integer_division")
static func scale(base: int, floor_id: int, step: int) -> int:
	return (base * (10000 + (floor_id - 1) * step) + 5000) / 10000


@warning_ignore("integer_division")
static func cogs(floor_id: int) -> int:
	return 2 + floor_id / 2


static func representable(row: Dictionary, floor_id: int) -> bool:
	if floor_id < 1 or floor_id >= LIMIT:
		return false
	if floor_id % 10 != 0:
		return true
	var area := AreaCatalog.shared().find(boss_area(row, floor_id))
	return area.id == &"area_01" or scale(AreaBossContent.record(area.boss_id).max_hp, floor_id, 600) <= StatRegistry.MAX_VALUE


static func legal(row: Dictionary, floor_id: int) -> bool:
	return unlocked(row) and row.rift.pending.is_empty() and row.rift.runs < SaveWireNumbers.MAX_SAFE_INTEGER \
		and floor_id % 10 == 1 and floor_id <= row.rift.best_floor + 1 and representable(row, floor_id)


## The tier a new Rift Silver has (V101-D100). A catalog that does not author the rank's
## tier still pays Area 08's own.
static func silver_tier(row: Dictionary, catalog: Dictionary) -> int:
	var tier := V101W2EquipmentRewards.drop_tier(&"area_08", 3, StringName(row.get("rank_id", "")))
	return tier if catalog.has(V101RustEquipmentContent.template_id(&"sword", false, tier)) else 3


## `tier` 0 means the character's current one.
static func silver(row: Dictionary, catalog: Dictionary, floor_id: int, tier: int = 0) -> Dictionary:
	var policy := V101W2EquipmentRewards.create_frontier_policy(&"area_08", catalog, ValidationResult.new(),
		tier if tier > 0 else silver_tier(row, catalog))
	if policy == null:
		return {}
	var prefix := "%d|%d|%d|0" % [_seed(row, "silver"), int(row.rift.runs), floor_id]
	var offer := policy.offer_of_quality(&"silver", prefix, StringName(row.class_id))
	if not offer.dropped():
		return {}
	return {"template_id": String(offer.template_id), "main": V101ItemWireCodec._encode_rows(offer.main, false),
		"affixes": V101ItemWireCodec._encode_rows(offer.affixes, true)}


static func preview(row: Dictionary, floor_id: int) -> Dictionary:
	var boss := ""
	if floor_id % 10 == 0:
		boss = String(AreaCatalog.shared().find(boss_area(row, floor_id)).boss_id).capitalize()
	var names: PackedStringArray = []
	if boss.is_empty():
		var buffs := modifiers(row, floor_id)
		for id: StringName in buffs:
			var boost := int(buffs[id]) - 10000
			names.append(EliteAffixes.display_name(id) + (" +%d%%" % roundi(boost / 100.0) if boost else ""))
	return {"floor": floor_id, "cogs": cogs(floor_id), "boss": boss, "modifiers": ", ".join(names)}


static func model(row: Dictionary, current: int) -> Dictionary:
	var state: Dictionary = row.rift
	var result := {"active": current > 0, "floor": current, "unlocked": unlocked(row),
		"pending": not state.pending.is_empty(), "best_floor": int(state.best_floor),
		"runs": int(state.runs), "starts": [], "options": []}
	if result.unlocked:
		if current > 0:
			result.next = preview(row, current + 1)
		else:
			for start: int in range(1, int(state.best_floor) + 2, 10):
				if legal(row, start):
					result.starts.append(start)
					var option := preview(row, start)
					option.next_boss = preview(row, start + 9).boss
					result.options.append(option)
	return result
