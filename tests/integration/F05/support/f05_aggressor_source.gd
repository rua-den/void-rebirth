class_name F05AggressorSource
extends IntentSource
## Test-only controller-less enemy offense: every listed enemy attacks `victim` each tick.

var attackers: Array[ActorRef] = []
var victim: ActorRef
var _sequence: int = 1


func produce(_query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	if snapshot.find(victim) == null:
		return batch
	for attacker: ActorRef in attackers:
		if snapshot.find(attacker) != null:
			batch.attacks.append(AttackIntent.create(_sequence, attacker, victim))
			_sequence += 1
	return batch
