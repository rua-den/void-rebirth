class_name AttackPhase
extends RefCounted
## D11-b phase 3. Attacks are validated against post-movement positions and phase-start
## liveness, then all damage is applied (simultaneous: mutual kills are possible). Valid
## attacks freeze the attacker's attack stat at phase start (D15-a/b) and set the attacker's
## cooldown (D15-c). Failed validation has no side effect: the cooldown is not consumed.


## Checks one attack. Returns the empty StringName when valid, else an IntentRejection code.
## `alive_at_start` maps actor id -> liveness captured before any damage this phase.
static func validate(
	attacker: Combatant, target: Combatant, target_ref: ActorRef, alive_at_start: Dictionary
) -> StringName:
	if attacker == null or not alive_at_start.get(attacker.actor_id(), false):
		return IntentRejection.ACTOR_DEAD
	if target == null:
		return IntentRejection.TARGET_MISSING
	if target.actor().generation != target_ref.generation:
		return IntentRejection.TARGET_STALE
	if not alive_at_start.get(target.actor_id(), false):
		return IntentRejection.TARGET_DEAD
	if target.team == attacker.team:
		return IntentRejection.TARGET_FRIENDLY
	if attacker.cooldown_ticks != 0:
		return IntentRejection.ON_COOLDOWN
	if not attacker.in_reach_of(target):
		return IntentRejection.OUT_OF_REACH
	return &""


## `attacks` must already be ordered by ascending attacker id. At most one attack per actor
## per tick is possible because the first valid one sets the cooldown.
static func resolve(
	attacks: Array[AttackIntent],
	combatants: Dictionary,
	tick: int,
	delivered_keys: Dictionary
) -> AttackPhaseResult:
	var result := AttackPhaseResult.new()
	var alive_at_start: Dictionary = {}
	for id: int in combatants:
		alive_at_start[id] = (combatants[id] as Combatant).is_alive()
	var queued: Array[DamageRequest] = []
	var queued_hits: Array[AttackHit] = []
	for intent: AttackIntent in attacks:
		var attacker_ref: ActorRef = intent.header.actor
		var attacker: Combatant = combatants.get(attacker_ref.actor_id)
		var target_ref: ActorRef = intent.header.target
		var target: Combatant = combatants.get(target_ref.actor_id)
		var code: StringName = validate(attacker, target, target_ref, alive_at_start)
		if code == &"" and attacker.actor().generation != attacker_ref.generation:
			code = IntentRejection.GENERATION_MISMATCH
		if code != &"":
			result.rejections.append(IntentRejection.create(intent.header.sequence, attacker_ref, code))
			continue
		var hit := AttackHit.new()
		hit.attacker = attacker.actor()
		hit.target = target.actor()
		hit.tick = tick
		if delivered_keys.has(hit.key()):
			result.rejections.append(
				IntentRejection.create(intent.header.sequence, attacker_ref, IntentRejection.DUPLICATE_INTENT)
			)
			continue
		delivered_keys[hit.key()] = true
		attacker.cooldown_ticks = attacker.attack_interval_ticks
		queued.append(DamageRequest.create(hit.attacker, hit.target, attacker.state.final_stats().attack))
		queued_hits.append(hit)
	for index: int in queued.size():
		var request: DamageRequest = queued[index]
		var damage: DamageResult = (combatants[request.target.actor_id] as Combatant).state.apply_damage(request)
		var hit: AttackHit = queued_hits[index]
		if damage.accepted:
			hit.damage = damage.damage
			hit.applied = damage.applied
			hit.killed = damage.killed
			result.hits.append(hit)
		else:
			result.rejections.append(
				IntentRejection.create(0, hit.attacker, IntentRejection.TARGET_DEAD)
			)
	return result
