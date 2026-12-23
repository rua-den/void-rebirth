class_name V101LoopSaveBlocks
extends RefCounted
## Closed v4 `character.loop` and `character.collection` blocks (LOOP_SYSTEMS 1.8,
## 4.5, 4.9, 5.4). Defaults and shape validation only: no draws, claims, grants or
## Director transitions. Callers pass JSON-normalized data.

const LOOP_FIELDS: Array[String] = ["director", "bounties"]
const DIRECTOR_FIELDS: Array[String] = ["settings", "last_state", "last_area", "death_streak"]
const SETTING_FIELDS: Array[String] = ["auto_advance", "auto_retry", "retry_limit",
	"fallback_mode", "resume_on_launch"]
## ADVANCE_BANNER and RETRY_COUNTDOWN are transient and never persisted.
const LAST_STATES: Array[String] = ["IDLE_MENU", "CONQUEST", "FARM", "BOSS_REMATCH"]
const FALLBACK_MODES: Array[String] = ["best_farm", "stay_menu"]
const MAX_RETRY_LIMIT: int = 5
const MAX_DEATH_STREAK: int = 99
const BOUNTY_FIELDS: Array[String] = ["serial", "active", "claimed_ids", "claimed_total",
	"chest_serial", "chest_queue", "pending_chests", "last_rerolled_id"]
const BOUNTY_ENTRY_FIELDS: Array[String] = ["bounty_id", "template", "area", "params",
	"progress", "target", "state", "reward"]
const REWARD_FIELDS: Array[String] = ["gold", "cogs"]
const CHEST_FIELDS: Array[String] = ["chest_id", "band", "source"]
const BOUNTY_STATES: Array[String] = ["active", "complete"]
const CHEST_SOURCES: Array[String] = ["bounty", "milestone"]
## Empty means "not drawn yet": the first menu open draws the full board.
const ACTIVE_BOUNTIES: int = 3
const MAX_CLAIMED_IDS: int = 64
const MAX_CHEST_QUEUE: int = 5
const MAX_BAND: int = 8
const COLLECTION_FIELDS: Array[String] = ["milestones"]
## Templates whose card cannot be advanced or described without these parameters; the listed
## type is the required one.
const REQUIRED_PARAMS: Dictionary = {
	"hunt_archetype": {"archetype": TYPE_STRING}, "newcomer": {"archetype": TYPE_STRING},
	"mastery_drill": {"family": TYPE_STRING}, "swift_cycle": {"seconds": TYPE_INT},
	"frontier": {"wave": TYPE_INT, "from": TYPE_INT}}


static func default_loop(last_area: String = "area_01") -> Dictionary:
	return {"director": {"settings": {"auto_advance": true, "auto_retry": true, "retry_limit": 2,
				"fallback_mode": "best_farm", "resume_on_launch": false},
			"last_state": "IDLE_MENU", "last_area": last_area, "death_streak": 0},
		"bounties": {"serial": 0, "active": [], "claimed_ids": [], "claimed_total": 0,
			"chest_serial": 0, "chest_queue": [], "pending_chests": 0, "last_rerolled_id": ""}}


static func default_collection() -> Dictionary:
	return {"milestones": []}


## LOOP_SYSTEMS 5.4, upgrade only: ids already reached by facts v2 records durably.
## Listing an id marks it claimed, so no later grant can pay it. Nothing is paid here.
static func reached_collection(level: int, area_01_cleared: bool) -> Dictionary:
	var ids: Array = []
	if area_01_cleared:
		ids.append("ms.area_clear.area_01")
	for threshold: int in [10, 20, 30]:
		if level >= threshold:
			ids.append("ms.level.%d" % threshold)
	return {"milestones": ids}


static func valid_loop(value: Variant, unlocked_areas: Array) -> bool:
	return (_closed(value, LOOP_FIELDS) and _valid_director(value["director"], unlocked_areas)
		and _valid_bounties(value["bounties"], unlocked_areas))


## A sorted set of stable `ms.*` identities. Catalog membership belongs to P1-WP10.
static func valid_collection(value: Variant) -> bool:
	if not _closed(value, COLLECTION_FIELDS) or not value["milestones"] is Array:
		return false
	var previous := ""
	for id: Variant in value["milestones"]:
		if not id is String or id <= previous or not _milestone_id(id):
			return false
		previous = id
	return true


