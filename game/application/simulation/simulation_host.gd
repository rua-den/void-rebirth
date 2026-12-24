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


class W2KillCandidate extends RefCounted:
	var impact: ActionImpact
	var hit_event_id: int


var _running: bool = false
var _dispatch_depth: int = 0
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
# Actor-id sets mirroring the two queues so duplicate-intent checks stay O(1) per submit.
var _pending_move_actors: Dictionary[int, bool] = {}
var _pending_attack_actors: Dictionary[int, bool] = {}
# Ascending actor ids; rebuilt as a fresh array whenever membership changes.
var _sorted_ids_cache: Array[int] = []
var _sorted_ids_dirty: bool = true
var _pending_stat_changes: Array[StatChangeCommand] = []
var _pending_boundary_actions: Array[Dictionary] = []
var _sources: Array[IntentSource] = []
# Attempt-wide contract: legacy AttackPhase and typed scheduler/delivery are mutually exclusive.
var _typed_attempt: bool = false
var _scheduler: ActionScheduler
var _delivery: ActionDelivery
var _bound_actions: Dictionary = {}
var _normal_actions: Dictionary = {}
var _persistent_rows: Dictionary = {}  # actor id -> typed rows kept across stat changes
var _weapon_boundary: Dictionary = {}  # current trusted phase-0 callback only
# V101-D53. Both are empty, and cost nothing per tick, until a status is authored.
var _statuses: Dictionary = {}  # actor id -> ActorStatuses
var _landed_statuses: Array[Dictionary] = []  # this tick's applications, merged next tick
# Opt-in auto-cast (weapon active and class slots): one trusted player and a gate that reads only deterministic
# application state (run phase) at the tick boundary. Never persisted, never a timer.
var _autocast_actor: ActorRef
var _autocast_gate: Callable = Callable()
var _autocast_hold_since: int = -1
var _autocast_hold_action: StringName = &""  # bound active the hold timer belongs to
# Bounded one-player witness, never a second actor or retained action entry.
var _retired_w2_player: RetiredW2PlayerStep
var _retired_w2_step: StepResult
# A single trusted source per attempt. Ambiguous admitted player identity
# disables the proof only; it never changes combat or actor lifecycle.
var _w2_origin_player_id := 0
var _w2_lethal_result: StepResult
var _w2_lethal_origins: Dictionary[int, W2LethalOriginStep] = {}


## Starts a new generation. Generations must strictly increase across starts of one host so an
## old command can never match a new run. Any running generation is stopped first.
func start(generation: int, diagnostics: ValidationResult, attempt_identity: int = -1, character_identity: StringName = &"", typed_attempt: bool = false) -> bool:
	if weapon_rebind_in_progress():
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "generation", "A prepared weapon transaction holds this attempt.")
		return false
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
	_typed_attempt = typed_attempt
	if _typed_attempt:
		_scheduler = ActionScheduler.create(_generation, _attempt_id)
		_delivery = ActionDelivery.create(_generation, _attempt_id)
	_running = true
	return true


## Invalidates the generation: actors, pending intents/commands, controllers, delivered-hit keys
## and `stepped` subscriptions are dropped. Idempotent.
## WARNING: ALL `stepped` connections are disconnected, including long-lived ones (a HUD).
## Composition (F04/F15) must re-subscribe after every start() (each Retry/new generation).
func stop() -> void:
	if weapon_rebind_in_progress():
		return
	_dispatch_depth += 1
	_running = false
	_clear_retired_w2_player()
	_clear_w2_lethal_origins()
	_w2_origin_player_id = 0
	_weapon_boundary.clear()
	_autocast_actor = null
	_autocast_gate = Callable()
	_autocast_hold_since = -1
	for action: Dictionary in _pending_boundary_actions:
		boundary_action_completed.emit(int(action.action_id), null)
	_combatants.clear()
	_sorted_ids_dirty = true
	_last_sequence.clear()
	_delivered_hit_keys.clear()
	_pending_moves.clear()
	_pending_attacks.clear()
	_pending_move_actors.clear()
	_pending_attack_actors.clear()
	_pending_stat_changes.clear()
	_pending_boundary_actions.clear()
	_sources.clear()
	_bound_actions.clear()
	_normal_actions.clear()
	_persistent_rows.clear()
	_statuses.clear()
	_landed_statuses.clear()
	_scheduler = null
	_delivery = null
	_typed_attempt = false
	for connection: Dictionary in stepped.get_connections():
		stepped.disconnect(connection["callable"] as Callable)
	_dispatch_depth -= 1


## Sizes of per-generation bookkeeping, for boundedness tests.
func bookkeeping_sizes() -> Dictionary:
	return {
		"delivered_hit_keys": _delivered_hit_keys.size(),
		"typed_release_sources": _delivery.retained_source_count() if _delivery != null else 0,
		"typed_flights": _delivery.flight_count() if _delivery != null else 0,
		"last_sequence": _last_sequence.size(),
		"pending": _pending_moves.size() + _pending_attacks.size() + _pending_stat_changes.size() + _pending_boundary_actions.size(),
	}


func is_running() -> bool:
	return _running


## Synchronous stepped listeners include the application's phase 5 and
## publication. The host is likewise not quiescent during stop callbacks.
func is_quiescent() -> bool:
	return _dispatch_depth == 0


func generation() -> int:
	return _generation


func attempt_id() -> int:
	return _attempt_id


## Read-only actor state access for application transactions; stale references resolve to null.
func actor_state(actor: ActorRef) -> ActorCombatState:
	var combatant: Combatant = _find(actor)
	return null if combatant == null else combatant.state


## Single detached actor view, with the same generation scope as a full snapshot.
func actor_snapshot(actor: ActorRef) -> CombatantSnapshot:
	var combatant: Combatant = _find(actor)
	return null if combatant == null else CombatantSnapshot.from_combatant(combatant)


## Read-only authoritative heading for domain consumers. Presentation does not use this
## method as a movement authority.
func actor_facing(actor: ActorRef) -> Vector2:
	var combatant: Combatant = _find(actor)
	return Vector2.ZERO if combatant == null else combatant.facing


## Detached statuses of an actor as of the last step: status id -> {magnitude_bps,
## expires_tick (last active tick)}. A status landed on that step appears on the next one.
func actor_statuses(actor: ActorRef) -> Dictionary:
	var statuses: ActorStatuses = null if _find(actor) == null else _statuses.get(actor.actor_id)
	return {} if statuses == null else statuses.describe()


