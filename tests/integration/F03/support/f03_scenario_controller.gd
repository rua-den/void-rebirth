class_name F03ScenarioController
extends IntentSource
## Test-only stand-in for F04/F05 controllers (not production AI): every actor acquires the
## nearest opposing target (Warrior-style leash for team PLAYER), moves toward it and attacks.
## The caller sequence is one global counter, strictly increasing per actor.

var _sequence: int = 0


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	for entry: CombatantSnapshot in snapshot.actors:
		var self_ref: ActorRef = entry.actor.actor
		var policy: TargetPolicy = (
			TargetPolicy.leash(Vector2.ZERO, 280.0) if entry.team == Combatant.Team.PLAYER else TargetPolicy.any()
		)
		var target: ActorRef = query.acquire_target(self_ref, policy)
		if target.is_none():
			continue
		_sequence += 1
		var clamp: float = 220.0 if entry.team == Combatant.Team.PLAYER else -1.0
		batch.moves.append(MoveIntent.toward_target(_sequence, self_ref, target, clamp))
		_sequence += 1
		batch.attacks.append(AttackIntent.create(_sequence, self_ref, target))
	return batch
