class_name EnemyChaseSource
extends IntentSource
## Enemy controller (D15-d/g): every living enemy acquires a living player-team target with
## TargetPolicy.any() (sticky, host-owned), moves toward it and attacks once cooldown is 0.
## Movement stop distance, reach, cooldown and damage are all resolved by the F03 host; this
## class only emits intents. Out-of-reach attack intents are rejected by the host without side
## effect, so submitting while still approaching is harmless. No target: Idle (no intent).
## Per-actor sequences strictly increase through one counter owned by this source instance.

var _sequence: int = 0
var _target_policy := TargetPolicy.any()


func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	for entry: CombatantSnapshot in snapshot.actors:
		if entry.team != Combatant.Team.ENEMY or entry.actor.hp <= 0:
			continue
		var self_ref: ActorRef = entry.actor.actor
		var target: ActorRef = query.acquire_target(self_ref, _target_policy)
		if target.is_none():
			continue
		_sequence += 1
		batch.moves.append(MoveIntent.toward_target(_sequence, self_ref, target))
		if entry.cooldown_ticks == 0:
			_sequence += 1
			batch.attacks.append(AttackIntent.create(_sequence, self_ref, target))
	return batch
