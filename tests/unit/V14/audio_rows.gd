class_name AudioTestRows
extends RefCounted
## Test-only row builders mirroring MvpGame._resolved_visual_events output.

static func hit(event_id: int, actor: int, target: int, attempt: int = 1) -> Dictionary:
	return {"type": SimEvent.ATTACK_HIT, "generation": 1, "attempt_id": attempt, "character_id": &"c1", "event_id": event_id, "tick": 5, "actor_id": actor, "target_id": target, "formula_damage": 10}


static func death(event_id: int, actor: int, attempt: int = 1) -> Dictionary:
	return {"type": SimEvent.ACTOR_DIED, "generation": 1, "attempt_id": attempt, "character_id": &"c1", "event_id": event_id, "tick": 5, "actor_id": actor}


static func rows(items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Variant in items:
		out.append(item)
	return out


static func reward(spawn: String, exp_amount: int, status: String, attempt: int = 1) -> Dictionary:
	return {"type": "enemy_reward", "attempt_id": attempt, "session_generation": 1, "character_id": "c1", "spawn_id": spawn, "exp": exp_amount, "loot_status": status, "loot_template_id": "iron_sword"}


static func event(type: String, event_id: int, attempt: int = 1, level: int = 2) -> Dictionary:
	return {"type": type, "attempt_id": attempt, "session_generation": 1, "character_id": "c1", "event_id": event_id, "level": level}
