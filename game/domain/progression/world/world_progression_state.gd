class_name WorldProgressionState
extends RefCounted
## Character-local world state. Persistence owns the envelope; this class owns
## detached validation and snapshots of the world_progress block.

var unlocked_area_ids: Array[StringName] = []
var areas: Dictionary = {}
## The credit for the first promotion. EXT-05: the Area 03 boss earns it. A save that already
## holds it from the Hollow Warden keeps it.
var foundation_complete: bool = false
const FOUNDATION_AREA: StringName = &"area_03"
const _V4_EXTENSION_AREAS: Array[StringName] = [&"area_04", &"area_05", &"area_06", &"area_07", &"area_08"]
const MAX_SAFE_INTEGER: int = 9007199254740991

static func initial() -> WorldProgressionState:
	var state := WorldProgressionState.new()
	state.unlocked_area_ids = [&"area_01"]
	state.areas[&"area_01"] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	return state

static var _durable_catalog: AreaCatalog

## The area rows a v4 save carries (every populated area), shared by persistence and readers.
static func durable_catalog() -> AreaCatalog:
	if _durable_catalog == null:
		_durable_catalog = AreaCatalog.shared()
	return _durable_catalog

## The v4 world block of a new character.
static func initial_wire() -> Dictionary:
	return initial().wire_snapshot(durable_catalog())

## W2 readers (MvpGame) still use the Area 01 shape. Derived only: never persisted.
## Area 02 follows the Area 01 clear, as in v2. It says nothing about the promotion credit.
static func legacy_view(block: Dictionary) -> Dictionary:
	var done := bool(block["areas"]["area_01"]["cleared"])
	var unlocked: Array = ["area_01", "area_02"] if done else ["area_01"]
	return {"next_wave": int(block["areas"]["area_01"]["next_wave"]),
		"conquest_complete": done, "area_unlocks": unlocked}

static func from_snapshot(ids: Array[StringName], catalog: WorldCatalog) -> WorldProgressionState:
	var state := WorldProgressionState.new()
	if state.restore(ids, catalog):
		return state
	return null

static func from_wire_snapshot(snapshot: Dictionary, catalog: WorldCatalog) -> WorldProgressionState:
	var state := WorldProgressionState.new()
	if catalog is AreaCatalog and state.restore_wire_snapshot(snapshot, catalog):
		return state
	return null

static func from_legacy_snapshot(snapshot: Dictionary, catalog: WorldCatalog) -> WorldProgressionState:
	var state := WorldProgressionState.new()
	if catalog is AreaCatalog and state.restore_legacy(snapshot, catalog):
		return state
	return null

func contains(area_id: StringName) -> bool:
	return unlocked_area_ids.has(area_id)

func is_cleared(area_id: StringName) -> bool:
	var row: Variant = areas.get(area_id)
	return row is Dictionary and bool(row.get("cleared", false))

func area_progress(area_id: StringName) -> Dictionary:
	var row: Variant = areas.get(area_id)
	return row.duplicate(true) if row is Dictionary else {}

func ensure_catalog(catalog: WorldCatalog) -> void:
	for area: AreaDefinition in catalog.areas:
		if area != null and area.populated and not areas.has(area.id):
			areas[area.id] = {"next_wave": 1, "cleared": false, "boss_clears": 0}

func unlock(area_id: StringName, catalog: WorldCatalog) -> bool:
	var area: AreaDefinition = catalog.find(area_id)
	if area == null or contains(area_id):
		return false
	unlocked_area_ids.append(area_id)
	return true

func record_boss_clear(area_id: StringName, wave: int, catalog: WorldCatalog) -> bool:
	var area := catalog.find(area_id)
	if area == null or not area.populated or not contains(area_id) or wave != area.boss_wave:
		return false
	if area.unlock_requires_area_id != &"" and not is_cleared(area.unlock_requires_area_id):
		return false
	var row := area_progress(area_id)
	if row.is_empty():
		row = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	var current_clears: Variant = row.get("boss_clears", 0)
	if not _safe_nonnegative(current_clears) or int(current_clears) >= MAX_SAFE_INTEGER:
		return false
	row["next_wave"] = area.final_wave
	row["cleared"] = true
	# The service de-duplicates one event identity; each later accepted boss
	# clear (for example a rematch/new attempt) is a distinct clear.
	row["boss_clears"] = int(row.get("boss_clears", 0)) + 1
	areas[area_id] = row
	if area_id == FOUNDATION_AREA:
		foundation_complete = true
	return true

