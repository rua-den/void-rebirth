class_name SimulationHost
extends RefCounted
## Minimal application simulation host (F03-T05). A plain object driven only by explicit step();
## it never reads wall-clock time. The Godot clock adapter is the sole normal step source.
## One generation (attempt) is live between start() and stop(); every intent, actor reference
## and event is scoped to it, so anything from an earlier generation is rejected.
##
## step() runs D11-b in order: 0 queued stat commands, 1 cooldown tick + controller intents,
## 2 movement, 3 attacks (simultaneous), 4 deaths and removal. Phase 5 (waves, rewards, spawns)
## belongs to F04+ and is not implemented here.

## Controllers (IntentSource) run in registration order, not ascending actor id; they must be
## order-independent. Their intents are then executed in ascending actor id.
signal stepped(result: StepResult)
signal boundary_action_completed(action_id: int, value: Variant)

const MAX_PENDING_BOUNDARY_ACTIONS: int = 32

var _running: bool = false
var _generation: int = 0
var _attempt_id: int = 0
var _character_id: StringName = &""
var _last_generation: int = -1
var _tick: int = 0
var _next_actor_id: int = 1
var _next_event_id: int = 1
var _combatants: Dictionary = {}  # actor id (int) -> Combatant
var _last_sequence: Dictionary = {}  # actor id -> last accepted caller sequence
var _delivered_hit_keys: Dictionary = {}
var _pending_moves: Array[MoveIntent] = []
var _pending_attacks: Array[AttackIntent] = []
var _pending_stat_changes: Array[StatChangeCommand] = []
var _pending_boundary_actions: Array[Dictionary] = []
var _sources: Array[IntentSource] = []


## Starts a new generation. Generations must strictly increase across starts of one host so an
## old command can never match a new run. Any running generation is stopped first.
func start(generation: int, diagnostics: ValidationResult, attempt_identity: int = -1, character_identity: StringName = &"") -> bool:
	if generation < 0:
		diagnostics.add(ValidationResult.CODE_NEGATIVE, "simulation_host", "generation", "Generation must be nonnegative.")
		return false
	if attempt_identity == 0 or attempt_identity < -1:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "simulation_host", "attempt_identity", "Attempt identity must be -1 (default) or >= 1.")
		return false
	if generation <= _last_generation:
		diagnostics.add(
			ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE,
			"simulation_host",
			"generation",
			"Generation must exceed the previous generation %d." % _last_generation
		)
		return false
	stop()
	_generation = generation
	_attempt_id = generation if attempt_identity < 0 else attempt_identity
	_character_id = character_identity
	_last_generation = generation
	_tick = 0
	_next_actor_id = 1
	_next_event_id = 1
	_running = true
	return true


## Invalidates the generation: actors, pending intents/commands, controllers, delivered-hit keys
## and `stepped` subscriptions are dropped. Idempotent.
## WARNING: ALL `stepped` connections are disconnected, including long-lived ones (a HUD).
## Composition (F04/F15) must re-subscribe after every start() (each Retry/new generation).
func stop() -> void:
	_running = false
	for action: Dictionary in _pending_boundary_actions:
		boundary_action_completed.emit(int(action.action_id), null)
	_combatants.clear()
	_last_sequence.clear()
	_delivered_hit_keys.clear()
	_pending_moves.clear()
	_pending_attacks.clear()
	_pending_stat_changes.clear()
	_pending_boundary_actions.clear()
	_sources.clear()
	for connection: Dictionary in stepped.get_connections():
		stepped.disconnect(connection["callable"] as Callable)


## Sizes of per-generation bookkeeping, for boundedness tests.
func bookkeeping_sizes() -> Dictionary:
	return {
		"delivered_hit_keys": _delivered_hit_keys.size(),
		"last_sequence": _last_sequence.size(),
		"pending": _pending_moves.size() + _pending_attacks.size() + _pending_stat_changes.size() + _pending_boundary_actions.size(),
	}


func is_running() -> bool:
	return _running


func generation() -> int:
	return _generation


func attempt_id() -> int:
	return _attempt_id


## Read-only actor state access for application transactions; stale references resolve to null.
func actor_state(actor: ActorRef) -> ActorCombatState:
	var combatant: Combatant = _find(actor)
	return null if combatant == null else combatant.state


func tick() -> int:
	return _tick


