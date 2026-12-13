class_name F05Rig
extends RefCounted
## Test-only rig: a SimulationHost with a Warrior (actor 1, PLAYER) driven by WarriorController
## and hand-registered, controller-less enemies. Collects every step's events and rejections.

var host := SimulationHost.new()
var diag := ValidationResult.new()
var warrior: ActorRef
var controller: WarriorController
var events: Array[SimEvent] = []
var rejections: Array[IntentRejection] = []
var steps: Array[StepResult] = []


static func make(warrior_position: Vector2 = Vector2.ZERO, generation: int = 1, params: WarriorControllerParams = null) -> F05Rig:
	var rig := F05Rig.new()
	rig.host.start(generation, rig.diag)
	rig.warrior = rig.host.register_actor(
		ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, warrior_position), rig.diag
	)
	rig.controller = WarriorController.create(rig.warrior, Vector2.ZERO, params, rig.diag)
	rig.host.add_source(rig.controller)
	return rig


func add_enemy(profile_id: StringName, position: Vector2) -> ActorRef:
	return host.register_actor(ActorSpawn.from_fixture(profile_id, Combatant.Team.ENEMY, position), diag)


func run(ticks: int) -> void:
	for index: int in ticks:
		var result: StepResult = host.step()
		steps.append(result)
		events.append_array(result.events)
		rejections.append_array(result.rejections)


func me() -> CombatantSnapshot:
	return host.snapshot().find(warrior)


func snap(ref: ActorRef) -> CombatantSnapshot:
	return host.snapshot().find(ref)


func events_of(type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event: SimEvent in events:
		if event.type == type:
			found.append(event)
	return found


func hit_ticks_by(attacker: ActorRef) -> Array[int]:
	var ticks: Array[int] = []
	for event: SimEvent in events_of(SimEvent.ATTACK_HIT):
		if event.actor.equals(attacker):
			ticks.append(event.tick)
	return ticks


func death_ids() -> Array[int]:
	var ids: Array[int] = []
	for event: SimEvent in events_of(SimEvent.ACTOR_DIED):
		ids.append(event.actor.actor_id)
	return ids


func finish() -> void:
	host.stop()


## Rejections other than OUT_OF_REACH: the controller always offers the attack and F03 decides
## reach at resolution, so out-of-reach probes are expected and side-effect free (D15-c).
func unexpected_rejections() -> Array[IntentRejection]:
	var found: Array[IntentRejection] = []
	for rejection: IntentRejection in rejections:
		if rejection.code != IntentRejection.OUT_OF_REACH:
			found.append(rejection)
	return found
