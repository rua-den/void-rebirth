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
		return null
	var desired_distance := preferred_max if distance < preferred_min else preferred_min
	var destination := target_position + away * desired_distance
	destination = _bounded_destination(destination, arena_half_extents, leash_center, leash_radius)
	if destination.distance_to(actor_position) <= EPS:
		# No legal retreat point exists at this tick; deliberately skip it.
		return null
	var new_distance := destination.distance_to(target_position)
	if (distance < preferred_min and new_distance <= distance + EPS) or (distance > preferred_max and new_distance >= distance - EPS):
		return null
	return MoveIntent.toward_point(sequence, actor, destination, 0.0)

static func _bounded_destination(point: Vector2, extents: Vector2, center: Vector2, radius: float) -> Vector2:
	var bounded := Vector2(clampf(point.x, -extents.x, extents.x), clampf(point.y, -extents.y, extents.y))
	# Arena and leash are both hard constraints. Re-projecting onto each convex
	# set converges to their intersection even when the leash centre is outside
	# the arena (a single leash projection could leave the arena again).
	for i: int in 64:
		var offset := bounded - center
		if offset.length() > radius:
			bounded = center + offset.normalized() * radius
		bounded = Vector2(clampf(bounded.x, -extents.x, extents.x), clampf(bounded.y, -extents.y, extents.y))
	return bounded
