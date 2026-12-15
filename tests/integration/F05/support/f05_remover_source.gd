class_name F05RemoverSource
extends IntentSource
## Test-only: registered after the controller, it removes `victim` at the given tick so the
## victim vanishes between the controller's intents and their phase 2/3 resolution.

var victim: ActorRef
var at_tick: int = 0
# Test-only fault injection; production controller context cannot remove actors.
var remove_actor_for_test: Callable


func produce(_query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
	if snapshot.tick == at_tick:
		remove_actor_for_test.call(victim)
	return IntentBatch.new()
