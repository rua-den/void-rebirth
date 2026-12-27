class_name EnemyChaseSource
extends IntentSource
## Enemy controller (D15-d/g): every living enemy acquires a living player-team target with
## TargetPolicy.any() (sticky, host-owned), moves toward it and attacks once cooldown is 0.
## Movement stop distance, reach, cooldown and damage are all resolved by the F03 host; this
## class only emits intents. Out-of-reach attack intents are rejected by the host without side
## effect, so submitting while still approaching is harmless. No target: Idle (no intent).
## Per-actor sequences strictly increase through one counter owned by this source instance.
##
## A definition with authored hold_range data (N12) keeps its preferred band instead of
## chasing. Closing inside `retreat_below` starts an episode: it holds its fire while it backs
## off, for at most `retreat_limit_ticks`, then stands for one forced shot. The episode ends
## when that shot is released, or earlier once the target is at `preferred_min` or farther.
## Then band movement resumes, and being inside `retreat_below` starts a new episode.
##
## `engage_radius` keeps such an enemy reachable: while its target is inside that disc around
## the arena center, it walks in when outside the disc and never backs out of it. Without it
## the idle melee player (clamped near the center) can never reach a kiting enemy.

var _sequence: int = 0
var _target_policy := TargetPolicy.any()
var _hold_ranges: Dictionary
var _arena_half_extents: Vector2 = ArenaDefinition.fixture().half_extents
## actor id -> (ticks held in the current episode, 1 once the forced shot was requested).
## Rebuilt each step.
var _retreats: Dictionary[int, Vector2i] = {}


func _init(hold_ranges: Dictionary = EnemyArchetypeContent.hold_ranges()) -> void:
	_hold_ranges = hold_ranges.duplicate(true)


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	var retreats: Dictionary[int, Vector2i] = {}
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team != Combatant.Team.ENEMY or entry.actor.hp <= 0 or EnemyArchetypeContent.is_passive(entry.actor.definition_id):
			continue
		var self_ref: ActorRef = entry.actor.actor
		var target: ActorRef = query.acquire_target(self_ref, _target_policy)
		if target.is_none():
			continue
		if EnemyArchetypeContent.is_stationary_active(entry.actor.definition_id):
			var victim := snapshot.find(target)
			if entry.cooldown_ticks == 0 and victim != null and TargetSelector.within_reach(
					entry.actor.position, victim.actor.position, entry.attack_range):
				_sequence += 1
				batch.attacks.append(AttackIntent.create(_sequence, self_ref, target))
			continue
		var guard_radius := AreaBossContent.support_guard_radius(entry.actor.definition_id)
		if guard_radius > 0.0:
			var support := _nearest_support(entry, snapshot)
			if support != null:
				_guard_support(batch, entry, snapshot.find(target), support, guard_radius)
				continue
		if _hold_ranges.has(entry.actor.definition_id):
			_hold(batch, entry, snapshot.find(target), _hold_ranges[entry.actor.definition_id], retreats)
			continue
		_sequence += 1
		batch.moves.append(MoveIntent.toward_target(_sequence, self_ref, target))
		if entry.cooldown_ticks == 0 and not AreaBossContent.uses_attack_pattern(entry.actor.definition_id):
			_sequence += 1
			batch.attacks.append(AttackIntent.create(_sequence, self_ref, target))
	_retreats = retreats
	return batch


## Formation leaders only: a living support is an ordinary movement anchor.
## Stable nearest selection; when it dies, the original chase/hold policy resumes.
static func _nearest_support(entry: CombatantSnapshot, snapshot: SimulationSnapshot) -> CombatantSnapshot:
	var selected: CombatantSnapshot
	var best := INF
	for candidate: CombatantSnapshot in snapshot.actors:
		if candidate.team != entry.team or candidate.actor.hp <= 0 or candidate.actor.actor.equals(entry.actor.actor) \
				or AreaBossContent.heal_radius(candidate.actor.definition_id) <= 0.0:
			continue
		var distance := candidate.actor.position.distance_squared_to(entry.actor.position)
		if selected == null or distance < best or (distance == best and candidate.actor.actor.actor_id < selected.actor.actor.actor_id):
			selected = candidate
			best = distance
	return selected


