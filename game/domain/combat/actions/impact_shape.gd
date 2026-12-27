class_name ImpactShape
extends RefCounted
## N1 detached area query. It describes geometry only; it never applies damage.
## Candidates are dictionaries with actor: ActorRef, position: Vector2, team and
## alive fields. Selection is deterministic and independent of scene order.

enum Kind { CIRCLE, CONE, LINE, RING, OUTSIDE_CIRCLE, OUTSIDE_RECT }

const MAX_OFFSETS: int = 8

var kind: Kind = Kind.CIRCLE
var center: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var radius: float = 0.0
var inner_radius: float = 0.0
var range_units: float = 0.0
var width: float = 0.0
var half_angle_radians: float = PI
## Optional repeats of the same shape at these offsets from `center`, in the facing frame
## (x along facing, y across it). Membership is the union, so overlapping repeats of one
## impact or pulse still hit a target once. Empty: one shape at `center`.
var offsets: PackedVector2Array = PackedVector2Array()

static func circle(p_center: Vector2, p_radius: float) -> ImpactShape:
	if not p_center.is_finite() or not is_finite(p_radius) or p_radius <= 0.0:
		return null
	var result := ImpactShape.new()
	result.kind = Kind.CIRCLE
	result.center = p_center
	result.radius = p_radius
	return result

static func outside_circle(p_center: Vector2, p_radius: float) -> ImpactShape:
	var result := circle(p_center, p_radius)
	if result != null:
		result.kind = Kind.OUTSIDE_CIRCLE
	return result


static func outside_rect(half_extents: Vector2) -> ImpactShape:
	var result := ImpactShape.new()
	result.kind = Kind.OUTSIDE_RECT
	result.range_units = half_extents.x
	result.width = half_extents.y
	return result if result.is_valid() else null


func rect_half_extents() -> Vector2:
	return Vector2(range_units, width)


static func cone(p_center: Vector2, p_facing: Vector2, p_range: float, p_angle_degrees: float) -> ImpactShape:
	if not p_center.is_finite() or not p_facing.is_finite() or p_facing.length_squared() <= CombatConstants.EPS * CombatConstants.EPS \
		or not is_finite(p_range) or p_range <= 0.0 or not is_finite(p_angle_degrees) or p_angle_degrees <= 0.0 or p_angle_degrees > 360.0:
		return null
	var result := ImpactShape.new()
	result.kind = Kind.CONE
	result.center = p_center
	result.facing = ActorFacing.normalized_or(p_facing)
	result.range_units = p_range
	result.half_angle_radians = deg_to_rad(p_angle_degrees * 0.5)
	return result

static func line(p_origin: Vector2, p_facing: Vector2, p_length: float, p_width: float) -> ImpactShape:
	if not p_origin.is_finite() or not p_facing.is_finite() or p_facing.length_squared() <= CombatConstants.EPS * CombatConstants.EPS \
		or not is_finite(p_length) or p_length <= 0.0 or not is_finite(p_width) or p_width <= 0.0:
		return null
	var result := ImpactShape.new()
	result.kind = Kind.LINE
	result.center = p_origin
	result.facing = ActorFacing.normalized_or(p_facing)
	result.range_units = p_length
	result.width = p_width
	return result

static func ring(p_center: Vector2, p_inner_radius: float, p_outer_radius: float) -> ImpactShape:
	if not p_center.is_finite() or not is_finite(p_inner_radius) or not is_finite(p_outer_radius) \
		or p_inner_radius < 0.0 or p_outer_radius <= p_inner_radius:
		return null
	var result := ImpactShape.new()
	result.kind = Kind.RING
	result.center = p_center
	result.inner_radius = p_inner_radius
	result.radius = p_outer_radius
	return result

## Detached copy repeated at `p_offsets`; null for an invalid list.
func repeated(p_offsets: PackedVector2Array) -> ImpactShape:
	var result := duplicate_shape()
	result.offsets = p_offsets.duplicate()
	return result if result.is_valid() else null

