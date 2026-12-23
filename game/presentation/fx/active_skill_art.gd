extends RefCounted
## Registered layout for five W2 active families; these values are not combat timings.
## Only already-projected, typed local-player rows may select a raster cue.

enum Phase { RELEASE, FLIGHT, CONTACT }

const ART_DIR := "res://assets/vfx/w2_active/"
const DAGGER_R02_PATH := ART_DIR + "dagger_r02.png"
const DAGGER_R02_SIZE := Vector2(384.0, 128.0)
const CELL_SIZE := Vector2(128.0, 128.0)
# Input rows: source x, local pivot, uniform scale, presentation frame milliseconds.
const FAMILIES: Dictionary = {
	&"sword": {
		"id": &"w1_sword_active", "max_index": 0,
		Phase.CONTACT: [0, Vector2(112, 64), 0.64, [45, 95, 100]],
	},
	&"wand": {
		"id": &"w1_wand_active", "max_index": 0,
		Phase.CONTACT: [768, Vector2(64, 64), 0.45, [60, 120, 140]],
		Phase.FLIGHT: [384, Vector2(112, 64), 0.27, [50, 60, 50]],
		Phase.RELEASE: [0, Vector2(64, 64), 0.45, [45, 95, 100]],
	},
	&"slingshot": {
		"id": &"w2_slingshot_active", "max_index": 2,
		Phase.CONTACT: [768, Vector2(64, 64), 0.34, [40, 80, 80]],
		Phase.FLIGHT: [384, Vector2(112, 64), 0.27, [50, 60, 50]],
		Phase.RELEASE: [0, Vector2(64, 64), 0.45, [45, 95, 100]],
	},
	&"gloves": {
		"id": &"w2_gloves_active", "max_index": 0,
		Phase.CONTACT: [0, Vector2(64, 64), 0.34, [40, 80, 80]],
	},
	&"dagger": {
		"id": &"w2_dagger_active", "max_index": 2,
		Phase.CONTACT: [0, Vector2(64, 64), 0.26, [40, 80, 80]],
	},
}

class Cue extends RefCounted:
	var key: StringName
	var atlas: Texture2D
	var start_x: int
	var pivot: Vector2
	var scale: float
	var durations: Array
	var duration: float

	func frame_region(seconds: float) -> Rect2:
		var elapsed := maxf(0.0, seconds) * 1000.0
		for frame: int in durations.size() - 1:
			if elapsed < float(durations[frame]):
				return Rect2(Vector2(start_x + frame * CELL_SIZE.x, 0.0), CELL_SIZE)
			elapsed -= float(durations[frame])
		return Rect2(Vector2(start_x + (durations.size() - 1) * CELL_SIZE.x, 0.0), CELL_SIZE)


var _cache: Dictionary = {}


## True for the local player's own typed active-skill start in a registered family.
static func is_active_start(row: Dictionary, player_id: int) -> bool:
	if player_id < 0 or int(row.get("actor_id", -1)) != player_id or not bool(row.get("typed", false)):
		return false
	var family: Variant = row.get("origin_family_id", &"")
	if not (family is StringName or family is String):
		return false
	var profile: Dictionary = FAMILIES.get(StringName(family), {})
	return not profile.is_empty() and row.get("action_def_id") == profile["id"]


func cue_for(row: Dictionary, phase: Phase, player_id: int) -> Cue:
	if player_id < 0 or int(row.get("actor_id", -1)) != player_id or not bool(row.get("typed", false)):
		return null
	var raw_family: Variant = row.get("origin_family_id", &"")
	if not (raw_family is StringName or raw_family is String):
		return null
	var family := StringName(raw_family)
	var profile: Dictionary = FAMILIES.get(family, {})
	if not profile.has(phase) or row.get("action_def_id") != profile["id"]:
		return null
	if int(row.get("action_instance_id", 0)) <= 0:
		return null
	var idx: Variant = row.get("impact_index", -1 if int(profile["max_index"]) > 0 else 0)
	if not idx is int or idx < 0 or idx > int(profile["max_index"]):
		return null
	if phase == Phase.CONTACT:
		if row.get("type") != SimEvent.ATTACK_HIT or int(row.get("applied_damage", 0)) <= 0 or bool(row.get("mastery_secondary", false)):
			return null
	elif row.get("type") != SimEvent.PROJECTILE_RELEASED:
		return null
	var expected_delivery := ActionDef.PROJECTILE if profile.has(Phase.FLIGHT) else ActionDef.MELEE
	if row.get("delivery_kind") != expected_delivery:
		return null
	var label: StringName = [&"release", &"flight", &"contact"][phase]
	var key := StringName("%s_%s" % [family, label])
	if _cache.has(key):
		return _cache[key]
	var atlas: Texture2D
	# R02 changes only the opening Dagger contact image; keep the same
	# registered layout and let the sealed R01 handle missing/invalid imports.
	if family == &"dagger":
		atlas = _load_atlas(DAGGER_R02_PATH)
		if atlas != null and atlas.get_size() != DAGGER_R02_SIZE:
			atlas = null
	if atlas == null:
		atlas = _load_atlas(ART_DIR + String(family) + ".png")
	if atlas == null:
		_cache[key] = null
		return null
	var spec: Array = profile[phase]
	var cue := Cue.new()
	cue.key = key
	cue.atlas = atlas
	cue.start_x = int(spec[0])
	cue.pivot = spec[1]
	cue.scale = float(spec[2])
	cue.durations = spec[3]
	for millis: int in cue.durations:
		cue.duration += float(millis) / 1000.0
	_cache[key] = cue
	return cue


func _load_atlas(path: String) -> Texture2D:
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	return ResourceLoader.load(path, "Texture2D") as Texture2D
