class_name MovementRules
extends RefCounted
## D15-d/e movement primitives. No physics, collision, pushing or separation: actors overlap
## freely. Positions are float world units (+X right, +Y down, center (0,0)).


## Moves from `position` toward `destination`, stopping once `distance <= stop_distance + EPS`
## and never overshooting: step = min(speed/60, max(0, distance - stop_distance)).
static func step_toward(
	position: Vector2, destination: Vector2, speed: float, stop_distance: float
) -> Vector2:
	var distance: float = position.distance_to(destination)
	if distance <= stop_distance + CombatConstants.EPS:
		return position
	var step: float = minf(speed / float(CombatConstants.TICK_RATE), maxf(0.0, distance - stop_distance))
	return position + (destination - position) / distance * step


## Clamps to the disc |position| <= radius by scaling the vector (D15-e patrol clamp).
static func clamp_to_disc(position: Vector2, radius: float) -> Vector2:
	var length: float = position.length()
	if length <= radius:
		return position
	return position / length * radius
