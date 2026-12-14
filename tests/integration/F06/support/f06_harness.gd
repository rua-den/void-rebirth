class_name F06Harness
extends RefCounted
## Test-only helpers for F06: a SimulationHost with hand-registered actors plus two test-only
## sources. EnemyAttackAll is a minimal enemy stand-in (not F04). PursuitReference is a
## Warrior-STYLE reference (leashed pursuit toward a target, patrol clamp); it is NOT the F05
## controller, so the real Warrior/Mage comparison stays blocked until F05 is verified.

const CENTER: Vector2 = Vector2.ZERO

var host := SimulationHost.new()
var diag := ValidationResult.new()
var log: Array[String] = []
var rejections: Array[IntentRejection] = []


func _init(generation: int = 1) -> void:
	assert(host.start(generation, diag))


func add(profile_id: StringName, team: Combatant.Team, position: Vector2) -> ActorRef:
	return host.register_actor(ActorSpawn.from_fixture(profile_id, team, position), diag)


func add_mage(position: Vector2 = Vector2.ZERO) -> ActorRef:
	var mage: ActorRef = add(&"mage", Combatant.Team.PLAYER, position)
	host.add_source(MageController.create(mage, CENTER))
	return mage


func step(count: int = 1) -> void:
	for _i: int in count:
		var result: StepResult = host.step()
		rejections.append_array(result.rejections)
		for event: SimEvent in result.events:
			log.append("%d:%s:%d>%d:%d" % [event.tick, event.type, event.actor.actor_id, event.other_actor.actor_id, event.amount])


func view(ref: ActorRef) -> CombatantSnapshot:
	return host.snapshot().find(ref)


func pos(ref: ActorRef) -> Vector2:
	return view(ref).actor.position


func hp(ref: ActorRef) -> int:
	var entry: CombatantSnapshot = view(ref)
	return -1 if entry == null else entry.actor.hp


func hit_ticks(attacker: ActorRef) -> Array[int]:
	var ticks: Array[int] = []
	for line: String in log:
		var parts: PackedStringArray = line.split(":")
		if parts[1] == "attack_hit" and parts[2].begins_with("%d>" % attacker.actor_id):
			ticks.append(int(parts[0]))
	return ticks


func rejection_codes_for(ref: ActorRef) -> Array[StringName]:
	var codes: Array[StringName] = []
	for rejection: IntentRejection in rejections:
		if rejection.actor.equals(ref):
			codes.append(rejection.code)
	return codes


class EnemyAttackAll:
	extends IntentSource
	var actor: ActorRef

	func _init(p_actor: ActorRef) -> void:
		actor = p_actor

	func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
		var batch := IntentBatch.new()
		var me: CombatantSnapshot = snapshot.find(actor)
		if me == null:
			return batch
		var target: ActorRef = query.acquire_target(actor, TargetPolicy.reach())
		if not target.is_none() and me.cooldown_ticks == 0:
			batch.attacks.append(AttackIntent.create(snapshot.tick + 1, actor, target))
		return batch


class PursuitReference:
	extends IntentSource
	var actor: ActorRef
	var patrol_radius: float = 220.0
	var leash: float = 280.0

	func _init(p_actor: ActorRef) -> void:
		actor = p_actor

	func produce(query: ControllerTargetQuery, snapshot: SimulationSnapshot) -> IntentBatch:
		var batch := IntentBatch.new()
		var me: CombatantSnapshot = snapshot.find(actor)
		if me == null:
			return batch
		var target: ActorRef = query.acquire_target(actor, TargetPolicy.leash(Vector2.ZERO, leash))
		if target.is_none():
			return batch
		batch.moves.append(MoveIntent.toward_target(snapshot.tick * 2 + 1, actor, target, patrol_radius))
		if me.cooldown_ticks == 0:
			batch.attacks.append(AttackIntent.create(snapshot.tick * 2 + 2, actor, target))
		return batch
