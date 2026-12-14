class_name IntentSource
extends RefCounted
## Base class for controllers (F04 enemy AI, F05 Warrior, F06 Mage) registered on the host.
## Called once per step in D11-b phase 1, after cooldown decrement, in registration order. A
## controller reads the start-of-tick snapshot, may call query.acquire_target(), and returns
## intents; it never mutates the simulation directly and runs no clock of its own.


func produce(_query: ControllerTargetQuery, _snapshot: SimulationSnapshot) -> IntentBatch:
	return IntentBatch.new()