func record_wave_completed(area_id: StringName, wave: int, catalog: WorldCatalog) -> bool:
	var area := catalog.find(area_id)
	if area == null or not area.populated or not contains(area_id) or wave < 1 or wave >= area.boss_wave:
		return false
	var row := area_progress(area_id)
	if row.is_empty() or bool(row.get("cleared", false)):
		return false
	var expected := int(row.get("next_wave", 1))
	if wave != expected:
		return false
	row["next_wave"] = wave + 1
	areas[area_id] = row
	return true

func unlock_eligible(catalog: WorldCatalog, level: int, rank_id: StringName = AttributeAllocation.BASE) -> bool:
	var changed := false
	for area: AreaDefinition in catalog.areas:
		if area == null or not area.populated or contains(area.id) or area.unlock_requires_area_id == &"":
			continue
		if not is_cleared(area.unlock_requires_area_id) or level < area.unlock_min_level or not area.meets_rank_gate(rank_id):
			continue
		changed = unlock(area.id, catalog) or changed
	return changed

## Rank-gated entries must make sense for the durable character, in addition to the
## world snapshot's own predecessor and frontier checks.
func rank_gates_met(catalog: AreaCatalog, level: int, rank_id: StringName) -> bool:
	for id: StringName in unlocked_area_ids:
		var area := catalog.find(id)
		if area == null or (area.rank_gate != AttributeAllocation.BASE and (
				not area.meets_rank_gate(rank_id) or level < area.unlock_min_level)):
			return false
	return true

func snapshot() -> Array[StringName]:
	return unlocked_area_ids.duplicate()

func wire_snapshot(catalog: WorldCatalog) -> Dictionary:
	var rows: Dictionary = {}
	for area: AreaDefinition in catalog.areas:
		if area != null and area.populated:
			var row := area_progress(area.id)
			if row.is_empty():
				row = {"next_wave": 1, "cleared": false, "boss_clears": 0}
			rows[String(area.id)] = row.duplicate(true)
	return {"area_unlocks": unlocked_area_ids.map(func(id: StringName) -> String: return String(id)),
			"areas": rows, "foundation_complete": foundation_complete}