## Counts registered team members without sorting or copying their simulation state.
func actor_count(team: Combatant.Team) -> int:
	var count: int = 0
	for id: int in _combatants:
		var combatant: Combatant = _combatants[id]
		if combatant.team == team:
			count += 1
	return count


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
	if spawn.effective_primary != null and (not _typed_attempt or spawn.team != Combatant.Team.PLAYER):
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "effective_primary",
			"Effective-primary admission is reserved for trusted typed player spawns.")
		return null
	if spawn.w2_mastery != null and (not _typed_attempt or not V101ItemTemplate.valid_id(_character_id)
			or spawn.character_id != _character_id):
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "w2_mastery",
			"Mastery requires the trusted current typed player character.")
		return null
	if not spawn.persistent_contributions.is_empty() and (not _typed_attempt or spawn.team != Combatant.Team.ENEMY):
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "persistent_contributions",
			"Persistent rows are reserved for typed enemy spawns.")
		return null
	if (spawn.lifesteal_bps != 0 or spawn.death_action != null) and (not _typed_attempt
			or spawn.lifesteal_bps < 0 or spawn.lifesteal_bps > StatRegistry.BPS
			or (spawn.death_action != null and (spawn.death_action.area_shape == null
				or not spawn.death_action.impact_offsets.is_empty()
				or not spawn.death_action.validate().is_valid()))):
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "on_hit_or_death",
			"Lifesteal and death impacts are reserved for valid typed spawns.")
		return null
	var ref: ActorRef = ActorRef.create(_generation, _next_actor_id)
	var definitions: Dictionary = {}
	var state: ActorCombatState
	if _typed_attempt:
		definitions = _validate_bound_actions(spawn, diagnostics)
		if not diagnostics.is_valid():
			return null
		var bound_normal: ActionDef = definitions[spawn.normal_action_id]
		if spawn.effective_primary != null and spawn.effective_primary.family_id() != bound_normal.origin_family_id:
			diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "effective_primary",
				"Effective-primary family must match the admitted normal action.")
			return null
		state = ActorCombatState.create_v101(ref, spawn.profile, spawn.level,
			spawn.typed_contributions + spawn.persistent_contributions,
			diagnostics, spawn.effective_primary, spawn.w2_mastery)
		if state != null and not state.configure_frontal_reduction(spawn.frontal_reduction_bps,
				spawn.frontal_arc_degrees, spawn.frontal_arc_inclusive, diagnostics):
			return null
	else:
		if not spawn.action_definitions.is_empty() or not spawn.typed_contributions.is_empty() or spawn.frontal_reduction_bps != 0 or spawn.turn_rate_degrees_per_second != 0.0:
			diagnostics.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "spawn", "Typed spawn cannot enter a legacy attempt.")
			return null
		state = ActorCombatState.create(ref, spawn.profile, spawn.level, spawn.contributions, diagnostics)
	if state == null:
		return null
	var combatant := Combatant.new()
	if spawn.turn_rate_degrees_per_second > 0.0:
		combatant.turn_cap_radians = deg_to_rad(spawn.turn_rate_degrees_per_second) / float(CombatConstants.TICK_RATE)
	combatant.state = state
	combatant.team = spawn.team
	combatant.definition_id = spawn.definition_id
	combatant.character_id = spawn.character_id
	combatant.elite_affix = spawn.elite_affix
	combatant.lifesteal_bps = spawn.lifesteal_bps
	combatant.death_action = spawn.death_action.duplicate_def() if spawn.death_action != null else null
	combatant.position = spawn.position
	combatant.radius = spawn.radius
	combatant.move_speed = spawn.move_speed
	combatant.attack_range = spawn.attack_range
	combatant.attack_interval_ticks = spawn.attack_interval_ticks
	if _typed_attempt:
		_bound_actions[ref.actor_id] = definitions
		_normal_actions[ref.actor_id] = spawn.normal_action_id
		if not spawn.persistent_contributions.is_empty():
			var kept: Array[TypedStatContribution] = []
			for row: TypedStatContribution in spawn.persistent_contributions:
				kept.append(row.duplicate_contribution())
			_persistent_rows[ref.actor_id] = kept
		var normal: ActionDef = definitions[spawn.normal_action_id]
		combatant.move_speed = state.final_stats().move_speed
		combatant.attack_range = normal.range_units
	_combatants[_next_actor_id] = combatant
	_sorted_ids_dirty = true
	_next_actor_id += 1
	if (_typed_attempt and spawn.team == Combatant.Team.PLAYER and spawn.effective_primary != null
			and _character_id != &"" and spawn.character_id == _character_id
			and _bound_primary_weapon_active(combatant, ref.actor_id) != null):
		_w2_origin_player_id = ref.actor_id if _w2_origin_player_id == 0 else -1
	return ref.duplicate_ref()


## Only trusted spawn composition supplies the allowed action catalog. The host
## stores detached values and resolves intent IDs inside this actor's binding.
func _validate_bound_actions(spawn: ActorSpawn, diag: ValidationResult) -> Dictionary:
	if not spawn.contributions.is_empty():
		diag.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "spawn", "Legacy contributions in typed attempt.")
		return {}
	return _detach_bound_actions(spawn.action_definitions, spawn.normal_action_id, spawn.team, diag)


func _detach_bound_actions(actions: Array[ActionDef], normal_id: StringName, team: Combatant.Team,
		diag: ValidationResult) -> Dictionary:
	var definitions: Dictionary = {}
	for def: ActionDef in actions:
		if def == null or definitions.has(def.action_id):
			diag.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "actions", "Null or duplicate action.")
			return {}
		var bound := def.duplicate_def()
		# V101-D52: a player's caster-centred area is gated by its shape, not an authored range.
		if team == Combatant.Team.PLAYER and bound.area_shape != null and bound.area_center_source:
			bound.range_units = bound.area_reach_units()
		diag.merge(bound.validate())
		definitions[def.action_id] = bound
	var normal: ActionDef = definitions.get(normal_id)
	if normal == null or normal.category != ActionDef.NORMAL:
		diag.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "actions", "Bound normal action required.")
		return {}
	for def: ActionDef in definitions.values():
		if def.category != ActionDef.CLASS_ACTIVE and def.origin_family_id != normal.origin_family_id:
			diag.add(IntentRejection.INVALID_PAYLOAD, "simulation_host", "actions", "Weapon family differs from bound normal.")
			return {}
	return definitions


## Removes an actor without a death event or rewards (for example boss-wave cleanup, D01).
func remove_actor(ref: ActorRef) -> bool:
	if _weapon_writer_holds_actor(ref):
		return false
	var combatant: Combatant = _find(ref)
	if combatant == null:
		return false
	_combatants.erase(ref.actor_id)
	_sorted_ids_dirty = true
	_last_sequence.erase(ref.actor_id)
	_forget_typed_actor(ref)
	return true


## Application phase-5 heal hook (D01). In a prepared, active Weapon callback
## the protected actor's already previewed HP must not change before commit.
func heal_actor(ref: ActorRef, amount: int) -> int:
	if _weapon_writer_holds_actor(ref):
		return 0
	var combatant: Combatant = _find(ref)
	if combatant == null:
		return 0
	return combatant.state.heal(amount)


## Updates enemy movement and attack cadence at the D15-j enrage transition.
func set_actor_combat_params(ref: ActorRef, move_speed: float, attack_interval_ticks: int) -> bool:
	var combatant: Combatant = _find(ref)
	if combatant == null or _typed_attempt or not is_finite(move_speed) or move_speed < 0.0 or attack_interval_ticks < 1:
		return false
	combatant.move_speed = move_speed
	combatant.attack_interval_ticks = attack_interval_ticks
	return true


## Trusted application writers for a scripted encounter (boss phases). They change only
## the named actor's mitigation; HP stays with ActorCombatState and damage with delivery.
func set_actor_frontal_reduction(ref: ActorRef, reduction_bps: int, arc_degrees: float) -> bool:
	var combatant := _find(ref)
	if combatant == null or not _typed_attempt:
		return false
	return combatant.state.configure_frontal_reduction(reduction_bps, arc_degrees, true, ValidationResult.new())


func set_actor_damage_taken(ref: ActorRef, damage_taken_bps: int) -> bool:
	var combatant := _find(ref)
	if (combatant == null or not _typed_attempt or damage_taken_bps < StatRegistry.BPS
			or damage_taken_bps > 2 * StatRegistry.BPS):
		return false
	combatant.damage_taken_bps = damage_taken_bps
	return true


## Trusted application request for a bound non-normal action of an enemy (a scripted boss
## ability). Same scheduler path as any action; no controller sequence is consumed.
func request_scripted_action(actor: ActorRef, target: ActorRef, action_id: StringName) -> StringName:
	if not _running or not _typed_attempt:
		return IntentRejection.NOT_RUNNING
	var combatant := _find(actor)
	if combatant == null or combatant.team != Combatant.Team.ENEMY:
		return IntentRejection.UNKNOWN_ACTOR
	var def: ActionDef = _bound_actions.get(actor.actor_id, {}).get(action_id)
	if def == null or def.category == ActionDef.NORMAL or target == null:
		return IntentRejection.INVALID_PAYLOAD
	return _scheduler.submit(actor, target, def)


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
			var cast_reach := combatant.attack_range if policy.include_typed_reach and combatant.state.uses_typed_stats() else -1.0
			eligible = TargetSelector.eligible_within_leash(policy.center, policy.leash_limit, candidates,
				combatant.position, cast_reach)
		TargetPolicy.Mode.REACH:
			eligible = TargetSelector.eligible_within_reach(combatant.position, combatant.attack_range, candidates, combatant.state.uses_typed_stats())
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
	_pending_move_actors[intent.header.actor.actor_id] = true
	return &""


