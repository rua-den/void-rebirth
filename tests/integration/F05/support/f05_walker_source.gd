class_name F05WalkerSource
extends IntentSource
## Test-only moving enemy: `walker` approaches `destination_actor` every tick until in its own reach.

var walker: ActorRef
var destination_actor: ActorRef
var _sequence: int = 1


func produce(_query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	var batch := IntentBatch.new()
	if snapshot.find(walker) != null and snapshot.find(destination_actor) != null:
		batch.moves.append(MoveIntent.toward_target(_sequence, walker, destination_actor))
		_sequence += 1
	return batch
