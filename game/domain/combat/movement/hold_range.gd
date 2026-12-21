class_name HoldRange
extends RefCounted
## N12 pure planner. It returns a normal MoveIntent; the host remains the only
## position authority and validates/submits the returned payload.

const EPS := 0.0001
## Real movement smaller than this is not an improvement (float32 noise floor).
const STEP_EPS := 0.000001
## MovementRules treats a destination within CombatConstants.EPS as "arrived", so a
## command needs a destination farther than that to produce any tick of movement.
## When one tick (speed / TICK_RATE) is shorter than that threshold, the command is a
## separate, longer point on the same ray while the actual one-tick move stays short.
const MIN_COMMAND := CombatConstants.EPS * 1.05
const COMMAND_REACH := CombatConstants.EPS * 2.0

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
	var destination := _bounded_destination(target_position + away * desired_distance,
		actor_position, arena_half_extents, leash_center, leash_radius)
	if _improves(destination, actor_position, target_position, distance, preferred_min, preferred_max) \
		and _legal_destination(destination, actor_position, arena_half_extents, leash_center, leash_radius) \
		and _improves_actual(_actual_position(actor_position, destination, move_speed),
			actor_position, target_position, distance, preferred_min, preferred_max):
		return MoveIntent.toward_point(sequence, actor, destination, 0.0)
	destination = _best_legal_step(actor_position, target_position, distance, preferred_min,
		preferred_max, move_speed, arena_half_extents, leash_center, leash_radius)
	if destination.is_finite():
		return MoveIntent.toward_point(sequence, actor, destination, 0.0)
	return null

static func _improves(destination: Vector2, actor_position: Vector2, target_position: Vector2,
		distance: float, preferred_min: float, preferred_max: float) -> bool:
	if not destination.is_finite() or destination.distance_to(actor_position) <= CombatConstants.EPS:
		return false
	var new_distance := destination.distance_to(target_position)
	return (distance < preferred_min and new_distance > distance) \
		or (distance > preferred_max and new_distance < distance)

## True when the real one-tick position (not the command destination) moves in the
## correct direction. Distinct from `_improves`, which judges a command destination.
static func _improves_actual(actual: Vector2, actor_position: Vector2, target_position: Vector2,
		distance: float, preferred_min: float, preferred_max: float) -> bool:
	if not actual.is_finite() or actual.distance_to(actor_position) <= STEP_EPS:
		return false
	var new_distance := actual.distance_to(target_position)
	return (distance < preferred_min and new_distance > distance + STEP_EPS) \
		or (distance > preferred_max and new_distance < distance - STEP_EPS)

static func _actual_position(actor_position: Vector2, command: Vector2, move_speed: float) -> Vector2:
	return MovementRules.step_toward(actor_position, command, move_speed, 0.0)

static func _tie_tolerance(step: float) -> float:
	return minf(CombatConstants.EPS, step * 0.1)