func submit_attack(intent: AttackIntent) -> StringName:
	if intent == null:
		return IntentRejection.INVALID_HEADER
	var code: StringName = _check_intent(intent.header, IntentHeader.Kind.ATTACK, ValidationResult.new(), true)
	if code != &"":
		return code
	if _typed_attempt:
		var actor_id := intent.header.actor.actor_id
		var definitions: Dictionary = _bound_actions.get(actor_id, {})
		var action_id := intent.action_id if intent.action_id != &"" else StringName(_normal_actions.get(actor_id, &""))
		var def: ActionDef = definitions.get(action_id)
		if def == null:
			return IntentRejection.INVALID_PAYLOAD
		var queued := _scheduler.submit(intent.header.actor, intent.header.target, def)
		if queued != &"":
			return queued
	else:
		if intent.action_id != &"":
			return IntentRejection.INVALID_PAYLOAD
		_pending_attacks.append(intent)
		_pending_attack_actors[intent.header.actor.actor_id] = true
	_record_sequence(intent.header)
	return &""


## Read-only tick-based authority for the explicitly opted-in equipped active.
## No target acquisition, UI countdown, controller sequence, or new timer.
func equipped_weapon_active_status(actor: ActorRef) -> Dictionary:
	var def := _primary_bound_weapon_active(actor)
	if def == null:
		return {}
	var ticks := maxi(0, _scheduler.cooldown_ready_tick(actor, def.cooldown_group) - _tick)
	return {"family": def.origin_family_id, "action_id": def.action_id, "remaining_ticks": ticks,
		"ready": ticks == 0 and not _scheduler.is_stunned(actor, _tick) and _weapon_active_target_status(_find(actor), def) == &""}


## Trusted application request. The player chooses whether to request the
## equipped skill, not the definition, victim, timing, or controller sequence.
func request_equipped_weapon_active(actor: ActorRef) -> StringName:
	if not is_quiescent() or weapon_rebind_in_progress():
		return IntentRejection.NOT_RUNNING
	return _queue_equipped_weapon_active(actor)


## Opts one typed player into automatic casting of class slots and the weapon active. `gate` is evaluated at the
## tick boundary (phase 1, before the controllers) and must read only simulation-derived state.
## Pass an empty Callable to disable. Only registered class slots and the committed equipped
## weapon active are ever cast.
func set_weapon_active_autocast(actor: ActorRef, gate: Callable) -> bool:
	if not _running or not _typed_attempt or actor == null or actor.is_none() or _find(actor) == null:
		return false
	if not gate.is_valid():
		_autocast_actor = null
		_autocast_gate = Callable()
		_autocast_hold_since = -1
		return true
	_autocast_actor = actor.duplicate_ref()
	_autocast_gate = gate
	_autocast_hold_since = -1
	return true


func _queue_equipped_weapon_active(actor: ActorRef) -> StringName:
	var def := _primary_bound_weapon_active(actor)
	if def == null:
		return IntentRejection.INVALID_PAYLOAD
	if _scheduler.cooldown_ready_tick(actor, def.cooldown_group) > _tick:
		return IntentRejection.ON_COOLDOWN
	var combatant := _find(actor)
	var code := _weapon_active_target_status(combatant, def)
	if code != &"":
		return code
	# Acceptance means one pending scheduler request, not a committed cast. V101-D68: the press
	# replaces an unstarted auto-cast request; after a manual or controller request it is QUEUE_FULL.
	return _scheduler.submit_over_auto(actor, combatant.target, def)


## Phase 1, before the controllers. V101-D63: class slot 1, slot 2, then the weapon active; at
## most one request. A slot request that has not started yet is taken back and chosen again,
## so the victim check reads the positions of the tick it starts on.
func _autocast_actives() -> void:
	if _autocast_actor == null or not _autocast_gate.is_valid() or not _typed_attempt:
		return
	var slotted := _scheduler.has_class_slots(_autocast_actor)
	if slotted:
		_scheduler.withdraw_auto(_autocast_actor, ActionDef.CLASS_ACTIVE)
	if not bool(_autocast_gate.call()):
		# Pause/intermission/not WAVE: a stale hold must not carry into the next wave.
		_autocast_hold_since = -1
		return
	if slotted and _autocast_class_active():
		return
	_autocast_equipped_weapon_active()


## True when a slot can cast: it takes the pending request, over an unstarted auto-cast weapon
## active too. A slot that cannot cast is skipped, and nothing is saved up for it.
func _autocast_class_active() -> bool:
	var source := _find(_autocast_actor)
	if source == null or not source.is_alive() or _scheduler.is_stunned(_autocast_actor, _tick):
		return false
	var slots: Array[ActionDef] = []
	for id: StringName in _scheduler.class_slots(_autocast_actor):
		var def: ActionDef = _bound_actions[_autocast_actor.actor_id][id]
		if _class_action_affordable(_autocast_actor, def):
			slots.append(def)
	if slots.is_empty():
		return false
	var pick := ClassAutoCastPolicy.choose(slots, source, _living_target(source), _living_hostiles(source))
	if pick.is_empty():
		return false
	_scheduler.withdraw_auto(_autocast_actor, ActionDef.WEAPON_ACTIVE)
	_scheduler.submit_auto(_autocast_actor, pick.target, pick.def)
	return true


func _class_action_affordable(actor: ActorRef, def: ActionDef) -> bool:
	return (_scheduler.cooldown_ready_tick(actor, def.cooldown_group) <= _tick
		and _scheduler.resource_amount(actor) >= def.resource_cost)


func _living_target(source: Combatant) -> Combatant:
	var target := _find(source.target)
	return target if target != null and target.team != source.team and target.is_alive() else null


func _living_hostiles(source: Combatant) -> Array[Combatant]:
	var hostiles: Array[Combatant] = []
	for id: int in _sorted_ids():
		var body: Combatant = _combatants[id]
		if body.team != source.team and body.is_alive():
			hostiles.append(body)
	return hostiles


## Read-only, one detached row per class slot in slot order; empty without slots.
## {skill_id (the action id), cost_x100, cooldown_remaining, cooldown_total, ready}; times are
## ticks. `ready` means the auto-caster could request it now, apart from the gate.
func class_action_status(actor: ActorRef) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not _running or not _typed_attempt:
		return rows
	var source := _find(actor)
	if source == null or not source.is_alive():
		return rows
	for id: StringName in _scheduler.class_slots(actor):
		var def: ActionDef = _bound_actions[actor.actor_id][id]
		var remaining := maxi(0, _scheduler.cooldown_ready_tick(actor, def.cooldown_group) - _tick)
		var total := ActionTiming.cooldown_ticks(def.cooldown_ticks, source.state.combat_stats().cooldown_reduction)
		var row := {"skill_id": id, "cost_x100": def.resource_cost, "cooldown_remaining": remaining,
			"cooldown_total": maxi(total, remaining),
			"ready": (_class_action_affordable(actor, def) and not _scheduler.is_stunned(actor, _tick)
				and ClassAutoCastPolicy.pick_target(def, source, _living_target(source),
					_living_hostiles(source)) != null)}
		row.make_read_only()
		rows.append(row)
	return rows


