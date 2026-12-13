class_name F05RemoverSource
extends IntentSource
## Test-only: registered after the controller, it removes `victim` at the given tick so the
## victim vanishes between the controller's intents and their phase 2/3 resolution.

var victim: ActorRef
var at_tick: int = 0


func produce(host: SimulationHost, snapshot: SimulationSnapshot) -> IntentBatch:
	if snapshot.tick == at_tick:
		host.remove_actor(victim)
	return IntentBatch.new()