static func _best_legal_step(actor_position: Vector2, target_position: Vector2, distance: float,
		preferred_min: float, preferred_max: float, move_speed: float, extents: Vector2,
		center: Vector2, radius: float) -> Vector2:
	var step := move_speed / float(CombatConstants.TICK_RATE)
	var candidates: Array[Vector2] = [actor_position]
	var toward := target_position - actor_position
	if toward.length_squared() > EPS * EPS:
		toward = toward.normalized()
		candidates.append(actor_position + toward * step)
		candidates.append(actor_position - toward * step)
	# The feasible set is box ∩ leash disk ∩ one-tick speed disk. Its extrema
	# occur at circle/edge intersections or at a circle point facing the target.
	for boundary: Dictionary in [
		{"center": actor_position, "radius": step}, {"center": center, "radius": radius}]:
		var circle_center: Vector2 = boundary["center"]
		var circle_radius: float = boundary["radius"]
		if circle_radius > EPS:
			var circle_toward := target_position - circle_center
			if circle_toward.length_squared() <= EPS * EPS:
				circle_toward = Vector2.RIGHT
			for direction: Vector2 in [circle_toward, -circle_toward, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				candidates.append(circle_center + direction.normalized() * circle_radius)
			for x: float in [-extents.x, extents.x]:
				for point: Vector2 in _circle_line_intersections(circle_center, circle_radius, Vector2(x, 0), Vector2.DOWN):
					candidates.append(point)
			for y: float in [-extents.y, extents.y]:
				for point: Vector2 in _circle_line_intersections(circle_center, circle_radius, Vector2(0, y), Vector2.RIGHT):
					candidates.append(point)
	# Include narrow arcs of each target-band circle against every feasible boundary.
	for band_radius: float in [preferred_min, preferred_max]:
		if band_radius > EPS:
			var band_toward := actor_position - target_position
			if band_toward.length_squared() <= EPS * EPS:
				band_toward = Vector2.RIGHT
			candidates.append(target_position + band_toward.normalized() * band_radius)
			candidates.append(target_position - band_toward.normalized() * band_radius)
			for point: Vector2 in _circle_intersections(actor_position, minf(step, 2.0 * CombatConstants.EPS), target_position, band_radius):
				candidates.append(point)
			for point: Vector2 in _circle_intersections(actor_position, step, target_position, band_radius):
				candidates.append(point)
			for point: Vector2 in _circle_intersections(center, radius, target_position, band_radius):
				candidates.append(point)
			for x: float in [-extents.x, extents.x]:
				for point: Vector2 in _circle_line_intersections(target_position, band_radius, Vector2(x, 0), Vector2.DOWN):
					candidates.append(point)
			for y: float in [-extents.y, extents.y]:
				for point: Vector2 in _circle_line_intersections(target_position, band_radius, Vector2(0, y), Vector2.RIGHT):
					candidates.append(point)
	for corner: Vector2 in [Vector2(-extents.x, -extents.y), Vector2(-extents.x, extents.y),
		Vector2(extents.x, -extents.y), Vector2(extents.x, extents.y)]:
		candidates.append(corner)
	var circle_points := _circle_intersections(actor_position, step, center, radius)
	for point: Vector2 in circle_points:
		candidates.append(point)
	var best := Vector2.INF
	var best_distance := -INF if distance < preferred_min else INF
	var tie := _tie_tolerance(step)
	for candidate: Vector2 in candidates:
		var command := _command_for(candidate, actor_position, extents, center, radius, step)
		if not command.is_finite():
			continue
		var actual := _actual_position(actor_position, command, move_speed)
		if not _improves_actual(actual, actor_position, target_position, distance, preferred_min, preferred_max):
			continue
		var candidate_distance := actual.distance_to(target_position)
		if (distance < preferred_min and candidate_distance > best_distance + tie) \
			or (distance > preferred_max and candidate_distance < best_distance - tie):
			best = command
			best_distance = candidate_distance
	# Select the strongest legal segment first, then clip it at the first band
	# crossing. Choosing the crossing as a candidate would let the farther
	# endpoint win and recreate the wall overshoot this primitive forbids.
	if best.is_finite():
		var crossing := _band_crossing(actor_position, best, target_position, distance,
			preferred_min, preferred_max)
		var crossing_command := _command_for(crossing, actor_position, extents, center, radius, step)
		if crossing_command.is_finite():
			var actual_crossing := _actual_position(actor_position, crossing_command, move_speed)
			var crossing_distance := actual_crossing.distance_to(target_position)
			if _improves_actual(actual_crossing, actor_position, target_position, distance,
				preferred_min, preferred_max) and crossing_distance >= preferred_min - EPS \
				and crossing_distance <= preferred_max + EPS:
				return crossing_command
	var executable := _best_executable_band_candidate(candidates, actor_position, target_position,
		preferred_min, preferred_max, extents, center, radius, step, distance)
	if executable.is_finite():
		return executable
	return best

static func _best_executable_band_candidate(candidates: Array[Vector2], actor_position: Vector2,
		target_position: Vector2, preferred_min: float, preferred_max: float, extents: Vector2,
		center: Vector2, radius: float, step: float, distance: float) -> Vector2:
	var best := Vector2.INF
	var best_travel := INF
	var best_distance := -INF if distance < preferred_min else INF
	var tie := _tie_tolerance(step)
	for source: Vector2 in candidates:
		var candidate := _command_for(source, actor_position, extents, center, radius, step)
		if not candidate.is_finite():
			continue
		var actual := _actual_position(actor_position, candidate, step * float(CombatConstants.TICK_RATE))
		var actual_distance := actual.distance_to(target_position)
		if actual == actor_position or actual_distance < preferred_min - EPS or actual_distance > preferred_max + EPS:
			continue
		var travel := actual.distance_to(actor_position)
		if travel < best_travel - tie:
			best = candidate
			best_travel = travel
			best_distance = actual_distance
			continue
		if travel > best_travel + tie:
			continue
		var stronger := (distance < preferred_min and actual_distance > best_distance + tie) \
			or (distance > preferred_max and actual_distance < best_distance - tie)
		var tie_break := is_finite(best_distance) and absf(actual_distance - best_distance) <= tie \
			and (not best.is_finite() or candidate.y > best.y + EPS)
		if stronger or tie_break:
			best = candidate
			best_distance = actual_distance
	return best

static func _band_crossing(start: Vector2, end: Vector2, target: Vector2, distance: float,
		preferred_min: float, preferred_max: float) -> Vector2:
	var threshold := preferred_min if distance < preferred_min else preferred_max
	var segment := end - start
	var a := segment.dot(segment)
	if a <= EPS * EPS:
		return Vector2.INF
	var relative := start - target
	var b := 2.0 * relative.dot(segment)
	var c := relative.dot(relative) - threshold * threshold
	var discriminant := b * b - 4.0 * a * c
	if not is_finite(discriminant) or discriminant < -EPS:
		return Vector2.INF
	var roots: Array[float] = [(-b - sqrt(maxf(0.0, discriminant))) / (2.0 * a),
		(-b + sqrt(maxf(0.0, discriminant))) / (2.0 * a)]
	var best_t := INF
	for t: float in roots:
		if t >= -EPS and t <= 1.0 + EPS and t < best_t:
			best_t = t
	if not is_finite(best_t):
		return Vector2.INF
	return start + segment * clampf(best_t, 0.0, 1.0)

## Command destination validity only: finite, inside arena and leash, and far enough
## from the actor that MovementRules will move (distance > its stop threshold). It says
## nothing about where the actor actually lands; use `_actual_position` for that.
static func _legal_destination(point: Vector2, actor_position: Vector2, extents: Vector2,
		center: Vector2, radius: float) -> bool:
	return point.is_finite() and point.distance_to(actor_position) > CombatConstants.EPS \
		and absf(point.x) <= extents.x + EPS and absf(point.y) <= extents.y + EPS \
		and _inside_leash(point, center, radius)

## Maps a one-tick candidate to the legal command that produces it. Normally the
## candidate itself. When a tick is shorter than the stop threshold the candidate is
## not a usable command, so the command is extended along the same ray (clipped to
## the arena and leash) and the executor still moves only one short tick.
static func _command_for(candidate: Vector2, actor_position: Vector2, extents: Vector2,
		center: Vector2, radius: float, step: float) -> Vector2:
	if not candidate.is_finite():
		return Vector2.INF
	var offset := candidate - actor_position
	var travel := offset.length()
	if travel > step + EPS:
		return Vector2.INF
	var command := candidate
	if travel <= CombatConstants.EPS:
		if step > MIN_COMMAND or travel <= STEP_EPS:
			return Vector2.INF
		command = _extend_command(actor_position, offset / travel, extents, center, radius)
	if not _legal_destination(command, actor_position, extents, center, radius):
		return Vector2.INF
	return command

static func _extend_command(actor_position: Vector2, direction: Vector2, extents: Vector2,
		center: Vector2, radius: float) -> Vector2:
	var limit := COMMAND_REACH
	if direction.x > 0.0:
		limit = minf(limit, (extents.x - actor_position.x) / direction.x)
	elif direction.x < 0.0:
		limit = minf(limit, (-extents.x - actor_position.x) / direction.x)
	if direction.y > 0.0:
		limit = minf(limit, (extents.y - actor_position.y) / direction.y)
	elif direction.y < 0.0:
		limit = minf(limit, (-extents.y - actor_position.y) / direction.y)
	var relative := actor_position - center
	var along := relative.dot(direction)
	var reach := along * along - (relative.dot(relative) - radius * radius)
	if reach < 0.0:
		return Vector2.INF
	limit = minf(limit, -along + sqrt(reach))
	if not is_finite(limit) or limit < MIN_COMMAND:
		return Vector2.INF
	return actor_position + direction * limit

static func _circle_line_intersections(circle_center: Vector2, circle_radius: float,
		line_point: Vector2, line_direction: Vector2) -> Array[Vector2]:
	var normal := Vector2(-line_direction.y, line_direction.x).normalized()
	var signed := (circle_center - line_point).dot(normal)
	var along := (circle_center - line_point) - normal * signed
	var reach := circle_radius * circle_radius - signed * signed
	if reach < -EPS:
		return []
	var tangent := sqrt(maxf(0.0, reach))
	return [line_point + along + line_direction.normalized() * tangent,
		line_point + along - line_direction.normalized() * tangent]

static func _circle_intersections(first_center: Vector2, first_radius: float,
		second_center: Vector2, second_radius: float) -> Array[Vector2]:
	var delta := second_center - first_center
	var distance := delta.length()
	if distance <= EPS or distance > first_radius + second_radius + EPS \
		or distance < absf(first_radius - second_radius) - EPS:
		return []
	var axis := delta / distance
	var along := (first_radius * first_radius - second_radius * second_radius + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, first_radius * first_radius - along * along))
	var base := first_center + axis * along
	var perpendicular := Vector2(-axis.y, axis.x) * height
	return [base + perpendicular, base - perpendicular]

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