## Registers an actor with the next ascending actor id (the first registered is actor 1, the
## player by convention). Returns null with diagnostics when not running or the input is invalid.
func register_actor(spawn: ActorSpawn, diagnostics: ValidationResult) -> ActorRef:
	if not _running:
		diagnostics.add(IntentRejection.NOT_RUNNING, "simulation_host", "running", "Host is not running.")
		return null
	if spawn == null or spawn.profile == null:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "simulation_host", "spawn", "Spawn and profile are required.")
		return null
	var spawn_check: ValidationResult = spawn.validate()
	if not spawn_check.is_valid():
		diagnostics.merge(spawn_check)
		return null
	var ref: ActorRef = ActorRef.create(_generation, _next_actor_id)
	var state: ActorCombatState = ActorCombatState.create(ref, spawn.profile, spawn.level, spawn.contributions, diagnostics)
	if state == null:
		return null
	var combatant := Combatant.new()
	combatant.state = state
	combatant.team = spawn.team
	combatant.definition_id = spawn.definition_id
	combatant.character_id = spawn.character_id
	combatant.position = spawn.position
	combatant.radius = spawn.radius
	combatant.move_speed = spawn.move_speed
	combatant.attack_range = spawn.attack_range
	combatant.attack_interval_ticks = spawn.attack_interval_ticks
	_combatants[_next_actor_id] = combatant
	_next_actor_id += 1
	return ref.duplicate_ref()


## Removes an actor without a death event or rewards (for example boss-wave cleanup, D01).
func remove_actor(ref: ActorRef) -> bool:
	var combatant: Combatant = _find(ref)
	if combatant == null:
		return false
	_combatants.erase(ref.actor_id)
	_last_sequence.erase(ref.actor_id)
	return true


## Application phase-5 heal hook (D01); stale/dead actors and nonpositive amounts restore zero.
func heal_actor(ref: ActorRef, amount: int) -> int:
	var combatant: Combatant = _find(ref)
	if combatant == null:
		return 0
	return combatant.state.heal(amount)


## Updates enemy movement and attack cadence at the D15-j enrage transition.
func set_actor_combat_params(ref: ActorRef, move_speed: float, attack_interval_ticks: int) -> bool:
	var combatant: Combatant = _find(ref)
	if combatant == null or not is_finite(move_speed) or move_speed < 0.0 or attack_interval_ticks < 1:
		return false
	combatant.move_speed = move_speed
	combatant.attack_interval_ticks = attack_interval_ticks
	return true


## Registers a controller called in phase 1 of every step. Cleared by stop().
func add_source(source: IntentSource) -> void:
	if _running and source != null:
		_sources.append(source)


## Narrow capability for controller observation (also used by isolated tests).
func controller_query() -> ControllerTargetQuery:
	return ControllerTargetQuery.new(acquire_target)


## Selection query (D15-e/f/g): picks among living opponents of `actor` under `policy`, keeps
## the current target while it stays eligible (sticky), stores the result as the actor's
## target and returns it. Returns ActorRef.none() when nothing is eligible.
func acquire_target(actor: ActorRef, policy: TargetPolicy) -> ActorRef:
	var combatant: Combatant = _find(actor)
	if combatant == null or not combatant.is_alive() or policy == null:
		return ActorRef.none()
	if policy.mode == TargetPolicy.Mode.ANY:
		var current := _find(combatant.target)
		if current != null and current.team != combatant.team and current.is_alive():
			return combatant.target.duplicate_ref()
	var candidates: Array[TargetCandidate] = []
	for id: int in _sorted_ids():
		var other: Combatant = _combatants[id]
		if other.team != combatant.team and other.is_alive():
			candidates.append(TargetCandidate.create(other.actor(), other.position, other.radius, true))
	var eligible: Array[TargetCandidate] = candidates
	match policy.mode:
		TargetPolicy.Mode.LEASH:
			eligible = TargetSelector.eligible_within_leash(policy.center, policy.leash_limit, candidates)
		TargetPolicy.Mode.REACH:
			eligible = TargetSelector.eligible_within_reach(combatant.position, combatant.attack_range, candidates)
	var chosen: ActorRef = TargetSelector.select(combatant.target, combatant.position, eligible)
	combatant.target = chosen
	return chosen.duplicate_ref()


## Validates and queues a Move intent for the next step. Returns the empty StringName when
## accepted, else an IntentRejection code; a rejected intent changes nothing.
func submit_move(intent: MoveIntent) -> StringName:
	if intent == null:
		return IntentRejection.INVALID_HEADER
	var code: StringName = _check_intent(intent.header, IntentHeader.Kind.MOVE, intent.validate(), _move_needs_target(intent))
	if code != &"":
		return code
	_record_sequence(intent.header)
	_pending_moves.append(intent)
	return &""