## A silent best-effort submit through the same scheduler path as the manual
## request: it never cancels an in-flight action (the pending request starts at the existing
## action boundary) and records no rejection, so ineligible ticks leave traces unchanged.
func _autocast_equipped_weapon_active() -> void:
	var def := _primary_bound_weapon_active(_autocast_actor)
	if def == null or _scheduler.cooldown_ready_tick(_autocast_actor, def.cooldown_group) > _tick:
		_autocast_hold_since = -1
		return
	if _autocast_hold_action != def.action_id:
		# Weapon swap/rebind: the hold belongs to the previous active.
		_autocast_hold_action = def.action_id
		_autocast_hold_since = -1
	var source := _find(_autocast_actor)
	# The controller's acquired target stays the precondition (as in the baseline); the policy may only
	# redirect the cast to a better in-range hostile.
	if source.target == null or source.target.is_none():
		_autocast_hold_since = -1
		return
	var pick := AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(def.origin_family_id), source.target,
		_autocast_rows(source), 0 if _autocast_hold_since < 0 else _tick - _autocast_hold_since)
	if bool(pick.hold):
		if _autocast_hold_since < 0:
			_autocast_hold_since = _tick
		return
	var target: ActorRef = pick.target
	if target == null:
		_autocast_hold_since = -1
		return
	# Same scheduler path as the manual request; the policy only picked the victim.
	var capped := _autocast_hold_since >= 0 and _tick - _autocast_hold_since \
		>= int(AutoSkillPolicy.rule_for(def.origin_family_id).hold_cap_ticks)
	var code := _scheduler.submit_auto(_autocast_actor, target, def)
	# A rejected cap cast (queue full, cancel denied) keeps the timer so the cast retries next tick.
	if code == &"" or not capped:
		_autocast_hold_since = -1