static func _valid_director(value: Variant, unlocked_areas: Array) -> bool:
	if not _closed(value, DIRECTOR_FIELDS) or not _closed(value["settings"], SETTING_FIELDS):
		return false
	var settings: Dictionary = value["settings"]
	for field: String in ["auto_advance", "auto_retry", "resume_on_launch"]:
		if typeof(settings[field]) != TYPE_BOOL:
			return false
	return (_count(settings["retry_limit"]) and settings["retry_limit"] <= MAX_RETRY_LIMIT
		and _one_of(settings["fallback_mode"], FALLBACK_MODES)
		and _one_of(value["last_state"], LAST_STATES)
		and value["last_area"] is String and unlocked_areas.has(value["last_area"])
		and _count(value["death_streak"]) and value["death_streak"] <= MAX_DEATH_STREAK)


static func _valid_bounties(value: Variant, unlocked_areas: Array) -> bool:
	if not _closed(value, BOUNTY_FIELDS):
		return false
	for field: String in ["serial", "claimed_total", "chest_serial", "pending_chests"]:
		if not _count(value[field]):
			return false
	var active: Variant = value["active"]
	var claimed: Variant = value["claimed_ids"]
	var chests: Variant = value["chest_queue"]
	var rerolled: Variant = value["last_rerolled_id"]
	if (not active is Array or not (active.is_empty() or active.size() == ACTIVE_BOUNTIES)
			or not claimed is Array or claimed.size() > MAX_CLAIMED_IDS
			or claimed.size() > value["claimed_total"]
			or not chests is Array or chests.size() > MAX_CHEST_QUEUE
			or not rerolled is String or not (rerolled.is_empty() or _id(rerolled))):
		return false
	var seen: Dictionary = {}
	for id: Variant in claimed:
		if not _bounty_id(id, value["serial"]) or seen.has(id):
			return false
		seen[id] = true
	for entry: Variant in active:
		if not _valid_bounty(entry, value["serial"], unlocked_areas) or seen.has(entry["bounty_id"]):
			return false
		seen[entry["bounty_id"]] = true
	var chest_ids: Dictionary = {}
	for chest: Variant in chests:
		if (not _closed(chest, CHEST_FIELDS) or not _id(chest["chest_id"]) or chest_ids.has(chest["chest_id"])
				or not _count(chest["band"]) or chest["band"] < 1 or chest["band"] > MAX_BAND
				or not _one_of(chest["source"], CHEST_SOURCES)):
			return false
		chest_ids[chest["chest_id"]] = true
	return true


static func _valid_bounty(entry: Variant, serial: int, unlocked_areas: Array) -> bool:
	if (not _closed(entry, BOUNTY_ENTRY_FIELDS) or not _bounty_id(entry["bounty_id"], serial)
			or not _id(entry["template"]) or not entry["area"] is String
			or not unlocked_areas.has(entry["area"]) or not entry["params"] is Dictionary
			or not _count(entry["progress"]) or not _count(entry["target"]) or entry["target"] < 1
			or entry["progress"] > entry["target"] or not _one_of(entry["state"], BOUNTY_STATES)
			or (entry["state"] == "complete" and entry["progress"] != entry["target"])):
		return false
	# Template-specific parameters stay open by name, typed by value (integer or content ID).
	for key: Variant in entry["params"]:
		var param: Variant = entry["params"][key]
		if not _id(key) or not (_count(param) or _id(param)):
			return false
	var required: Dictionary = REQUIRED_PARAMS.get(entry["template"], {})
	for key: String in required:
		if typeof(entry["params"].get(key)) != required[key]:
			return false
	var reward: Variant = entry["reward"]
	return _closed(reward, REWARD_FIELDS) and _count(reward["gold"]) and _count(reward["cogs"])


static func _bounty_id(value: Variant, serial: int) -> bool:
	if not value is String or not value.begins_with("bty_"):
		return false
	var suffix: String = value.trim_prefix("bty_")
	return (suffix.length() <= 16 and suffix.is_valid_int() and str(suffix.to_int()) == suffix
		and suffix.to_int() >= 0 and suffix.to_int() <= serial)


static func _milestone_id(id: String) -> bool:
	var parts := id.split(".")
	if parts.size() < 2 or parts[0] != "ms":
		return false
	for part: String in parts:
		if part.is_empty():
			return false
		for index: int in part.length():
			var c := part.unicode_at(index)
			if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
				return false
	return true


static func _id(value: Variant) -> bool:
	return value is String and V101ItemTemplate.valid_id(StringName(value))


static func _one_of(value: Variant, allowed: Array[String]) -> bool:
	return value is String and allowed.has(value)


static func _count(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and SaveWireNumbers.is_safe_integer(value)


static func _closed(value: Variant, fields: Array[String]) -> bool:
	if not value is Dictionary or value.size() != fields.size():
		return false
	for key: Variant in value:
		if not key is String or not fields.has(key):
			return false
	return true