func submit_attack(intent: AttackIntent) -> StringName:
	if intent == null:
		return IntentRejection.INVALID_HEADER
	var code: StringName = _check_intent(intent.header, IntentHeader.Kind.ATTACK, ValidationResult.new(), true)
	if code != &"":
		return code
	_record_sequence(intent.header)
	_pending_attacks.append(intent)
	return &""


## Queues a phase-0 stat change. Same acceptance rules as intents (generation, liveness).
func queue_stat_change(
	actor: ActorRef, level: int, contributions: Array[StatContribution]
) -> StringName:
	if not _running:
		return IntentRejection.NOT_RUNNING
	if actor == null or actor.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	var combatant: Combatant = _find(actor)
	if combatant == null:
		return IntentRejection.UNKNOWN_ACTOR
	var command := StatChangeCommand.new()
	command.actor = actor.duplicate_ref()
	command.level = level
	for contribution: StatContribution in contributions:
		command.contributions.append(contribution.duplicate_contribution())
	_pending_stat_changes.append(command)
	return &""


## Queue one application-owned transaction for phase 0 of this generation. The callback is
## invoked only while its actor remains registered and alive.
func queue_boundary_action(actor: ActorRef, action_id: int, callback: Callable) -> StringName:
	if not _running:
		return IntentRejection.NOT_RUNNING
	if actor == null or actor.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	if _find(actor) == null:
		return IntentRejection.UNKNOWN_ACTOR
	if action_id < 1 or not callback.is_valid():
		return IntentRejection.INVALID_PAYLOAD
	if _pending_boundary_actions.size() >= MAX_PENDING_BOUNDARY_ACTIONS:
		return IntentRejection.INVALID_PAYLOAD
	_pending_boundary_actions.append({"generation": _generation, "actor": actor.duplicate_ref(), "action_id": action_id, "callback": callback})
	return &""


func snapshot() -> SimulationSnapshot:
	var result := SimulationSnapshot.new()
	result.generation = _generation
	result.tick = _tick
	result.running = _running
	for id: int in _sorted_ids():
		result.actors.append(CombatantSnapshot.from_combatant(_combatants[id]))
	return result


## Advances exactly one fixed tick (D11-a). Returns ran == false and mutates nothing when the
## host is not running.
func step() -> StepResult:
	var result := StepResult.new()
	if not _running:
		return result
	result.ran = true
	result.generation = _generation
	result.attempt_id = _attempt_id
	result.character_id = _character_id
	result.tick = _tick
	_phase_commands(result)
	_phase_cooldowns_and_intents(result)
	var moves: Array[MoveIntent] = _pending_moves.duplicate()
	var attacks: Array[AttackIntent] = _pending_attacks.duplicate()
	_pending_moves.clear()
	_pending_attacks.clear()
	moves.sort_custom(_move_before)
	attacks.sort_custom(_attack_before)
	result.rejections.append_array(MovementPhase.apply(moves, _combatants))
	var attack_result: AttackPhaseResult = AttackPhase.resolve(attacks, _combatants, _tick, _delivered_hit_keys)
	result.rejections.append_array(attack_result.rejections)
	for hit: AttackHit in attack_result.hits:
		result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, _next_event_id, _tick, hit.attacker, hit.target, hit.damage, _attempt_id, _character_id))
		_next_event_id += 1
	_delivered_hit_keys.clear()  # keys only guard repeats within one tick
	_phase_deaths(result)
	_tick += 1
	stepped.emit(result)
	return result


func _phase_commands(result: StepResult) -> void:
	var commands: Array[StatChangeCommand] = _pending_stat_changes.duplicate()
	_pending_stat_changes.clear()
	for command: StatChangeCommand in commands:
		var combatant: Combatant = _find(command.actor)
		if combatant == null:
			result.rejections.append(IntentRejection.create(0, command.actor, IntentRejection.UNKNOWN_ACTOR))
			continue
		var change: StatChangeResult = combatant.state.change_stat_inputs(command.level, command.contributions)
		if not change.accepted:
			var code: StringName = (
				IntentRejection.ACTOR_DEAD
				if change.diagnostics.has_code(ActorCombatState.CODE_ACTOR_DEAD)
				else IntentRejection.INVALID_PAYLOAD
			)
			var rejection: IntentRejection = IntentRejection.create(0, command.actor, code)
			rejection.diagnostics = change.diagnostics
			result.rejections.append(rejection)
	var actions: Array[Dictionary] = _pending_boundary_actions.duplicate()
	_pending_boundary_actions.clear()
	for action: Dictionary in actions:
		var owner: ActorRef = action.actor
		var actor: Combatant = _find(owner)
		if int(action.generation) != _generation or actor == null or not actor.state.is_alive():
			boundary_action_completed.emit(int(action.action_id), null)
			continue
		var value: Variant = (action.callback as Callable).call()
		boundary_action_completed.emit(int(action.action_id), value)


