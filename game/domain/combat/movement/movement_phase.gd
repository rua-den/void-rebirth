class_name MovementPhase
extends RefCounted
## D11-b phase 2: every Move intent is applied using positions captured at phase start; each
## actor moves independently, so processing order never changes an outcome.


## `moves` is ordered by ascending actor id. Returns rejections; accepted moves mutate
## Combatant.position and its authoritative facing heading.
static func apply(moves: Array[MoveIntent], combatants: Dictionary) -> Array[IntentRejection]:
	var rejections: Array[IntentRejection] = []
	var start_positions: Dictionary = {}
	var alive_at_start: Dictionary = {}
	for id: int in combatants:
		var combatant: Combatant = combatants[id]
		start_positions[id] = combatant.position
		alive_at_start[id] = combatant.is_alive()
	for intent: MoveIntent in moves:
		var ref: ActorRef = intent.header.actor
		var mover: Combatant = combatants.get(ref.actor_id)
		if mover == null:
			rejections.append(IntentRejection.create(intent.header.sequence, ref, IntentRejection.UNKNOWN_ACTOR))
			continue
		if mover.actor().generation != ref.generation:
			rejections.append(IntentRejection.create(intent.header.sequence, ref, IntentRejection.GENERATION_MISMATCH))
			continue
		if not alive_at_start[ref.actor_id]:
			rejections.append(IntentRejection.create(intent.header.sequence, ref, IntentRejection.ACTOR_DEAD))
			continue
		var destination: Vector2 = intent.point
		var stop_distance: float = intent.stop_distance
		if intent.mode == MoveIntent.Mode.TOWARD_TARGET:
			var target_ref: ActorRef = intent.header.target
			var target: Combatant = combatants.get(target_ref.actor_id)
			var code: StringName = &""
			if target == null:
				code = IntentRejection.TARGET_MISSING
			elif target.actor().generation != target_ref.generation:
				code = IntentRejection.TARGET_STALE
			elif not alive_at_start[target_ref.actor_id]:
				code = IntentRejection.TARGET_DEAD
			if code != &"":
				rejections.append(IntentRejection.create(intent.header.sequence, ref, code))
				continue
			destination = start_positions[target_ref.actor_id]
			stop_distance = mover.reach_against(target)
		var moved: Vector2 = MovementRules.step_toward(
			start_positions[ref.actor_id], destination, mover.move_speed, stop_distance
		)
		if intent.has_clamp:
			moved = MovementRules.clamp_to_disc(moved, intent.clamp_radius)
		mover.position = moved
		if moved != start_positions[ref.actor_id]:
			mover.update_facing(moved - start_positions[ref.actor_id])
	return rejections
