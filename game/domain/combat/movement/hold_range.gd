class_name HoldRange
extends RefCounted
## N12 pure planner. It returns a normal MoveIntent; the host remains the only
## position authority and validates/submits the returned payload.

const EPS := 0.0001

static func validate(preferred_min: float, preferred_max: float, arena_half_extents: Vector2,
		leash_center: Vector2, leash_radius: float) -> ValidationResult:
	var result := ValidationResult.new()
	if not is_finite(preferred_min) or not is_finite(preferred_max) or preferred_min < 0.0 or preferred_max < preferred_min:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "hold_range", "band", "Expected 0 <= min <= max.")
	if not arena_half_extents.is_finite() or arena_half_extents.x <= 0.0 or arena_half_extents.y <= 0.0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "hold_range", "arena_half_extents", "Arena extents must be positive.")
	if not leash_center.is_finite() or not is_finite(leash_radius) or leash_radius < 0.0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "hold_range", "leash", "Leash must be finite and nonnegative.")
	return result

static func plan(sequence: int, actor: ActorRef, actor_position: Vector2, target: ActorRef,
		target_position: Vector2, preferred_min: float, preferred_max: float,
		arena_half_extents: Vector2, leash_center: Vector2, leash_radius: float,
		move_speed: float) -> MoveIntent:
	if actor == null or target == null or actor.is_none() or target.is_none() or sequence < 0 or not actor_position.is_finite() or not target_position.is_finite():
		return null
	if not validate(preferred_min, preferred_max, arena_half_extents, leash_center, leash_radius).is_valid() or not is_finite(move_speed) or move_speed <= 0.0:
		return null
	var distance := actor_position.distance_to(target_position)
	if distance >= preferred_min - EPS and distance <= preferred_max + EPS:
		return null
	var away := target_position.direction_to(actor_position)
	if away.length_squared() <= EPS * EPS:
		away = Vector2.RIGHT # deterministic coincident-target axis
	var desired_distance := preferred_max if distance < preferred_min else preferred_min
	var destination := target_position + away * desired_distance
	destination = _bounded_destination(destination, actor_position, arena_half_extents, leash_center, leash_radius)
	if _improves(destination, actor_position, target_position, distance, preferred_min, preferred_max):
		return MoveIntent.toward_point(sequence, actor, destination, 0.0)
	# A radial retreat can be blocked by an arena edge while a perpendicular
	# retreat remains legal. Try +90 then -90 in a stable order.
	for perpendicular: Vector2 in [Vector2(-away.y, away.x), Vector2(away.y, -away.x)]:
		var candidate := _lateral_step(actor_position, perpendicular, move_speed,
			arena_half_extents, leash_center, leash_radius)
		if _improves(candidate, actor_position, target_position, distance, preferred_min, preferred_max):
			return MoveIntent.toward_point(sequence, actor, candidate, 0.0)
	return null

static func _improves(destination: Vector2, actor_position: Vector2, target_position: Vector2,
		distance: float, preferred_min: float, preferred_max: float) -> bool:
	if not destination.is_finite() or destination.distance_to(actor_position) <= EPS:
		return false
	var new_distance := destination.distance_to(target_position)
	return (distance < preferred_min and new_distance > distance + EPS) \
		or (distance > preferred_max and new_distance < distance - EPS)

static func _lateral_step(actor_position: Vector2, perpendicular: Vector2, move_speed: float,
		extents: Vector2, center: Vector2, radius: float) -> Vector2:
	var step := move_speed / float(CombatConstants.TICK_RATE)
	var candidate := actor_position + perpendicular * step
	# This is deliberately a one-tick fallback, not a radial destination.
	candidate = Vector2(clampf(candidate.x, -extents.x, extents.x), clampf(candidate.y, -extents.y, extents.y))
	var offset := candidate - center
	if offset.length() > radius:
		candidate = center + offset.limit_length(radius)
	if not candidate.is_finite() or absf(candidate.x) > extents.x + EPS or absf(candidate.y) > extents.y + EPS \
		or not _inside_leash(candidate, center, radius):
		return Vector2.INF
	return candidate

static func _bounded_destination(point: Vector2, actor_position: Vector2, extents: Vector2,
		center: Vector2, radius: float) -> Vector2:
	var desired := Vector2(clampf(point.x, -extents.x, extents.x), clampf(point.y, -extents.y, extents.y))
	var anchor := Vector2(clampf(center.x, -extents.x, extents.x), clampf(center.y, -extents.y, extents.y))
	# If the actor is already a legal anchor, it is preferable to the nearest
	# arena point and also handles a leash whose centre lies outside the arena.
	if actor_position.is_finite() and _inside_leash(actor_position, center, radius):
		anchor = actor_position
	if not _inside_leash(anchor, center, radius):
		return Vector2.INF # arena and leash are disjoint
	if _inside_leash(desired, center, radius):
		return desired
	# Find the first exit from the leash circle along anchor -> desired. Since
	# anchor is legal, the larger quadratic root is the boundary point on the
	# segment; tangent cases naturally resolve to t=0.
	var delta := desired - anchor
	var a := delta.dot(delta)
	if a <= EPS * EPS:
		return anchor
	var relative := anchor - center
	var b := 2.0 * relative.dot(delta)
	var c := relative.dot(relative) - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if not is_finite(discriminant) or discriminant < 0.0:
		return Vector2.INF
	var t := (-b + sqrt(maxf(0.0, discriminant))) / (2.0 * a)
	t = clampf(t, 0.0, 1.0)
	var result := anchor + delta * t
	if not result.is_finite() or absf(result.x) > extents.x + EPS or absf(result.y) > extents.y + EPS \
		or not _inside_leash(result, center, radius):
		return Vector2.INF
	return Vector2(clampf(result.x, -extents.x, extents.x), clampf(result.y, -extents.y, extents.y))

static func _inside_leash(point: Vector2, center: Vector2, radius: float) -> bool:
	if not point.is_finite() or not center.is_finite():
		return false
	var distance := point.distance_to(center)
	if radius == 0.0:
		return distance == 0.0
	var tolerance := minf(EPS, radius * 0.000001)
	return distance <= radius + tolerance