func _phase_cooldowns_and_intents(result: StepResult) -> void:
	for id: int in _sorted_ids():
		var combatant: Combatant = _combatants[id]
		if combatant.is_alive():
			combatant.cooldown_ticks = maxi(0, combatant.cooldown_ticks - 1)
	if _sources.is_empty():
		return
	var view: SimulationSnapshot = snapshot()
	var query: ControllerTargetQuery = controller_query()
	for source: IntentSource in _sources:
		var batch: IntentBatch = source.produce(query, view)
		if batch == null:
			continue
		for move: MoveIntent in batch.moves:
			var move_code: StringName = submit_move(move)
			if move_code != &"":
				result.rejections.append(IntentRejection.create(0 if move == null else move.header.sequence, ActorRef.none() if move == null else move.header.actor, move_code))
		for attack: AttackIntent in batch.attacks:
			var attack_code: StringName = submit_attack(attack)
			if attack_code != &"":
				result.rejections.append(IntentRejection.create(0 if attack == null else attack.header.sequence, ActorRef.none() if attack == null else attack.header.actor, attack_code))

	query.close()


func _phase_deaths(result: StepResult) -> void:
	var states: Array[ActorCombatState] = []
	for id: int in _sorted_ids():
		states.append((_combatants[id] as Combatant).state)
	for death: DeathEvent in ActorCombatState.resolve_deaths(states, _tick, _next_event_id):
		result.events.append(SimEvent.create(SimEvent.ACTOR_DIED, death.event_id, death.tick, death.actor, ActorRef.none(), 0, _attempt_id, _character_id))
		_next_event_id = death.event_id + 1
		_combatants.erase(death.actor.actor_id)
		_last_sequence.erase(death.actor.actor_id)


func _check_intent(
	header: IntentHeader, kind: IntentHeader.Kind, payload: ValidationResult, needs_target: bool
) -> StringName:
	if not _running:
		return IntentRejection.NOT_RUNNING
	if header == null or not header.validate("intent", "header").is_valid():
		return IntentRejection.INVALID_HEADER
	if header.kind != kind:
		return IntentRejection.KIND_MISMATCH
	if not payload.is_valid():
		return IntentRejection.INVALID_PAYLOAD
	if header.actor.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	var actor: Combatant = _find(header.actor)
	if actor == null:
		return IntentRejection.UNKNOWN_ACTOR
	if not actor.is_alive():
		return IntentRejection.ACTOR_DEAD
	if needs_target:
		if header.target.is_none():
			return IntentRejection.NO_TARGET
		if header.target.generation != _generation:
			return IntentRejection.TARGET_STALE
		var target: Combatant = _find(header.target)
		if target == null:
			return IntentRejection.TARGET_MISSING
		if not target.is_alive():
			return IntentRejection.TARGET_DEAD
	if header.sequence <= int(_last_sequence.get(header.actor.actor_id, -1)):
		return IntentRejection.DUPLICATE_SEQUENCE
	if _has_pending(header.actor.actor_id, kind):
		return IntentRejection.DUPLICATE_INTENT
	return &""


func _has_pending(actor_id: int, kind: IntentHeader.Kind) -> bool:
	if kind == IntentHeader.Kind.MOVE:
		for move: MoveIntent in _pending_moves:
			if move.header.actor.actor_id == actor_id:
				return true
	else:
		for attack: AttackIntent in _pending_attacks:
			if attack.header.actor.actor_id == actor_id:
				return true
	return false


func _record_sequence(header: IntentHeader) -> void:
	_last_sequence[header.actor.actor_id] = header.sequence


func _move_needs_target(intent: MoveIntent) -> bool:
	return intent.mode == MoveIntent.Mode.TOWARD_TARGET


func _find(ref: ActorRef) -> Combatant:
	if ref == null:
		return null
	var combatant: Combatant = _combatants.get(ref.actor_id)
	if combatant == null or combatant.actor().generation != ref.generation:
		return null
	return combatant


func _sorted_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in _combatants:
		ids.append(id)
	ids.sort()
	return ids


static func _move_before(a: MoveIntent, b: MoveIntent) -> bool:
	if a.header.actor.actor_id != b.header.actor.actor_id:
		return a.header.actor.actor_id < b.header.actor.actor_id
	return a.header.sequence < b.header.sequence


static func _attack_before(a: AttackIntent, b: AttackIntent) -> bool:
	if a.header.actor.actor_id != b.header.actor.actor_id:
		return a.header.actor.actor_id < b.header.actor.actor_id
	return a.header.sequence < b.header.sequence