func duplicate_shape() -> ImpactShape:
	var result := ImpactShape.new()
	result.kind = kind
	result.center = center
	result.facing = facing
	result.radius = radius
	result.inner_radius = inner_radius
	result.range_units = range_units
	result.width = width
	result.half_angle_radians = half_angle_radians
	result.offsets = offsets.duplicate()
	return result

func is_valid() -> bool:
	if not center.is_finite() or not facing.is_finite() or offsets.size() > MAX_OFFSETS:
		return false
	for offset: Vector2 in offsets:
		if not offset.is_finite():
			return false
	match kind:
		Kind.CIRCLE, Kind.OUTSIDE_CIRCLE:
			return is_finite(radius) and radius > 0.0
		Kind.RING:
			return is_finite(inner_radius) and is_finite(radius) and inner_radius >= 0.0 and radius > inner_radius
		Kind.CONE:
			return facing.length_squared() > CombatConstants.EPS * CombatConstants.EPS and is_finite(range_units) and range_units > 0.0 \
				and is_finite(half_angle_radians) and half_angle_radians > 0.0 and half_angle_radians <= PI
		Kind.OUTSIDE_RECT:
			return is_finite(width) and width > 0.0 and is_finite(range_units) and range_units > 0.0
		Kind.LINE:
			return facing.length_squared() > CombatConstants.EPS * CombatConstants.EPS and is_finite(range_units) and range_units > 0.0 \
				and is_finite(width) and width > 0.0
	return false

func contains(position: Vector2) -> bool:
	if not is_valid() or not position.is_finite():
		return false
	if offsets.is_empty():
		return _contains_from(position, center)
	for offset: Vector2 in offsets:
		if _contains_from(position, center + offset.rotated(facing.angle())):
			return true
	return false

func _contains_from(position: Vector2, origin: Vector2) -> bool:
	var offset := position - origin
	var distance := offset.length()
	match kind:
		Kind.CIRCLE:
			return distance <= radius + CombatConstants.EPS
		Kind.OUTSIDE_CIRCLE:
			return distance > radius + CombatConstants.EPS
		Kind.RING:
			return distance + CombatConstants.EPS >= inner_radius and distance <= radius + CombatConstants.EPS
		Kind.CONE:
			if distance > range_units + CombatConstants.EPS or distance <= CombatConstants.EPS:
				return false
			return absf(facing.angle_to(offset)) <= half_angle_radians + CombatConstants.EPS
		Kind.OUTSIDE_RECT:
			return absf(offset.x) > range_units or absf(offset.y) > width
		Kind.LINE:
			var along := offset.dot(facing)
			var across := absf(offset.cross(facing))
			return along >= -CombatConstants.EPS and along <= range_units + CombatConstants.EPS \
				and across <= width * 0.5 + CombatConstants.EPS
	return false

func select_targets(candidates: Array, source_team: int, max_targets: int, generation: int = -1) -> Array[ActorRef]:
	var ranked: Array[Dictionary] = []
	var seen: Dictionary = {}
	for candidate: Variant in candidates:
		if not candidate is Dictionary:
			continue
		var row: Dictionary = candidate
		var actor: ActorRef = row.get("actor")
		var position: Vector2 = row.get("position", Vector2.INF)
		if actor == null or actor.is_none() or not position.is_finite() or not bool(row.get("alive", false)):
			continue
		if generation >= 0 and actor.generation != generation:
			continue
		if seen.has(actor.actor_id):
			continue
		if int(row.get("team", source_team)) == source_team or not contains(position):
			continue
		seen[actor.actor_id] = true
		var distance_squared := center.distance_squared_to(position)
		ranked.append({"actor": actor, "distance_squared": distance_squared})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["distance_squared"] == b["distance_squared"]:
			return a["actor"].actor_id < b["actor"].actor_id
		return a["distance_squared"] < b["distance_squared"]
	)
	var result: Array[ActorRef] = []
	if max_targets <= 0:
		return result
	for row: Dictionary in ranked:
		result.append(row["actor"].duplicate_ref())
		if result.size() >= max_targets:
			break
	return result
