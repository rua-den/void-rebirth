class_name ActorFacing
extends RefCounted
## N7 actor-facing primitive. Facing is authoritative simulation state, represented by
## a unit heading. A zero-length heading preserves the supplied prior direction.

const DEFAULT_HEADING := Vector2.RIGHT


static func normalized_or(heading: Vector2, fallback: Vector2 = DEFAULT_HEADING) -> Vector2:
	if heading.is_finite() and heading.length_squared() > CombatConstants.EPS * CombatConstants.EPS:
		return heading.normalized()
	if fallback.is_finite() and fallback.length_squared() > CombatConstants.EPS * CombatConstants.EPS:
		return fallback.normalized()
	return DEFAULT_HEADING


static func from_displacement(previous: Vector2, current: Vector2, fallback: Vector2 = DEFAULT_HEADING) -> Vector2:
	return normalized_or(current - previous, fallback)


## Turns toward the requested heading by at most `max_radians` this tick. A negative
## cap is the existing unbounded behavior used by W2 actors.
static func turn_toward(current: Vector2, requested: Vector2, max_radians: float = -1.0) -> Vector2:
	var start := normalized_or(current)
	var target := normalized_or(requested, start)
	if max_radians < 0.0 or not is_finite(max_radians):
		return target
	var delta := start.angle_to(target)
	if absf(delta) <= max_radians:
		return target
	return start.rotated(signf(delta) * max_radians).normalized()


## Returns true only when the source lies in the victim's opposite 180-degree arc.
## Front/rear arc boundaries (dot == 0) and coincident positions are not behind.
static func from_behind(victim_position: Vector2, victim_facing: Vector2, source_position: Vector2) -> bool:
	var offset := source_position - victim_position
	if not offset.is_finite() or offset.length_squared() <= CombatConstants.EPS * CombatConstants.EPS:
		return false
	return normalized_or(victim_facing).dot(offset.normalized()) < 0.0