## In-range living hostiles of the auto-casting actor, ascending actor id, with the equipped normal's
## damage against each (authoritative pre-DEF capture, then the victim's DEF; integer, deterministic).
func _autocast_rows(source: Combatant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var def := _primary_bound_weapon_active(source.actor())
	var normal: ActionDef = _bound_actions.get(source.actor_id(), {}).get(_normal_actions.get(source.actor_id(), &""))
	if def == null or normal == null:
		return rows
	var total := ActionDamageMath.capture_authoritative_total(normal, source.state.final_stats(),
		source.state.effective_primary_snapshot()) if normal.uses_pre_defense_math() else -1
	for id: int in _sorted_ids():
		var victim: Combatant = _combatants[id]
		if victim.team == source.team or not victim.is_alive() \
				or not TargetSelector.within_reach(source.position, victim.position, def.range_units):
			continue
		var stats := victim.state.combat_stats()
		var defense := stats.magic_def if normal.damage_channel == DamageRequest.MAGIC else stats.physical_def
		var hit := 0
		if total != ActionDamageMath.INVALID_TOTAL and normal.uses_pre_defense_math():
			hit = DamageFormula.compute(total, defense)
		elif not normal.uses_pre_defense_math():
			var own := source.state.final_stats()
			hit = DamageFormula.compute(own.magic_atk if normal.damage_channel == DamageRequest.MAGIC
				else own.physical_atk, defense, normal.coefficient_bps)
		rows.append({"ref": victim.actor(), "hp": victim.state.hp(), "dist": source.position.distance_to(victim.position),
			"boss": AutoSkillPolicy.is_boss(victim.definition_id), "hit": hit})
	return rows


func _primary_bound_weapon_active(actor: ActorRef) -> ActionDef:
	if not _running or not _typed_attempt or actor == null:
		return null
	var combatant := _find(actor)
	if combatant == null or not combatant.is_alive() or combatant.team != Combatant.Team.PLAYER:
		return null
	return _bound_primary_weapon_active(combatant, actor.actor_id)


func _bound_primary_weapon_active(combatant: Combatant, actor_id: int) -> ActionDef:
	var defs: Dictionary = _bound_actions.get(actor_id, {})
	var normal: ActionDef = defs.get(_normal_actions.get(actor_id, &""))
	var primary := combatant.state.effective_primary_snapshot()
	if normal == null or primary == null or primary.family_id() != normal.origin_family_id:
		return null
	var active: ActionDef
	for def: ActionDef in defs.values():
		if def.category != ActionDef.WEAPON_ACTIVE:
			continue
		if active != null or def.origin_family_id != primary.family_id():
			return null
		active = def
	return active


func _weapon_active_target_status(source: Combatant, def: ActionDef) -> StringName:
	if source.target == null or source.target.is_none():
		return IntentRejection.NO_TARGET
	var victim := _find(source.target)
	if victim == null:
		return IntentRejection.TARGET_MISSING
	if not victim.is_alive():
		return IntentRejection.TARGET_DEAD
	if victim.team == source.team:
		return IntentRejection.TARGET_FRIENDLY
	if not TargetSelector.within_reach(source.position, victim.position, def.range_units):
		return IntentRejection.OUT_OF_REACH
	return &""


func cancel_action(actor: ActorRef) -> StringName:
	if not _running or not _typed_attempt:
		return IntentRejection.NOT_RUNNING
	if _find(actor) == null:
		return IntentRejection.UNKNOWN_ACTOR
	return _scheduler.cancel(actor, _tick)


## Trusted attempt setup only; class skill IDs must already be present in the
## actor's detached spawn binding. A resource rule adds combat generation.
func register_class_actions(actor: ActorRef, rank_id: StringName, action_ids: Array[StringName],
		resource_id: StringName, capacity: int, initial: int, regen_amount: int, interval_ticks: int,
		rule: ClassResourceRule = null) -> bool:
	if not _running or not _typed_attempt or _find(actor) == null:
		return false
	var definitions: Dictionary = _bound_actions.get(actor.actor_id, {})
	for id: StringName in action_ids:
		var def: ActionDef = definitions.get(id)
		if def == null or def.category != ActionDef.CLASS_ACTIVE or def.resource_id != resource_id:
			return false
	return _scheduler.register_class_actions(actor, rank_id, action_ids, resource_id, capacity, initial,
		regen_amount, interval_ticks, rule)


## Read-only class pool amount of a registered actor, -1 without one.
func class_resource_amount(actor: ActorRef) -> int:
	return _scheduler.resource_amount(actor) if _running and _typed_attempt else -1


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
	if _typed_attempt:
		return IntentRejection.INVALID_PAYLOAD
	var command := StatChangeCommand.new()
	command.actor = actor.duplicate_ref()
	command.level = level
	for contribution: StatContribution in contributions:
		command.contributions.append(contribution.duplicate_contribution())
	_pending_stat_changes.append(command)
	return &""


## Typed stats and an optional enemy normal cadence commit together in phase 0.
## Already-submitted/started actions keep their detached definitions and timings.
func queue_stat_change_v101(actor: ActorRef, level: int,
		contributions: Array[TypedStatContribution], normal_cadence_ticks: int = 0) -> StringName:
	if not _running:
		return IntentRejection.NOT_RUNNING
	if actor == null or actor.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	var combatant := _find(actor)
	if combatant == null:
		return IntentRejection.UNKNOWN_ACTOR
	if not _typed_attempt:
		return IntentRejection.INVALID_PAYLOAD
	var command := StatChangeCommand.new()
	command.actor = actor.duplicate_ref()
	command.level = level
	for contribution: TypedStatContribution in contributions:
		if contribution == null:
			return IntentRejection.INVALID_PAYLOAD
		command.typed_contributions.append(contribution.duplicate_contribution())
	if normal_cadence_ticks != 0:
		if normal_cadence_ticks < 1 or combatant.team != Combatant.Team.ENEMY:
			return IntentRejection.INVALID_PAYLOAD
		var definitions: Dictionary = _bound_actions[actor.actor_id]
		var current: ActionDef = definitions[_normal_actions[actor.actor_id]]
		var replacement := current.duplicate_def()
		replacement.cooldown_ticks = normal_cadence_ticks
		# A short authored recovery stays short; a full-interval one follows the cadence.
		replacement.recovery_ticks = mini(current.recovery_ticks, normal_cadence_ticks - replacement.windup_ticks)
		if not replacement.validate().is_valid():
			return IntentRejection.INVALID_PAYLOAD
		command.typed_normal_action = replacement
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


## Only the running actor's trusted boundary callback may stage a weapon
## binding, never a controller intent, completion listener or external caller.
func can_prepare_weapon_rebind(actor: ActorRef) -> bool:
	return not _weapon_boundary.has("token") and _can_rebind_weapon_at_boundary(actor)


func _can_rebind_weapon_at_boundary(actor: ActorRef) -> bool:
	if not _running or not _typed_attempt or _dispatch_depth != 1 or _weapon_boundary.is_empty() or actor == null:
		return false
	var owner: ActorRef = _weapon_boundary.actor
	if not owner.equals(actor) or _weapon_boundary.attempt != _attempt_id or _weapon_boundary.tick != _tick:
		return false
	var combatant := _find(actor)  # validates current generation and lifetime
	return (combatant != null and combatant.team == Combatant.Team.PLAYER and combatant.is_alive()
		and _scheduler.can_rebind_weapon(actor, _tick))


## Prepare once per callback. The token exposes no mutable definitions and can
## only be consumed before this exact callback returns.
func prepare_weapon_rebind(actor: ActorRef, actions: Array[ActionDef], normal_id: StringName,
		keep_binding: bool = false, paired_primary: EffectivePrimarySnapshot = null,
		paired_stats: StatBlock = null, paired_mastery: W2MasteryCombatStamp = null) -> RefCounted:
	if not can_prepare_weapon_rebind(actor):
		return null
	var diag := ValidationResult.new()
	var detached := _detach_bound_actions(actions, normal_id, Combatant.Team.PLAYER, diag)
	if not diag.is_valid():
		return null
	var installed: Dictionary = _bound_actions[actor.actor_id]
	var current_normal: StringName = _normal_actions[actor.actor_id]
	var state := _find(actor).state
	if (paired_primary != null) != (paired_stats != null):
		return null
	if (state.mastery_combat_stamp() != null) != (paired_mastery != null):
		return null
	# The paired typed state preview/commit validates the exact proposed level;
	# a reward boundary can legally advance level before this ticket is spent.
	if paired_mastery != null and not paired_mastery.valid_for(paired_primary, V101WeaponMasteryRules.MAX_MASTERY_LEVEL):
		return null
	if paired_primary != null:
		var live_primary := state.effective_primary_snapshot()
		var original: ActionDef = installed[current_normal]
		var incoming: ActionDef = detached[normal_id]
		if (live_primary == null or live_primary.family_id() != original.origin_family_id
				or paired_primary.family_id() != incoming.origin_family_id
				or not paired_primary.validate().is_valid()):
			return null
	if not _carry_class_actions(detached, installed, normal_id):
		return null
	var lanes := _weapon_rebind_lanes(detached, normal_id)
	if lanes.is_empty() or lanes != _weapon_rebind_lanes(installed, current_normal):
		return null
	if keep_binding:
		if normal_id != current_normal:
			return null
		for id: StringName in detached:
			if not installed.has(id):
				return null
	var token := RefCounted.new()
	_weapon_boundary["token"] = token
	_weapon_boundary["actions"] = detached
	_weapon_boundary["normal_id"] = normal_id
	_weapon_boundary["keep_binding"] = keep_binding
	if paired_primary != null:
		_weapon_boundary["paired_primary"] = paired_primary.duplicate_snapshot()
		_weapon_boundary["paired_stats"] = paired_stats.duplicate_block()
	if paired_mastery != null:
		_weapon_boundary["paired_mastery"] = paired_mastery.duplicate_stamp()
	return token


## While a trusted synchronous writer holds this ticket, no public step or
## lifetime command may invalidate the already validated commit boundary.
func weapon_rebind_in_progress() -> bool:
	return _weapon_boundary.get("token") != null


func _weapon_writer_holds_actor(ref: ActorRef) -> bool:
	return weapon_rebind_in_progress() and (_weapon_boundary.actor as ActorRef).equals(ref)


func commit_weapon_rebind(actor: ActorRef, token: RefCounted) -> bool:
	if token == null or not _can_rebind_weapon_at_boundary(actor) or token != _weapon_boundary.get("token"):
		return false
	# All checks precede the first mutation. The host and scheduler stay in
	# the same tick/lifetime; old admitted flights own their detached data.
	var actor_state := _find(actor).state
	var live_primary := actor_state.effective_primary_snapshot()
	if live_primary != null:
		var staged: Dictionary = _weapon_boundary.actions
		var staged_normal: ActionDef = staged[_weapon_boundary.normal_id]
		if live_primary.family_id() != staged_normal.origin_family_id:
			return false
		var expected: EffectivePrimarySnapshot = _weapon_boundary.get("paired_primary")
		if expected != null:
			var expected_stats: StatBlock = _weapon_boundary.paired_stats
			if not actor_state.final_stats().equals(expected_stats):
				return false
			for id: StringName in AttributeAllocation.IDS:
				if live_primary.value_q(id) != expected.value_q(id):
					return false
	elif _weapon_boundary.has("paired_primary"):
		return false
	var expected_mastery: W2MasteryCombatStamp = _weapon_boundary.get("paired_mastery")
	if expected_mastery != null and not expected_mastery.equals(actor_state.mastery_combat_stamp()):
		return false
	if _weapon_boundary.keep_binding:
		# A different rolled item of the same authored family preserves the
		# exact binding, including any compatible unstarted request.
		_weapon_boundary["token"] = null
		return true
	var detached: Dictionary = _weapon_boundary.actions
	if not _scheduler.discard_unstarted_weapon_for_rebind(actor, _tick, detached):
		return false
	var normal: ActionDef = detached[_weapon_boundary.normal_id]
	_bound_actions[actor.actor_id] = detached
	_normal_actions[actor.actor_id] = normal.action_id
	_find(actor).attack_range = normal.range_units
	_weapon_boundary["token"] = null  # keep the slot spent until the callback exits
	return true


## V101-D64: class actives stay bound through a weapon swap. A caller may pass them recompiled
## for the incoming family (same id, cooldown group and resource); one it leaves out keeps its
## data under that family. A swap never adds a class action and refuses one compiled for
## another family, which would credit the wrong mastery.
func _carry_class_actions(incoming: Dictionary, installed: Dictionary, normal_id: StringName) -> bool:
	var family := (incoming[normal_id] as ActionDef).origin_family_id
	for def: ActionDef in incoming.values():
		if def.category != ActionDef.CLASS_ACTIVE:
			continue
		var current: ActionDef = installed.get(def.action_id)
		if (current == null or current.category != ActionDef.CLASS_ACTIVE or def.origin_family_id != family
				or current.cooldown_group != def.cooldown_group or current.resource_id != def.resource_id):
			return false
	for current: ActionDef in installed.values():
		if current.category != ActionDef.CLASS_ACTIVE:
			continue
		if not incoming.has(current.action_id):
			var carried := current.duplicate_def()
			carried.origin_family_id = family
			incoming[current.action_id] = carried
		elif (incoming[current.action_id] as ActionDef).category != ActionDef.CLASS_ACTIVE:
			return false
	return true


## The current narrow pilot can replace one normal and one weapon active.
## Refuse other catalogs rather than changing either category's ready-at history.
func _weapon_rebind_lanes(definitions: Dictionary, normal_id: StringName) -> Array[StringName]:
	var normal: ActionDef = definitions.get(normal_id)
	if normal == null or normal.category != ActionDef.NORMAL:
		return []
	var active: ActionDef
	var count := 0
	for def: ActionDef in definitions.values():
		if def.category == ActionDef.CLASS_ACTIVE:
			continue
		count += 1
		if def.category == ActionDef.WEAPON_ACTIVE:
			active = def
	if count != 2 or active == null or active.cooldown_group == normal.cooldown_group:
		return []
	return [normal.cooldown_group, active.cooldown_group]


func snapshot(include_projectile_visuals: bool = false) -> SimulationSnapshot:
	var result := SimulationSnapshot.new()
	result.generation = _generation
	result.tick = _tick
	result.running = _running
	if include_projectile_visuals and _typed_attempt:
		result.guided_projectiles = _delivery.guided_segments()
	for id: int in _sorted_ids():
		result.actors.append(CombatantSnapshot.from_combatant(_combatants[id]))
	return result


## Advances exactly one fixed tick (D11-a). Returns ran == false and mutates nothing when the
## host is not running.
func step() -> StepResult:
	var result := StepResult.new()
	if not _running or weapon_rebind_in_progress():
		return result
	_dispatch_depth += 1
	result.ran = true
	result.generation = _generation
	result.attempt_id = _attempt_id
	result.character_id = _character_id
	result.tick = _tick
	_phase_commands(result)
	_phase_statuses()
	_phase_cooldowns_and_intents(result)
	var moves: Array[MoveIntent] = _pending_moves.duplicate()
	var attacks: Array[AttackIntent] = _pending_attacks.duplicate()
	_pending_moves.clear()
	_pending_attacks.clear()
	_pending_move_actors.clear()
	_pending_attack_actors.clear()
	moves.sort_custom(_move_before)
	attacks.sort_custom(_attack_before)
	var action_diag := ValidationResult.new()
	var previous_centers: Dictionary[int, Vector2] = {}
	if _typed_attempt:
		for action: ActionInstance in _scheduler.take_cancelled():
			_emit_action_event(result, SimEvent.ACTION_CANCELLED, action)
		_scheduler.begin_tick(_tick, _combatants, action_diag)
		for action: ActionInstance in _scheduler.take_started():
			_emit_action_event(result, SimEvent.ACTION_STARTED, action)
		previous_centers = _delivery.centers_before_movement(_combatants)
	result.rejections.append_array(MovementPhase.apply(moves, _combatants))
	_advance_limited_facing()
	var lethal: Dictionary[int, W2KillCandidate] = {}
	if _typed_attempt:
		_phase_typed_impacts(result, action_diag, previous_centers, lethal)
	else:
		var attack_result: AttackPhaseResult = AttackPhase.resolve(attacks, _combatants, _tick, _delivered_hit_keys)
		result.rejections.append_array(attack_result.rejections)
		for hit: AttackHit in attack_result.hits:
			var attacker := _find(hit.attacker)
			var target := _find(hit.target)
			if attacker != null and target != null:
				attacker.update_facing(target.position - attacker.position)
			result.events.append(SimEvent.create(SimEvent.ATTACK_HIT, _next_event_id, _tick, hit.attacker, hit.target, hit.damage, _attempt_id, _character_id))
			_next_event_id += 1
		_delivered_hit_keys.clear()  # keys only guard repeats within one tick
	_phase_deaths(result, lethal)
	_tick += 1
	var outer_step := _dispatch_depth == 1
	if outer_step:
		if _retired_w2_player != null:
			_retired_w2_step = result
		if not _w2_lethal_origins.is_empty():
			_w2_lethal_result = result
	stepped.emit(result)
	if outer_step:
		_clear_retired_w2_player()
		_clear_w2_lethal_origins()
	_dispatch_depth -= 1
	return result


## After movement and before impacts, so damage reads this tick's facing.
func _advance_limited_facing() -> void:
	for id: int in _sorted_ids():
		(_combatants[id] as Combatant).advance_facing()


func _phase_typed_impacts(result: StepResult, diag: ValidationResult,
		previous_centers: Dictionary[int, Vector2], lethal: Dictionary[int, W2KillCandidate]) -> void:
	var releases := _scheduler.finish_tick(_tick, _combatants, diag)
	var outcomes := _scheduler.take_missed()
	outcomes.append_array(_delivery.advance(_tick, releases, _combatants, diag, previous_centers,
		_committed_normal_family))
	for action: ActionInstance in releases:
		if action.definition.delivery_kind != ActionDef.PROJECTILE:
			continue
		var trajectory := _delivery.admitted_trajectory(action)
		if not trajectory.is_empty():
			_emit_action_event(result, SimEvent.PROJECTILE_RELEASED, action).trajectory = trajectory
	outcomes.sort_custom(func(a: ActionImpact, b: ActionImpact) -> bool:
		if a.mastery_secondary != b.mastery_secondary:
			return not a.mastery_secondary
		if ActionInstance.before(a.action, b.action):
			return true
		if ActionInstance.before(b.action, a.action):
			return false
		return a.area_target_order < b.area_target_order)
	for outcome: ActionImpact in outcomes:
		if outcome.damage != null and outcome.damage.accepted:
			_emit_hit_event(result, outcome, lethal)
		else:
			var event := _emit_action_event(result, SimEvent.ACTION_MISSED, outcome.action)
			event.miss_reason = outcome.miss_reason if outcome.miss_reason != &"" else IntentRejection.INVALID_PAYLOAD
	_queue_statuses(outcomes)
	_queue_self_statuses(releases)
	var burns := _phase_burns(result, diag, lethal)
	_scheduler.generate_resources(_tick, outcomes, _combatants, burns)
	if not diag.is_valid():
		var rejection := IntentRejection.create(0, ActorRef.none(), IntentRejection.INVALID_PAYLOAD)
		rejection.diagnostics = diag
		result.rejections.append(rejection)


## V101-D53: a status landed by an accepted hit acts from the next tick. Mastery splash
## carries none. Bosses ignore Stun and take half Slow, rounded down.
@warning_ignore("integer_division")
func _queue_statuses(outcomes: Array[ActionImpact]) -> void:
	for outcome: ActionImpact in outcomes:
		if outcome.damage == null or not outcome.damage.accepted or outcome.mastery_secondary:
			continue
		var action := outcome.action
		var zone_pulse := action.area_zone != null and action.impact_index > 0
		var list := action.definition.area_zone_statuses if zone_pulse else action.definition.statuses
		if list.is_empty():
			continue
		var victim := _find(outcome.damage.target)
		if victim == null or not victim.is_alive():
			continue
		var boss := AreaCatalog.is_boss_id(victim.definition_id)
		for def: StatusDef in list:
			var magnitude := def.magnitude_bps
			if boss and def.status_id == StatusDef.STUN:
				continue
			if boss and def.status_id == StatusDef.SLOW:
				magnitude /= 2
				if magnitude == 0:
					continue
			var burning: ActionInstance = null
			if def.status_id == StatusDef.BURN:
				# Attribution and caster stats only; a pulse is no new flight, area or impact plan.
				burning = action.duplicate_instance()
				burning.target = victim.actor()
				burning.impact_ticks = []
				burning.area_telegraph = null
				burning.area_zone = null
			_landed_statuses.append({"actor_id": victim.actor_id(), "def": def, "magnitude": magnitude,
				"tick": _tick, "action": burning})


## V101-D62: a self-cast applies on its release tick and, like any status, acts from the next.
func _queue_self_statuses(releases: Array[ActionInstance]) -> void:
	for action: ActionInstance in releases:
		if action.definition.delivery_kind != ActionDef.SELF:
			continue
		for def: StatusDef in action.definition.statuses:
			_landed_statuses.append({"actor_id": action.source.actor_id, "def": def,
				"magnitude": def.magnitude_bps, "tick": _tick, "action": null})


## Start of tick: merge last tick's applications, expire, and refresh what changed.
func _phase_statuses() -> void:
	if _statuses.is_empty() and _landed_statuses.is_empty():
		return
	var changed: Dictionary[int, bool] = {}
	for row: Dictionary in _landed_statuses:
		var id: int = row.actor_id
		if not _statuses.has(id):
			_statuses[id] = ActorStatuses.new()
		(_statuses[id] as ActorStatuses).merge(row.def, row.magnitude, row.tick, row.action)
		changed[id] = true
	_landed_statuses.clear()
	for id: int in _statuses.keys():
		if (_statuses[id] as ActorStatuses).drop_expired(_tick):
			changed[id] = true
	for id: int in changed:
		var statuses: ActorStatuses = _statuses[id]
		var combatant: Combatant = _combatants[id]
		combatant.state.set_status_rows(statuses.stat_rows())
		if statuses.expires_tick(StatusDef.STUN) >= _tick:
			_scheduler.stun(combatant.actor(), statuses.expires_tick(StatusDef.STUN))
		if statuses.is_empty():
			_statuses.erase(id)


## Due Burn pulses, after this tick's impacts and in ascending actor id.
func _phase_burns(result: StepResult, diag: ValidationResult,
		lethal: Dictionary[int, W2KillCandidate]) -> Array[ActionImpact]:
	var due: Array[ActorStatuses.Entry] = []
	if not _statuses.is_empty():
		for id: int in _sorted_ids():
			var statuses: ActorStatuses = _statuses.get(id)
			var entry: ActorStatuses.Entry = null if statuses == null else statuses.take_burn_pulse(_tick)
			if entry != null:
				due.append(entry)
	if due.is_empty():
		return []
	var burns := _delivery.burn(_tick, due, _combatants, diag)
	for outcome: ActionImpact in burns:
		var event := _emit_hit_event(result, outcome, lethal)
		# Observers tell a pulse from the action's own contact by its delivery kind.
		event.delivery_kind = StatusDef.BURN
	return burns


func _emit_hit_event(result: StepResult, outcome: ActionImpact,
		lethal: Dictionary[int, W2KillCandidate]) -> SimEvent:
	var event := _emit_action_event(result, SimEvent.ATTACK_HIT, outcome.action, outcome.damage.damage)
	event.applied_damage = outcome.damage.applied
	event.killed = outcome.damage.killed
	event.mastery_secondary = outcome.mastery_secondary
	event.swept_target_center = outcome.swept_target_center
	if outcome.contact_target != null:
		event.other_actor = outcome.contact_target.duplicate_ref()
		event.projectile_contact_point = outcome.projectile_contact_point
	if _w2_origin_player_id > 0 and _dispatch_depth == 1 and event.killed:
		_capture_w2_lethal_impact(outcome, event.event_id, lethal)
	return event


## This is the host-authoritative committed normal binding, not the UI or a
## separately edited stat snapshot. Delivery asks only for opted-in impact.
func _committed_normal_family(actor: ActorRef) -> StringName:
	if _find(actor) == null:
		return &""
	var definitions: Dictionary = _bound_actions.get(actor.actor_id, {})
	var normal: ActionDef = definitions.get(_normal_actions.get(actor.actor_id, &""))
	return normal.origin_family_id if normal != null else &""


func _emit_action_event(result: StepResult, kind: StringName, action: ActionInstance, amount: int = 0) -> SimEvent:
	if kind == SimEvent.ACTION_STARTED:
		var attacker := _find(action.source)
		var target := _find(action.target)
		if attacker != null and target != null:
			attacker.update_facing(target.position - attacker.position)
	var event := SimEvent.create(kind, _next_event_id, _tick, action.source, action.target, amount, _attempt_id, _character_id)
	event.typed = true
	event.action_sequence = action.sequence
	if (not action.impact_ticks.is_empty() or action.area_telegraph != null) and kind in [SimEvent.PROJECTILE_RELEASED, SimEvent.ATTACK_HIT, SimEvent.ACTION_MISSED]:
		event.impact_index = action.impact_index
	event.action_def_id = action.definition.action_id
	event.origin_family_id = action.definition.origin_family_id
	event.action_category = action.definition.category
	event.delivery_kind = action.definition.delivery_kind
	if action.area_telegraph != null:
		event.area_telegraph_identity = action.area_telegraph.get_identity()
		event.area_warning_tick = action.area_telegraph.get_warning_tick()
		event.area_impact_tick = action.area_telegraph.get_impact_tick()
		if kind == SimEvent.ACTION_STARTED:
			event.area_shape = action.area_telegraph.get_shape()
	event.area_max_targets = action.area_max_targets
	event.area_detached = action.detached
	if action.area_telegraph != null and action.impact_index >= 0:
		event.area_pulse_index = action.impact_index
	event.start_tick = action.start_tick
	event.release_tick = action.release_tick
	event.end_tick = action.end_tick
	if (kind == SimEvent.ACTION_STARTED and action.definition.delivery_kind == ActionDef.MELEE
			and action.definition.stop_on_invalid_original_target and action.impact_ticks.size() > 1):
		event.planned_impact_ticks = action.impact_ticks.duplicate()
		event.planned_impact_ticks.make_read_only()
	result.events.append(event)
	_next_event_id += 1
	return event


func _forget_typed_actor(actor: ActorRef) -> void:
	if _typed_attempt:
		_scheduler.forget_actor(actor)
		_delivery.forget_source(actor)
		if _autocast_actor != null and _autocast_actor.equals(actor):
			_autocast_actor = null
			_autocast_gate = Callable()
			_autocast_hold_since = -1
		_bound_actions.erase(actor.actor_id)
		_normal_actions.erase(actor.actor_id)
		_persistent_rows.erase(actor.actor_id)
		_statuses.erase(actor.actor_id)
		for index: int in range(_landed_statuses.size() - 1, -1, -1):
			if _landed_statuses[index].actor_id == actor.actor_id:
				_landed_statuses.remove_at(index)


func _phase_commands(result: StepResult) -> void:
	var commands: Array[StatChangeCommand] = _pending_stat_changes.duplicate()
	_pending_stat_changes.clear()
	for command: StatChangeCommand in commands:
		var combatant: Combatant = _find(command.actor)
		if combatant == null:
			result.rejections.append(IntentRejection.create(0, command.actor, IntentRejection.UNKNOWN_ACTOR))
			continue
		var change: StatChangeResult
		if _typed_attempt:
			var rows: Array[TypedStatContribution] = command.typed_contributions.duplicate()
			rows.append_array(_persistent_rows.get(command.actor.actor_id, []))
			change = combatant.state.change_stat_inputs_v101(command.level, rows)
			if change.accepted and command.typed_normal_action != null:
				var definitions: Dictionary = _bound_actions[command.actor.actor_id]
				definitions[command.typed_normal_action.action_id] = command.typed_normal_action
		else:
			change = combatant.state.change_stat_inputs(command.level, command.contributions)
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
		if _typed_attempt and actor.team == Combatant.Team.PLAYER:
			_weapon_boundary = {"actor": owner, "attempt": _attempt_id, "tick": _tick}
		var value: Variant = (action.callback as Callable).call()
		_weapon_boundary.clear()
		boundary_action_completed.emit(int(action.action_id), value)


func _phase_cooldowns_and_intents(result: StepResult) -> void:
	for id: int in _sorted_ids():
		var combatant: Combatant = _combatants[id]
		if combatant.is_alive():
			if _typed_attempt:
				var definitions: Dictionary = _bound_actions[id]
				var normal: ActionDef = definitions[_normal_actions[id]]
				combatant.move_speed = combatant.state.final_stats().move_speed
				if not _statuses.is_empty() and _statuses.has(id):
					combatant.move_speed *= (_statuses[id] as ActorStatuses).move_speed_factor()
				combatant.cooldown_ticks = maxi(0, _scheduler.cooldown_ready_tick(combatant.actor(), normal.cooldown_group) - _tick)
			else:
				combatant.cooldown_ticks = maxi(0, combatant.cooldown_ticks - 1)
	# A ready equipped active takes the pending slot before the controllers can queue a new
	# normal, so the skill fires on the first eligible tick. It never cancels an in-flight action.
	_autocast_actives()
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
			if (attack_code == ActionScheduler.QUEUE_FULL and _scheduler.pending_category(attack.header.actor)
					in [ActionDef.WEAPON_ACTIVE, ActionDef.CLASS_ACTIVE]):
				continue  # the queued active owns the slot; the controller retries next tick
			if attack_code != &"":
				result.rejections.append(IntentRejection.create(0 if attack == null else attack.header.sequence, ActorRef.none() if attack == null else attack.header.actor, attack_code))

	query.close()


## Only the actual synchronous stepped subscriber can read this detached
## scalar proof. It is not stored in StepResult or accessible during teardown,
## a later step, or via a reconstructed StepResult with the same numbers.
func retired_w2_player_for_step(step_result: StepResult, player: ActorRef) -> RetiredW2PlayerStep:
	if (not _running or not _typed_attempt or _dispatch_depth != 1 or _retired_w2_player == null
			or step_result == null or step_result != _retired_w2_step or step_result.tick + 1 != _tick
			or step_result.generation != _generation or step_result.attempt_id != _attempt_id
			or step_result.character_id != _character_id or not _retired_w2_player.matches(step_result, player)
			or _find(player) != null):
		return null
	return _retired_w2_player.duplicate_witness()


func _clear_retired_w2_player() -> void:
	_retired_w2_player = null
	_retired_w2_step = null


func _typed_selected_death_witness(event: SimEvent) -> RetiredW2PlayerStep:
	if not _typed_attempt or _character_id == &"":
		return null
	var body := _find(event.actor)
	if (body == null or body.team != Combatant.Team.PLAYER or body.character_id != _character_id
			or body.is_alive() or not body.state.uses_typed_stats()):
		return null
	var active := _bound_primary_weapon_active(body, event.actor.actor_id)
	if active == null:
		return null
	return RetiredW2PlayerStep.from_typed_death(event, body.state.level(), active.origin_family_id)


## One handoff to the synchronous CombatSession callback, never a public event
## field or historical lookup. The host is drained before phase 5 is entered.
func _take_w2_lethal_origins(step_result: StepResult) -> Dictionary[int, W2LethalOriginStep]:
	if (not _running or not _typed_attempt or _dispatch_depth != 1 or step_result == null
			or step_result != _w2_lethal_result or step_result.tick + 1 != _tick
			or step_result.generation != _generation or step_result.attempt_id != _attempt_id
			or step_result.character_id != _character_id):
		return {}
	var handed_off := _w2_lethal_origins
	_w2_lethal_result = null
	_w2_lethal_origins = {}
	return handed_off


func _clear_w2_lethal_origins() -> void:
	_w2_lethal_result = null
	_w2_lethal_origins.clear()


func _capture_w2_lethal_impact(impact: ActionImpact, hit_event_id: int,
		lethal: Dictionary[int, W2KillCandidate]) -> void:
	var action := impact.action
	var damage := impact.damage
	if (not damage.killed or damage.applied <= 0 or action.source.actor_id != _w2_origin_player_id
			or action.source.generation != _generation or action.attempt_id != _attempt_id
			or action.definition.category not in [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE, ActionDef.CLASS_ACTIVE]
			or action.definition.origin_family_id not in V101ItemTemplate.TRIAL_FAMILIES):
		return
	var actual: ActorRef = impact.contact_target if impact.contact_target != null else action.target
	var victim := _find(actual)
	if (victim == null or victim.team != Combatant.Team.ENEMY or not victim.state.uses_typed_stats()
			or not damage.target.equals(actual)):
		return
	var victim_id := actual.actor_id
	# DamageResult.killed is unique per victim by contract. Refuse ambiguous
	# proof defensively without changing the actual death or reward outcome.
	if lethal.has(victim_id):
		lethal[victim_id] = null
	else:
		var witness := W2KillCandidate.new()
		witness.impact = impact
		witness.hit_event_id = hit_event_id
		lethal[victim_id] = witness


func _phase_deaths(result: StepResult, lethal: Dictionary[int, W2KillCandidate]) -> void:
	var retired: RetiredW2PlayerStep
	var ambiguous := false
	var states: Array[ActorCombatState] = []
	for id: int in _sorted_ids():
		states.append((_combatants[id] as Combatant).state)
	var bursting: Array[Combatant] = []
	for death: DeathEvent in ActorCombatState.resolve_deaths(states, _tick, _next_event_id):
		var event := SimEvent.create(SimEvent.ACTOR_DIED, death.event_id, death.tick, death.actor,
			ActorRef.none(), 0, _attempt_id, _character_id)
		event.typed = _typed_attempt
		result.events.append(event)
		_next_event_id = death.event_id + 1
		if _dispatch_depth == 1:
			var pair: W2KillCandidate = lethal.get(death.actor.actor_id)
			if pair != null:
				var origin := W2LethalOriginStep.from_resolved_kill(pair.impact, death, pair.hit_event_id, _character_id)
				if origin != null:
					_w2_lethal_origins[death.actor.actor_id] = origin
			var witness := _typed_selected_death_witness(event)
			if witness != null:
				ambiguous = ambiguous or retired != null
				retired = witness
		var fallen: Combatant = _combatants.get(death.actor.actor_id)
		if fallen != null:
			event.death_position = fallen.position
		if fallen != null and fallen.death_action != null:
			bursting.append(fallen)
		_combatants.erase(death.actor.actor_id)
		_sorted_ids_dirty = true
		_last_sequence.erase(death.actor.actor_id)
		_forget_typed_actor(death.actor)
	if _typed_attempt:
		_phase_death_impacts(result, bursting)
	if _dispatch_depth == 1:
		_retired_w2_player = null if ambiguous else retired


## A death impact outlives its source but never the player: it is dropped once no player is
## left, and with the delivery on stop(). Waves of the same attempt do not cancel it.
func _phase_death_impacts(result: StepResult, fallen: Array[Combatant]) -> void:
	var player: Combatant = null
	for id: int in _sorted_ids():
		var body: Combatant = _combatants[id]
		if body.team == Combatant.Team.PLAYER and body.is_alive():
			player = body
			break
	if player == null:
		_delivery.cancel_detached()
		return
	for body: Combatant in fallen:
		var action := _scheduler.detached(body.death_action, body.actor(), player.actor(),
			body.state.final_stats(), body.position, _tick)
		if action != null and body.team != player.team:
			_delivery.admit_detached(action, int(body.team))
			_emit_action_event(result, SimEvent.ACTION_STARTED, action)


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
		return _pending_move_actors.has(actor_id)
	return _pending_attack_actors.has(actor_id)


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


## Callers only iterate; membership changes swap in a new array, so a loop that erases combatants
## keeps walking the array it started with.
func _sorted_ids() -> Array[int]:
	if _sorted_ids_dirty:
		var ids: Array[int] = []
		for id: int in _combatants:
			ids.append(id)
		ids.sort()
		_sorted_ids_cache = ids
		_sorted_ids_dirty = false
	return _sorted_ids_cache


static func _move_before(a: MoveIntent, b: MoveIntent) -> bool:
	if a.header.actor.actor_id != b.header.actor.actor_id:
		return a.header.actor.actor_id < b.header.actor.actor_id
	return a.header.sequence < b.header.sequence


static func _attack_before(a: AttackIntent, b: AttackIntent) -> bool:
	if a.header.actor.actor_id != b.header.actor.actor_id:
		return a.header.actor.actor_id < b.header.actor.actor_id
	return a.header.sequence < b.header.sequence