func validate(catalog: WorldCatalog) -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	var previous_order := -1
	var enforce_area_prefix := catalog is AreaCatalog
	for area_index: int in unlocked_area_ids.size():
		var area_id: StringName = unlocked_area_ids[area_index]
		var unlocked_area := catalog.find(area_id)
		if unlocked_area == null:
			result.add(ValidationResult.CODE_EMPTY_ID, "world_progression", "unlocked_area_ids", "Unknown unlocked area: %s" % area_id)
		elif enforce_area_prefix and unlocked_area.order != previous_order + 1:
			result.add(ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE, "world_progression", "unlocked_area_ids", "Area unlocks must be an ordered contiguous prefix.")
		elif enforce_area_prefix and not unlocked_area.populated:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "unlocked_area_ids", "Reserved areas cannot be unlocked.")
		if seen.has(area_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, "world_progression", "unlocked_area_ids", "Duplicate unlocked area: %s" % area_id)
		seen[area_id] = true
		if enforce_area_prefix and unlocked_area != null:
			previous_order = unlocked_area.order
	if not contains(&"area_01"):
		result.add(ValidationResult.CODE_EMPTY_ID, "world_progression", "unlocked_area_ids", "area_01 must remain unlocked.")
	# Plain WorldCatalog fixtures are intentionally only required to satisfy the
	# shared unlocked-ID boundary above.  Per-area progression rows and the
	# Area 01 foundation proof belong to AreaCatalog's durable contract.
	if not catalog is AreaCatalog:
		return result
	var predecessor_cleared := true
	var area_01_cleared := false
	var foundation_area_cleared := false
	var has_populated_area_01 := false
	for area: AreaDefinition in catalog.areas:
		if area == null or not area.populated:
			continue
		var row: Variant = areas.get(area.id)
		if not row is Dictionary:
			result.add(ValidationResult.CODE_NULL_VALUE, "world_progression", "areas.%s" % area.id, "Missing area progression row.")
			continue
		if row.keys().size() != 3 or not row.has_all(["next_wave", "cleared", "boss_clears"]):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s" % area.id, "Area row keys are incomplete or unknown.")
			continue
		var next_wave: Variant = row["next_wave"]
		var clears: Variant = row["boss_clears"]
		var next_valid: bool = _safe_nonnegative(next_wave) and int(next_wave) >= 1 and int(next_wave) <= area.final_wave
		var clears_valid: bool = _safe_nonnegative(clears)
		var cleared_valid: bool = typeof(row["cleared"]) == TYPE_BOOL
		if not next_valid:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s.next_wave" % area.id, "Next wave is outside the authored range.")
		if not cleared_valid or not clears_valid:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s" % area.id, "Area completion fields are invalid.")
		if not next_valid or not clears_valid or not cleared_valid:
			continue
		var cleared: bool = row["cleared"]
		if cleared and int(clears) < 1:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s" % area.id, "Cleared area must retain boss proof.")
		if not cleared and int(clears) > 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s" % area.id, "Uncleared area cannot retain boss clears.")
		if cleared and area.id == &"area_01" and (int(next_wave) < 1 or int(next_wave) > area.final_wave):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s.next_wave" % area.id, "Cleared area frontier is outside the authored range.")
		if cleared and area.id != &"area_01" and int(next_wave) != area.boss_wave:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s.next_wave" % area.id, "Cleared area must retain its boss boundary.")
		if not contains(area.id) and (int(next_wave) != 1 or cleared or int(clears) != 0):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "areas.%s" % area.id, "Locked area cannot retain progression.")
		if area.id == &"area_01":
			area_01_cleared = cleared
			has_populated_area_01 = true
		if area.id == FOUNDATION_AREA:
			foundation_area_cleared = cleared
		if area.id != &"area_01" and contains(area.id) and not predecessor_cleared:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "area_unlocks", "Unlocked areas must not skip a cleared predecessor.")
		predecessor_cleared = cleared
	# The credit always rests on a boss clear: at least the Warden (older saves), and always Area 03.
	if has_populated_area_01 and ((foundation_complete and not area_01_cleared)
			or (foundation_area_cleared and not foundation_complete)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "world_progression", "foundation_complete", "Foundation proof must match the boss clears.")
	return result

