class_name TargetSelector
extends RefCounted
## D15-e target selection: nearest by center distance, ties by lowest actor id, sticky while the
## current target stays eligible. Linear scan only (no all-pairs).


## Keeps the inclusive arena pursuit disc. Optional actor-centered cast reach adds
## only targets that already satisfy the shared typed range predicate.
static func eligible_within_leash(
	center: Vector2, limit: float, candidates: Array[TargetCandidate], cast_origin: Vector2 = Vector2.ZERO,
	cast_reach: float = -1.0
) -> Array[TargetCandidate]:
	var result: Array[TargetCandidate] = []
	for candidate: TargetCandidate in candidates:
		if candidate.alive and (candidate.position.distance_to(center) <= limit
				or (cast_reach >= 0.0 and within_reach(cast_origin, candidate.position, cast_reach))):
			result.append(candidate)
	return result


## V1 includes target radius. C06/W1 typed actions use inclusive center distance.
## Use the same effective distance for movement, normal-action queries and action checks.
static func effective_reach(attack_range: float, target_radius: float, typed: bool) -> float:
	return attack_range if typed else attack_range + target_radius


static func within_reach(origin: Vector2, target: Vector2, reach: float) -> bool:
	return origin.distance_to(target) <= reach + CombatConstants.EPS


static func eligible_within_reach(
	origin: Vector2, attack_range: float, candidates: Array[TargetCandidate], typed: bool = false
) -> Array[TargetCandidate]:
	var result: Array[TargetCandidate] = []
	for candidate: TargetCandidate in candidates:
		if candidate.alive and within_reach(origin, candidate.position, effective_reach(attack_range, candidate.radius, typed)):
			result.append(candidate)
	return result


static func eligible_alive(candidates: Array[TargetCandidate]) -> Array[TargetCandidate]:
	var result: Array[TargetCandidate] = []
	for candidate: TargetCandidate in candidates:
		if candidate.alive:
			result.append(candidate)
	return result


## Nearest living candidate; equal distance goes to the lowest actor id. Null when none.
static func nearest(origin: Vector2, candidates: Array[TargetCandidate]) -> TargetCandidate:
	var best: TargetCandidate = null
	var best_distance: float = INF
	for candidate: TargetCandidate in candidates:
		if not candidate.alive:
			continue
		var distance: float = origin.distance_squared_to(candidate.position)
		if (
			best == null
			or distance < best_distance
			or (distance == best_distance and candidate.actor.actor_id < best.actor.actor_id)
		):
			best = candidate
			best_distance = distance
	return best


## Keeps `current` when it is still among the eligible living candidates (same actor id and
## generation); otherwise selects the nearest. Returns ActorRef.none() when nothing is eligible.
static func select(
	current: ActorRef, origin: Vector2, eligible: Array[TargetCandidate]
) -> ActorRef:
	if current != null and not current.is_none():
		for candidate: TargetCandidate in eligible:
			if candidate.alive and candidate.actor.equals(current):
				return current.duplicate_ref()
	var best: TargetCandidate = nearest(origin, eligible)
	return ActorRef.none() if best == null else best.actor.duplicate_ref()
