extends RefCounted
## Registered weapon active layouts; these values are not combat timings.
## Only already-projected, typed local-player rows may select a raster cue.

enum Phase { RELEASE, FLIGHT, CONTACT }

const Batch := preload("res://game/presentation/enemies/rig/enemy_shape_batch.gd")
const ART_DIR := "res://assets/vfx/w2_active/"
const DAGGER_R02_PATH := ART_DIR + "dagger_r02.png"
const DAGGER_R02_SIZE := Vector2(384.0, 128.0)
const CELL_SIZE := Vector2(128.0, 128.0)
# Input rows: source x, local pivot, uniform scale, presentation frame milliseconds.
var weapon_tier := 2
const FAMILIES: Dictionary = {
	&"saber": {"id": &"w9_saber_active", "max_index": 0, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"sweep"},
	&"hammer": {"id": &"w9_hammer_active", "max_index": 0, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"ground_hit"},
	&"knuckle_dusters": {"id": &"w9_knuckle_dusters_active", "max_index": 0, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"shock"},
	&"bow": {"id": &"w9_bow_active", "max_index": 0, Phase.FLIGHT: &"flight", Phase.CONTACT: &"contact"},
	&"spellbook": {"id": &"w9_spellbook_active", "max_index": 8, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"sigil"},
	&"rod": {"id": &"w9_rod_active", "max_index": 3, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"link"},
	&"curved_sword": {"id": &"w9_curved_sword_active", "max_index": 0, "delivery": ActionDef.INSTANT, Phase.CONTACT: &"sweep"},
	&"dual_blades": {"id": &"w9_dual_blades_active", "max_index": 5, Phase.CONTACT: &"contact"},
	&"crossbow": {"id": &"w9_crossbow_active", "max_index": 2, Phase.FLIGHT: &"flight", Phase.CONTACT: &"contact"},
	&"claws": {"id": &"w9_claws_active", "max_index": 0, Phase.CONTACT: &"contact"},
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
		# V101-D76: every landed impact of an area strike shows this contact.
		"area_contact": true,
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


## V101 W3-12: ground outlines of the local player's class area actions, built only from
## the `area_shape` of the published start row and timed by simulation ticks, so it freezes
## with the simulation. A following area (V101-D79) is drawn on the displayed caster and
## turned by the hits it lands. Deliberately unlike an enemy warning: one thin light edge,
## no dark double outline and no teeth. A fixed small budget; the oldest cue gives way.
class AreaCue extends RefCounted:
	var actor_id: int = -1
	var sequence: int = 0
	var shape: Dictionary = {}
	## V101-D79: `shape` is this cue's own copy, moved with the caster.
	var follows: bool = false
	var color: Color = Color.WHITE
	var start_tick: int = 0
	## The first strike; later strikes of the same action arrive as `pulse_tick`.
	var impact_tick: int = 0
	var end_tick: int = 0
	var pulse_tick: int = -1

	## 1 on the tick of a strike, fading to 0.
	func flash(now: float) -> float:
		var out := 0.0
		for tick: int in [impact_tick, pulse_tick]:
			if tick >= 0 and now >= tick:
				out = maxf(out, 1.0 - (now - tick) / AreaCues.FLASH_TICKS)
		return out

	## World-space centres: repeats sit in the facing frame, as ImpactShape reads them.
	func centres() -> PackedVector2Array:
		var offsets: PackedVector2Array = shape["offsets"]
		var out := PackedVector2Array()
		var angle: float = (shape["facing"] as Vector2).angle()
		for i: int in maxi(1, offsets.size()):
			out.append(shape["center"] + (Vector2.ZERO if offsets.is_empty() else offsets[i].rotated(angle)))
		return out

	## Boundary loops around one centre, +X along the facing.
	func outlines() -> Array[PackedVector2Array]:
		var loops: Array[PackedVector2Array] = []
		var reach: float = shape["range_units"]
		var radius: float = shape["radius"]
		match int(shape["kind"]):
			ImpactShape.Kind.CIRCLE:
				loops.append(_arc(radius, -PI, PI))
			ImpactShape.Kind.RING:
				loops.append(_arc(radius, -PI, PI))
				loops.append(_arc(shape["inner_radius"], -PI, PI))
			ImpactShape.Kind.CONE:
				var half: float = shape["half_angle_radians"]
				if half >= PI - 0.001:
					loops.append(_arc(reach, -PI, PI))
				else:
					var loop := PackedVector2Array([Vector2.ZERO])
					loop.append_array(_arc(reach, -half, half))
					loops.append(loop)
			ImpactShape.Kind.LINE:
				var half_width: float = float(shape["width"]) * 0.5
				loops.append(PackedVector2Array([Vector2(0, -half_width), Vector2(reach, -half_width),
					Vector2(reach, half_width), Vector2(0, half_width)]))
		return loops

	## Both ends included; a full circle therefore closes on itself.
	static func _arc(radius: float, from: float, to: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		var steps: int = maxi(8, int(ceil(AreaCues.ARC_STEPS * (to - from) / TAU)))
		for i: int in steps + 1:
			out.append(Vector2.from_angle(lerpf(from, to, float(i) / float(steps))) * radius)
		return out


class AreaCues extends Node2D:
	const CAP: int = 4
	const FLASH_TICKS: float = 9.0
	const ARC_STEPS: int = 48

	var reduced: bool = false
	var _cues: Array[AreaCue] = []
	var _now: float = 0.0

	func _init() -> void:
		name = "PlayerAreaCues"
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## A row without an area shape (a weapon active, a self-cast) adds nothing.
	func add(row: Dictionary, color: Color) -> void:
		if not row.get("area_shape") is Dictionary:
			return
		if _cues.size() >= CAP:
			_cues.pop_front()
		var cue := AreaCue.new()
		cue.actor_id = int(row["actor_id"])
		cue.sequence = int(row.get("action_instance_id", 0))
		cue.shape = row["area_shape"]
		cue.follows = bool(row.get("area_follows_caster", false))
		if cue.follows:
			cue.shape = cue.shape.duplicate()
		cue.color = color
		cue.start_tick = int(row.get("start_tick", 0))
		cue.impact_tick = int(row.get("area_impact_tick", cue.start_tick))
		cue.end_tick = maxi(int(row.get("end_tick", 0)), cue.impact_tick + int(FLASH_TICKS))
		_cues.append(cue)
		_now = maxf(_now, float(cue.start_tick))
		queue_redraw()

	## `facing` is the aim of the landed hit; only a following cone or line turns to it.
	func pulse(actor_id: int, sequence: int, tick: int, facing: Vector2 = Vector2.ZERO) -> void:
		for cue: AreaCue in _cues:
			if cue.actor_id == actor_id and cue.sequence == sequence and tick > cue.impact_tick:
				if (cue.follows and facing != Vector2.ZERO
						and cue.shape["kind"] in [ImpactShape.Kind.CONE, ImpactShape.Kind.LINE]):
					cue.shape["facing"] = facing
				cue.pulse_tick = tick
				queue_redraw()

	## V101-D79: the displayed position of the caster, for its following cues.
	func follow(actor_id: int, at: Vector2) -> void:
		for cue: AreaCue in _cues:
			if cue.follows and cue.actor_id == actor_id and cue.shape["center"] != at:
				cue.shape["center"] = at
				queue_redraw()

	## A cancelled action owes no further strike (V101-D55).
	func cancel(actor_id: int, sequence: int) -> void:
		for i: int in range(_cues.size() - 1, -1, -1):
			if _cues[i].actor_id == actor_id and _cues[i].sequence == sequence:
				_cues.remove_at(i)
				queue_redraw()

	func clear() -> void:
		_cues.clear()
		_now = 0.0
		queue_redraw()

	func sample(now: float) -> void:
		if _cues.is_empty() or is_equal_approx(now, _now):
			_now = now
			return
		_now = now
		for i: int in range(_cues.size() - 1, -1, -1):
			if now >= _cues[i].end_tick:
				_cues.remove_at(i)
		queue_redraw()

	func active() -> Array[AreaCue]:
		return _cues.duplicate()

	func _draw() -> void:
		for cue: AreaCue in _cues:
			var angle: float = (cue.shape["facing"] as Vector2).angle()
			for centre: Vector2 in cue.centres():
				draw_set_transform(centre, angle)
				_paint(cue)
		draw_set_transform(Vector2.ZERO)

	func _paint(cue: AreaCue) -> void:
		var loops := cue.outlines()
		if loops.is_empty():
			return
		var grow: float = clampf((_now - cue.start_tick) / maxf(1.0, cue.impact_tick - cue.start_tick), 0.0, 1.0)
		var flash: float = cue.flash(_now)
		# Full until the first strike, then it recedes through the recovery.
		var fade: float = 1.0
		if _now > cue.impact_tick:
			fade = 1.0 - 0.75 * clampf((_now - cue.impact_tick) / maxf(1.0, cue.end_tick - cue.impact_tick), 0.0, 1.0)
		fade = maxf(fade, flash)
		var lit: float = flash * (FxBurst.light(reduced))
		# The floor itself never flashes: strikes may follow each other ten times a second.
		_fill(cue, loops, 1.0, Color(cue.color, 0.10 * fade))
		if grow < 1.0:
			_fill(cue, loops, grow, Color(cue.color, 0.16))
		var edge: Color = cue.color.lerp(VoidTokens.INK, 0.6)
		for loop: PackedVector2Array in loops:
			# The arcs repeat their first point, which the stroke's cleanup drops when closed.
			Batch.stroke(self, loop, true, 5.0 + 2.0 * lit, Color(VoidTokens.OUTLINE, 0.45 * fade))
			Batch.stroke(self, loop, true, 2.2 + 2.0 * lit, Color(edge, 0.9 * fade))

	## The sweep grows from the origin; a ring travels from its hole outward.
	func _fill(cue: AreaCue, loops: Array[PackedVector2Array], grow: float, color: Color) -> void:
		var outer: PackedVector2Array = loops[0]
		match int(cue.shape["kind"]):
			ImpactShape.Kind.LINE:
				Batch.quad(self, outer[0], outer[1] * Vector2(grow, 1.0), outer[2] * Vector2(grow, 1.0), outer[3], color)
			ImpactShape.Kind.RING:
				var inner: PackedVector2Array = loops[1]
				var hole: float = float(cue.shape["inner_radius"]) / float(cue.shape["radius"])
				var scale_to: float = lerpf(hole, 1.0, grow)
				for i: int in outer.size() - 1:
					Batch.quad(self, inner[i], outer[i] * scale_to, outer[i + 1] * scale_to, inner[i + 1], color)
			_:
				for i: int in outer.size() - 1:
					if outer[i] != Vector2.ZERO:
						Batch.triangle(self, Vector2.ZERO, outer[i] * grow, outer[i + 1] * grow, color)


var _cache: Dictionary = {}
static var _active_ids: Array[StringName] = []


## True for the local player's own typed active-skill start: any class active (by the
## published category, never by skill id), else the weapon active of a registered family.
static func is_active_start(row: Dictionary, player_id: int) -> bool:
	if player_id < 0 or int(row.get("actor_id", -1)) != player_id or not bool(row.get("typed", false)):
		return false
	if row.get("action_category", &"") == ActionDef.CLASS_ACTIVE:
		return true
	var family: Variant = row.get("origin_family_id", &"")
	if not (family is StringName or family is String):
		return false
	var profile: Dictionary = FAMILIES.get(StringName(family), {})
	return not profile.is_empty() and row.get("action_def_id") == profile["id"]


## The weapon actives with registered art.
static func active_ids() -> Array[StringName]:
	if _active_ids.is_empty():
		for profile: Dictionary in FAMILIES.values():
			_active_ids.append(profile["id"])
	return _active_ids


func cue_for(row: Dictionary, phase: Phase, player_id: int) -> Cue:
	if player_id < 0 or int(row.get("actor_id", -1)) != player_id or not bool(row.get("typed", false)):
		return null
	var raw_family: Variant = row.get("origin_family_id", &"")
	if not (raw_family is StringName or raw_family is String):
		return null
	var family := StringName(raw_family)
	var profile: Dictionary = FAMILIES.get(family, {})
	# By delivery, never by skill id: an INSTANT strike of this family is a class area.
	var area: bool = (phase == Phase.CONTACT and profile.get("area_contact", false)
		and row.get("delivery_kind") == ActionDef.INSTANT)
	if not profile.has(phase) or (not area and row.get("action_def_id") != profile["id"]):
		return null
	if int(row.get("action_instance_id", 0)) <= 0:
		return null
	var idx: Variant = row.get("impact_index", -1 if int(profile["max_index"]) > 0 else 0)
	if not idx is int or idx < 0 or idx > (ActionDef.MAX_IMPACTS - 1 if area else int(profile["max_index"])):
		return null
	if phase == Phase.CONTACT:
		if row.get("type") != SimEvent.ATTACK_HIT or int(row.get("applied_damage", 0)) <= 0 or bool(row.get("mastery_secondary", false)):
			return null
	elif row.get("type") != SimEvent.PROJECTILE_RELEASED:
		return null
	var expected_delivery := ActionDef.PROJECTILE if profile.has(Phase.FLIGHT) else ActionDef.MELEE
	if not area and row.get("delivery_kind") != profile.get("delivery", expected_delivery):
		return null
	var label: StringName = [&"release", &"flight", &"contact"][phase]
	var key := StringName("%s_%s" % [family, label])
	var tiered := V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family)
	if tiered:
		key = StringName("%s_%d" % [key, weapon_tier])
	if _cache.has(key):
		return _cache[key]
	var atlas: Texture2D
	# R02 changes only the opening Dagger contact image; keep the same
	# registered layout and let the sealed R01 handle missing/invalid imports.
	if tiered:
		atlas = V101TierArt.effect_texture(family, weapon_tier)
		if atlas == null:
			return null
	elif family == &"dagger":
		atlas = _load_atlas(DAGGER_R02_PATH)
		if atlas != null and atlas.get_size() != DAGGER_R02_SIZE:
			atlas = null
	if atlas == null:
		atlas = _load_atlas(ART_DIR + String(family) + ".png")
	if atlas == null:
		_cache[key] = null
		return null
	var spec: Array = V101TierArt.effect(family, weapon_tier)["cues"][profile[phase]] if tiered else profile[phase]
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