## Legacy W2 snapshots are accepted only as an in-memory upgrade. WP11 owns writing the v4 shape.
func restore(ids: Array[StringName], catalog: WorldCatalog) -> bool:
	var candidate := WorldProgressionState.new()
	# W2 validates the two legacy identities as an unordered membership set;
	# canonicalize only after that boundary. AreaCatalog snapshots stay ordered.
	if not catalog is AreaCatalog and ids.size() == 2 and ids.has(&"area_01") and ids.has(&"area_02"):
		candidate.unlocked_area_ids = [&"area_01", &"area_02"]
	else:
		candidate.unlocked_area_ids = ids.duplicate()
	for area: AreaDefinition in catalog.areas:
		if area != null and area.populated:
			candidate.areas[area.id] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	if ids.has(&"area_02"):
		candidate.areas[&"area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
		candidate.foundation_complete = true # A v2 save's Warden credit; not read for a v4 save.
	if not candidate.validate(catalog).is_valid():
		return false
	unlocked_area_ids = candidate.unlocked_area_ids
	areas = candidate.areas
	foundation_complete = candidate.foundation_complete
	return true

func restore_legacy(snapshot: Dictionary, catalog: WorldCatalog) -> bool:
	if not catalog is AreaCatalog:
		return false
	if snapshot.keys().size() != 3 or not snapshot.has_all(["next_wave", "conquest_complete", "area_unlocks"]):
		return false
	if typeof(snapshot["conquest_complete"]) != TYPE_BOOL or not snapshot["area_unlocks"] is Array:
		return false
	var next_wave: Variant = snapshot["next_wave"]
	if not _safe_nonnegative(next_wave) or int(next_wave) < 1 or int(next_wave) > WaveFixture.FINAL_WAVE:
		return false
	# Validate the raw legacy identities before any canonicalization.  In
	# particular, ["area_02"] must not be repaired into the canonical prefix.
	var raw_ids: Array[String] = []
	for raw_id: Variant in snapshot["area_unlocks"]:
		if typeof(raw_id) != TYPE_STRING:
			return false
		raw_ids.append(raw_id)
	var ids: Array[StringName] = []
	for raw_id: String in raw_ids:
		var id := StringName(raw_id)
		if not catalog.find(id) or (catalog is AreaCatalog and not catalog.find(id).populated) or ids.has(id):
			return false
		ids.append(id)
	if not ids.has(&"area_01") or ids.size() > 2 or (ids.size() == 2 and not ids.has(&"area_02")) \
			or bool(snapshot["conquest_complete"]) != ids.has(&"area_02"):
		return false
	# The codec accepts the two canonical IDs in either order; detached state
	# stores the ordered prefix after all raw IDs have passed validation.
	if ids.has(&"area_02"):
		ids = [&"area_01", &"area_02"]
	var candidate := WorldProgressionState.new()
	if not candidate.restore(ids, catalog):
		return false
	if candidate.areas.has(&"area_01"):
		var row: Dictionary = candidate.areas[&"area_01"]
		row["next_wave"] = int(next_wave)
		row["cleared"] = bool(snapshot["conquest_complete"]) or ids.has(&"area_02")
		row["boss_clears"] = 1 if row["cleared"] else 0
		candidate.areas[&"area_01"] = row
		candidate.foundation_complete = row["cleared"]
	if not candidate.validate(catalog).is_valid():
		return false
	unlocked_area_ids = candidate.unlocked_area_ids.duplicate()
	areas = candidate.areas.duplicate(true)
	foundation_complete = candidate.foundation_complete
	return true

func restore_wire_snapshot(snapshot: Dictionary, catalog: WorldCatalog) -> bool:
	if not catalog is AreaCatalog:
		return false
	if snapshot.keys().size() != 3 or not snapshot.has_all(["area_unlocks", "areas", "foundation_complete"]):
		return false
	if typeof(snapshot["foundation_complete"]) != TYPE_BOOL or not snapshot["area_unlocks"] is Array or not snapshot["areas"] is Dictionary:
		return false
	var candidate := WorldProgressionState.new()
	for raw_id: Variant in snapshot["area_unlocks"]:
		if typeof(raw_id) != TYPE_STRING or String(StringName(raw_id)) != raw_id:
			return false
		candidate.unlocked_area_ids.append(StringName(raw_id))
	for raw_id: Variant in snapshot["areas"].keys():
		if typeof(raw_id) != TYPE_STRING or String(StringName(raw_id)) != raw_id:
			return false
		var id := StringName(raw_id)
		var area := catalog.find(id)
		if area == null or not area.populated or candidate.areas.has(id) or not snapshot["areas"][raw_id] is Dictionary:
			return false
		candidate.areas[id] = snapshot["areas"][raw_id].duplicate(true)
		var row: Dictionary = candidate.areas[id]
		if row.has("next_wave") and not _safe_nonnegative(row["next_wave"]):
			return false
		if row.has("next_wave") and row["next_wave"] is float:
			row["next_wave"] = int(row["next_wave"])
		if row.has("boss_clears") and not _safe_nonnegative(row["boss_clears"]):
			return false
		if row.has("boss_clears") and row["boss_clears"] is float:
			row["boss_clears"] = int(row["boss_clears"])
	var missing_tail := false
	for area: AreaDefinition in catalog.areas:
		if area == null or not area.populated:
			continue
		if candidate.areas.has(area.id):
			# A legitimate older catalog is a prefix, never a hole before a newer row.
			if missing_tail:
				return false
			continue
		# W5/W6/W7 saves have three/four/five rows. Missing added rows are
		# compatible only as an unopened trailing extension.
		if not _V4_EXTENSION_AREAS.has(area.id) or candidate.contains(area.id):
			return false
		missing_tail = true
		candidate.areas[area.id] = {"next_wave": 1, "cleared": false, "boss_clears": 0}
	candidate.foundation_complete = snapshot["foundation_complete"]
	if not candidate.validate(catalog).is_valid():
		return false
	unlocked_area_ids = candidate.unlocked_area_ids.duplicate()
	areas = candidate.areas.duplicate(true)
	foundation_complete = candidate.foundation_complete
	return true

func _safe_nonnegative(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return false
	if typeof(value) == TYPE_INT:
		return value >= 0 and value <= MAX_SAFE_INTEGER
	if typeof(value) == TYPE_FLOAT:
		return is_finite(value) and value >= 0.0 and value <= float(MAX_SAFE_INTEGER) and floor(value) == value
	return false
