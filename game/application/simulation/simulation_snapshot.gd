class_name SimulationSnapshot
extends RefCounted
## Value snapshot of the whole simulation, scoped by generation; actors in ascending id order.

var generation: int = 0
## Number of completed steps in this generation; the next step processes this tick index.
var tick: int = 0
var running: bool = false
var actors: Array[CombatantSnapshot] = []
var collapse_shape: ImpactShape
var collapse_future_shape: ImpactShape
## Optional detached [previous, current] guided segments keyed by action sequence.
var guided_projectiles: Dictionary[int, PackedVector2Array] = {}


func find(ref: ActorRef) -> CombatantSnapshot:
	for entry: CombatantSnapshot in actors:
		if entry.actor.actor.equals(ref):
			return entry
	return null