func _guard_support(batch: IntentBatch, entry: CombatantSnapshot, target: CombatantSnapshot,
		support: CombatantSnapshot, guard_radius: float) -> void:
	if target == null:
		return
	var position := entry.actor.position
	var anchor := support.actor.position
	var target_position := target.actor.position
	var radius := minf(guard_radius, AreaBossContent.heal_radius(support.actor.definition_id))
	var desired := position
	var ranged: Dictionary = _hold_ranges.get(entry.actor.definition_id, {})
	if not TargetSelector.within_reach(position, anchor, radius):
		# Move physically into the healing formation even when min spawn
		# distance made the initial support ring disjoint from the leader.
		desired = anchor
	elif not ranged.is_empty():
		var distance := position.distance_to(target_position)
		if distance < float(ranged["preferred_min"]) or distance > float(ranged["preferred_max"]):
			var away := target_position.direction_to(position)
			if away.is_zero_approx():
				away = target_position.direction_to(anchor)
				if away.is_zero_approx():
					away = Vector2.RIGHT
			var band: float = ranged["preferred_max"] if distance < float(ranged["preferred_min"]) else ranged["preferred_min"]
			desired = target_position + away * band
	elif not TargetSelector.within_reach(position, target_position, entry.attack_range):
		desired = target_position
	# Projection onto the support disc, then the reachable origin disc (the
	# support itself is placed inside it). Both preserve the melee route.
	desired = anchor + (desired - anchor).limit_length(radius)
	desired = desired.limit_length(float(ranged.get("engage_radius", 220.0)))
	if position.distance_to(desired) > CombatConstants.EPS:
		_sequence += 1
		batch.moves.append(MoveIntent.toward_point(_sequence, entry.actor.actor, desired, 0.0))
	if entry.cooldown_ticks == 0 and TargetSelector.within_reach(position, target_position, entry.attack_range):
		_sequence += 1
		batch.attacks.append(AttackIntent.create(_sequence, entry.actor.actor, target.actor.actor))


func _hold(batch: IntentBatch, entry: CombatantSnapshot, target: CombatantSnapshot,
		data: Dictionary, retreats: Dictionary[int, Vector2i]) -> void:
	if target == null:
		return
	var self_ref: ActorRef = entry.actor.actor
	var distance := entry.actor.position.distance_to(target.actor.position)
	var limit: int = data["retreat_limit_ticks"]
	var episode: Vector2i = _retreats.get(self_ref.actor_id, Vector2i(-1, 0))
	# The cooldown left after the requested shot tells how long ago it started.
	var released: bool = (episode.y == 1 and entry.cooldown_ticks > 0
		and entry.attack_interval_ticks - entry.cooldown_ticks > int(data.get("windup_ticks", 0)))
	if released or distance >= float(data["preferred_min"]) - HoldRange.EPS:
		episode = Vector2i(-1, 0)
	if episode.x < 0 and distance < float(data["retreat_below"]):
		episode = Vector2i(0, 0)
	if episode.x < limit:
		var move := HoldRange.plan(_sequence + 1, self_ref, entry.actor.position, target.actor.actor,
			target.actor.position, data["preferred_min"], data["preferred_max"], _arena_half_extents,
			Vector2.ZERO, _arena_half_extents.length(), entry.actor.move_speed_units_per_second)
		var engage: float = data.get("engage_radius", INF)
		if target.actor.position.length() <= engage:
			if entry.actor.position.length() > engage:
				move = MoveIntent.toward_point(_sequence + 1, self_ref, target.actor.position, 0.0)
			elif move != null and MovementRules.step_toward(entry.actor.position, move.point,
					entry.actor.move_speed_units_per_second, 0.0).length() > engage:
				move = null
		if move != null:
			_sequence += 1
			batch.moves.append(move)
	if episode.x >= 0 and episode.x < limit:
		episode.x += 1
	elif not AreaBossContent.uses_attack_pattern(entry.actor.definition_id) and entry.cooldown_ticks == 0 and TargetSelector.within_reach(entry.actor.position,
			target.actor.position, entry.attack_range):
		_sequence += 1
		batch.attacks.append(AttackIntent.create(_sequence, self_ref, target.actor.actor))
		if episode.x >= limit:
			episode.y = 1
	if episode.x >= 0:
		retreats[self_ref.actor_id] = episode
