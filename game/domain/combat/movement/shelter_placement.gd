class_name ShelterPlacement
extends RefCounted
## Finds a shelter with at least one legal, reachable safe destination.

const REACTION_TICKS: int = 12
const EDGE_CANDIDATES: int = 16


static func choose(position: Vector2, half_extents: Vector2, radius: float, budget: float,
		seed: int, danger: Array[ImpactShape]) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var edges: Array[Vector2] = []
	for index: int in EDGE_CANDIDATES:
		var t := rng.randf_range(-1.0, 1.0)
		match rng.randi_range(0, 3):
			0: edges.append(Vector2(half_extents.x * t, -half_extents.y))
			1: edges.append(Vector2(half_extents.x, half_extents.y * t))
			2: edges.append(Vector2(half_extents.x * t, half_extents.y))
			3: edges.append(Vector2(-half_extents.x, half_extents.y * t))
	for center: Vector2 in edges:
		if center.distance_to(position) <= radius + budget and _reachable(center, position, radius, budget, danger):
			return center
	for center: Vector2 in edges:
		var projected := position.move_toward(center, maxf(0.0, radius + budget - CombatConstants.EPS))
		if _reachable(projected, position, radius, budget, danger):
			return projected
	return position


static func destination(center: Vector2, position: Vector2, radius: float,
		danger: Array[ImpactShape] = [], budget: float = INF) -> Vector2:
	var entry := position
	if position.distance_to(center) > radius + CombatConstants.EPS:
		entry = center.move_toward(position, radius - CombatConstants.EPS)
	if not _covered(entry, danger):
		return entry
	var farther := position.move_toward(center, budget)
	if farther.distance_to(center) <= radius + CombatConstants.EPS and not _covered(farther, danger):
		return farther
	return entry


static func _reachable(center: Vector2, position: Vector2, radius: float,
		budget: float, danger: Array[ImpactShape]) -> bool:
	return not _covered(destination(center, position, radius, danger, budget), danger)


static func _covered(point: Vector2, danger: Array[ImpactShape]) -> bool:
	return danger.any(func(shape: ImpactShape) -> bool: return shape.contains(point))
