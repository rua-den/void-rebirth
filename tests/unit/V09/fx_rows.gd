class_name FxTestRows
extends RefCounted
## Test-only row builders mirroring MvpGame._resolved_visual_events output.

static func hit(event_id: int, actor: int, target: int, damage: int, with_actor: bool = true, with_target: bool = true, attempt: int = 1) -> Dictionary:
	var row: Dictionary = {"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": attempt, "character_id": &"c1", "event_id": event_id, "tick": 5, "actor_id": actor, "target_id": target, "formula_damage": damage}
	if with_actor:
		row["actor_position"] = Vector2(0.0, 0.0)
		row["actor_position_source"] = &"resolved_snapshot"
	if with_target:
		row["target_position"] = Vector2(90.0, 10.0 * float(target))
		row["target_position_source"] = &"resolved_snapshot"
	return row


static func death(event_id: int, actor: int, with_anchor: bool = true, attempt: int = 1) -> Dictionary:
	var row: Dictionary = {"type": SimEvent.ACTOR_DIED, "generation": 1, "attempt_id": attempt, "character_id": &"c1", "event_id": event_id, "tick": 5, "actor_id": actor}
	if with_anchor:
		row["actor_position"] = Vector2(50.0, 20.0)
		row["actor_position_source"] = &"last_known_snapshot"
	return row


static func rows(items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Variant in items:
		out.append(item)
	return out


static func reward(spawn: String, exp_amount: int, status: String, template: String, attempt: int = 1) -> Dictionary:
	return {"type": "enemy_reward", "attempt_id": attempt, "session_generation": 1, "character_id": "c1", "spawn_id": spawn, "exp": exp_amount, "loot_status": status, "loot_template_id": template}
