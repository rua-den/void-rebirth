extends RefCounted
## Test-only builders for enemy snapshots and resolved rows.

const GEN: int = 3


static func actor(id: int, profile: StringName, pos: Vector2, hp: int = 50, max_hp: int = 100, generation: int = GEN) -> CombatantSnapshot:
	var c := CombatantSnapshot.new()
	c.team = Combatant.Team.ENEMY
	c.radius = 10.0
	c.actor = ActorSnapshot.create(ActorRef.create(generation, id), profile, &"", pos, hp, max_hp, 0.0)
	return c


static func player(id: int = 99) -> CombatantSnapshot:
	var c := actor(id, &"warrior", Vector2.ZERO)
	c.team = Combatant.Team.PLAYER
	return c


static func snapshot(actors: Array[CombatantSnapshot], tick: int = 1, generation: int = GEN) -> SimulationSnapshot:
	var s := SimulationSnapshot.new()
	s.generation = generation
	s.tick = tick
	s.running = true
	s.actors = actors
	return s


static func hit_row(actor_id: int, target_id: int, generation: int = GEN) -> Dictionary:
	return {"type": SimEvent.ATTACK_HIT, "generation": generation, "actor_id": actor_id, "target_id": target_id}


static func died_row(actor_id: int, generation: int = GEN) -> Dictionary:
	return {"type": SimEvent.ACTOR_DIED, "generation": generation, "actor_id": actor_id}


static func rows(items: Array[Dictionary]) -> Array[Dictionary]:
	return items


static func view(profile: StringName, id: int = 1, generation: int = GEN) -> EnemyView:
	var v := EnemyView.new()
	v.configure(ActorRef.create(generation, id), profile)
	return v
