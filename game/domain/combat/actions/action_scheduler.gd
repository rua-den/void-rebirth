class_name ActionScheduler
extends RefCounted
## W1 candidate timeline owner, called by the existing host's fixed-step clock.
## No HP writes, no independent timer, no controller calls. Produces detached
## release values for the single future delivery/impact batch. Legacy AttackPhase
## remains the normal-launch path until W1.06; never run both for a typed actor.
const QUEUE_FULL: StringName = &"action_queue_full"
const INVALID_TICK: StringName = &"action_tick_invalid"
const RESOURCE_PENDING: StringName = &"action_resource_not_wired"
const CANCEL_DENIED: StringName = &"action_cancel_denied"
const STUNNED: StringName = &"action_source_stunned"
const DASH_MISS: StringName = &"dash_miss"
const MAX_TICK: int = 1000000000000

var _generation: int = -1
var _attempt_id: int = -1
var _encounter_seed: int = 0
var _safe_half_extents: Vector2 = Vector2.INF
var _skill_leash := WarriorControllerParams.fixture().leash_limit()
var _arena_half_extents := ArenaDefinition.fixture().half_extents
var _last_tick: int = -1
var _next_sequence: int = 1
var _pending: Dictionary = {}
var _active: Dictionary = {}
var _cooldowns: Dictionary = {}
var _class_actions: Dictionary = {}
var _class_slots: Dictionary = {}  # actor id -> slotted class action ids, in slot order
var _auto_pending: Dictionary = {}  # actor id -> the request the auto-caster queued
var _pressed: Dictionary = {}  # actor id -> the request a manual press queued
# Accepted cancellations constrain any later submission before the next host tick.
var _cancel_successors: Dictionary = {}
var _stunned: Dictionary = {}  # actor id -> last stunned tick (V101-D53)
var _tick_open: bool = false
var _due: Array[ActionInstance] = []
var _dash_contacts: Array[ActionInstance] = []
var _started: Array[ActionInstance] = []
var _cancelled: Array[ActionInstance] = []
var _missed: Array[ActionImpact] = []


static func create(generation: int, attempt_id: int, arena_half_extents: Vector2 = Vector2.INF, encounter_seed: int = 0) -> ActionScheduler:
	if generation < 0 or attempt_id < 0:
		return null
	if arena_half_extents != Vector2.INF and (not arena_half_extents.is_finite() or arena_half_extents.x <= 0.0 or arena_half_extents.y <= 0.0):
		return null
	var scheduler := ActionScheduler.new()
	if arena_half_extents != Vector2.INF:
		scheduler._arena_half_extents = arena_half_extents
	scheduler._encounter_seed = encounter_seed
	scheduler._generation = generation
	scheduler._attempt_id = attempt_id
	return scheduler


## Trusted attempt setup only: host resolves learned/eligible class skill IDs to
## action IDs and supplies authored resource values. Never expose this to intents.
## No replacement/refill during an attempt. Base uses no class-action registration.
func register_class_actions(
	source: ActorRef, rank_id: StringName, action_ids: Array[StringName], resource_id: StringName,
	capacity: int, initial: int, regen_amount: int, interval_ticks: int,
	rule: ClassResourceRule = null
) -> bool:
	if _generation < 0 or _last_tick >= 0 or source == null or source.generation != _generation:
		return false
	if source.actor_id <= 0 or _class_actions.has(source.actor_id):
		return false
	var state := ClassActionState.create(
		rank_id, action_ids, resource_id, capacity, initial, regen_amount, interval_ticks, rule
	)
	if state == null:
		return false
	_class_actions[source.actor_id] = state
	if not action_ids.is_empty():
		_class_slots[source.actor_id] = action_ids.duplicate()
	return true


func has_class_slots(source: ActorRef) -> bool:
	return source != null and source.generation == _generation and _class_slots.has(source.actor_id)


## Detached slot order of a registered pool; empty without one.
func class_slots(source: ActorRef) -> Array[StringName]:
	var out: Array[StringName] = []
	if has_class_slots(source):
		out.assign(_class_slots[source.actor_id])
	return out


func accepts_regen(source: ActorRef, rule: ClassResourceRule) -> bool:
	var pool: ClassActionState = _class_actions.get(source.actor_id)
	return pool != null and pool.accepts_regen(rule)


func resource_amount(source: ActorRef) -> int:
	if source == null or source.generation != _generation:
		return -1
	var state: ClassActionState = _class_actions.get(source.actor_id)
	return state.amount() if state != null else -1


## V101-D47: the host calls this after the current tick's impacts and before its deaths.
## The new amount is first spendable at the next begin_tick(). `normal_gains` maps an actor id
## to its active V101-D73 gain.
func generate_resources(tick: int, outcomes: Array[ActionImpact], combatants: Dictionary,
		status_damage: Array[ActionImpact] = [], normal_gains: Dictionary = {}) -> void:
	if _tick_open or tick != _last_tick:
		return
	for id: int in _sorted_ids(_class_actions):
		var pool: ClassActionState = _class_actions[id]
		pool.generate(tick, _find(ActorRef.create(_generation, id), combatants), outcomes, combatants,
			status_damage, normal_gains.get(id, 0))


## One pending request per actor; successful enqueue is not action acceptance.
## Caller owns definition catalog/skill eligibility. Revalidate target, cooldown,
## source stats and actor scope only at execution; never reserve cost on enqueue.
func submit(source: ActorRef, target: ActorRef, def: ActionDef) -> StringName:
	if _generation < 0:
		return IntentRejection.NOT_RUNNING
	if _tick_open:
		return INVALID_TICK
	if source == null or target == null or def == null:
		return IntentRejection.INVALID_PAYLOAD
	if source.generation != _generation or target.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	if (source.actor_id <= 0 or target.actor_id <= 0 or source.equals(target) != (def.delivery_kind == ActionDef.SELF)
			or not def.validate().is_valid()):
		return IntentRejection.INVALID_PAYLOAD
	if is_stunned(source, _last_tick + 1):
		return STUNNED
	if _pending.has(source.actor_id):
		return QUEUE_FULL
	if _cancel_successors.has(source.actor_id) and not _cancel_successors[source.actor_id].has(def.category):
		return CANCEL_DENIED
	_pending[source.actor_id] = ActionInstance.pending(source, target, def)
	return &""


## V101-D63: `submit` for the auto-caster, which may take its own request back.
func submit_auto(source: ActorRef, target: ActorRef, def: ActionDef) -> StringName:
	var code := submit(source, target, def)
	if code == &"":
		_auto_pending[source.actor_id] = _pending[source.actor_id]
	return code


## V101-D68: `submit` for a manual press, which goes before an unstarted request of the
## auto-caster (class or weapon active; nothing was paid). Atomic: a refused press leaves that
## request queued. Manual and controller requests are never replaced.
func submit_over_auto(source: ActorRef, target: ActorRef, def: ActionDef) -> StringName:
	var code := _replace_auto(source, target, def)
	if code == &"":
		_pressed[source.actor_id] = _pending[source.actor_id]
	return code


func _replace_auto(source: ActorRef, target: ActorRef, def: ActionDef) -> StringName:
	if source == null or source.generation != _generation:
		return submit(source, target, def)
	var queued: ActionInstance = _pending.get(source.actor_id)
	if (queued == null or queued != _auto_pending.get(source.actor_id)
			or queued.definition.category not in [ActionDef.CLASS_ACTIVE, ActionDef.WEAPON_ACTIVE]):
		return submit(source, target, def)
	_pending.erase(source.actor_id)
	var code := submit(source, target, def)
	if code == &"":
		_auto_pending.erase(source.actor_id)
	else:
		_pending[source.actor_id] = queued
	return code


## Removes the not-yet-started request if the auto-caster queued it in `category`. Nothing was
## paid; manual and controller requests are never touched.
func withdraw_auto(source: ActorRef, category: StringName) -> void:
	if source == null or source.generation != _generation:
		return
	var action: ActionInstance = _pending.get(source.actor_id)
	if (action != null and action == _auto_pending.get(source.actor_id)
			and action.definition.category == category):
		_pending.erase(source.actor_id)
		_auto_pending.erase(source.actor_id)


## Cancel is an explicit pre-tick command. A queued successor's actual category
## must be allowed by the authored window; otherwise no cancellation occurs.
## Later submissions in the same pre-tick boundary must also satisfy the window.
## A successor that fails start validation does not undo an accepted cancellation.
## Never refund cooldown, erase prior releases, or issue a second impact.
func cancel(source: ActorRef, tick: int) -> StringName:
	if not _valid_next_tick(tick):
		return INVALID_TICK
	if source == null or source.generation != _generation:
		return IntentRejection.GENERATION_MISMATCH
	var action: ActionInstance = _active.get(source.actor_id)
	if action == null or not action.source.equals(source) or tick >= action.end_tick:
		return CANCEL_DENIED
	var successor: ActionInstance = _pending.get(source.actor_id)
	var category: StringName = ActionDef.NO_SUCCESSOR if successor == null else successor.definition.category
	if not action.definition.cancel_successors.has(category):
		return CANCEL_DENIED
	var offset: int = tick - action.start_tick
	for window: Vector2i in action.definition.cancel_windows:
		var lower := ActionTiming.duration_ticks(window.x, action.speed_bps)
		var upper := ActionTiming.duration_ticks(window.y, action.speed_bps)
		if offset >= lower and offset < upper:
			_cancel_successors[source.actor_id] = action.definition.cancel_successors.duplicate()
			_cancelled.append(action.duplicate_instance())
			_active.erase(source.actor_id)
			return &""
	return CANCEL_DENIED


## V101-D53: blocks starts through `until` and cancels an action that still owes a release,
## with no refund. Released hits, flights and zones are not recalled.
func stun(source: ActorRef, until: int) -> void:
	if source == null or source.generation != _generation:
		return
	_stunned[source.actor_id] = maxi(until, int(_stunned.get(source.actor_id, -1)))
	var action: ActionInstance = _active.get(source.actor_id)
	if action != null and not action.released:
		_cancelled.append(action.duplicate_instance())
		_active.erase(source.actor_id)


## Trusted encounter attack lock. Same scheduler gate as stun, without adding a
## status or changing movement/HP. Clear unstarted attack requests, keep already
## delivered hits and their cooldowns; the lock is inclusive through `until`.
func inhibit_attacks(source: ActorRef, until: int) -> void:
	if source == null or source.generation != _generation:
		return
	stun(source, until)
	_pending.erase(source.actor_id)
	_auto_pending.erase(source.actor_id)
	_pressed.erase(source.actor_id)


func is_stunned(source: ActorRef, tick: int) -> bool:
	return source != null and source.generation == _generation and int(_stunned.get(source.actor_id, -1)) >= tick


## Compatibility wrapper for isolated callers. The host uses the two phases below.
func advance(tick: int, combatants: Dictionary, diagnostics: ValidationResult) -> Array[ActionInstance]:
	if not begin_tick(tick, combatants, diagnostics):
		return []
	return finish_tick(tick, combatants, diagnostics)


## Phase 1: validate starts, snapshot stats and debit resources before movement.
## No release position is sampled here.
func begin_tick(tick: int, combatants: Dictionary, diagnostics: ValidationResult) -> bool:
	if not _valid_next_tick(tick):
		diagnostics.add(INVALID_TICK, "actions", "tick", "Expected next host tick in attempt.")
		return false
	_last_tick = tick
	_tick_open = true
	_due.clear()
	_dash_contacts.clear()
	_started.clear()
	_missed.clear()
	_cancel_successors.clear()
	_prune_cooldowns(tick)
	for id: int in _sorted_ids(_class_actions):
		var actor := _find(ActorRef.create(_generation, id), combatants)
		if actor == null or not actor.is_alive():
			_class_actions.erase(id)
			_class_slots.erase(id)
			continue
		var pool: ClassActionState = _class_actions[id]
		pool.advance_tick(tick)
	for id: int in _sorted_ids(_active):
		var action: ActionInstance = _active[id]
		var source := _find(action.source, combatants)
		if source == null or not source.is_alive():
			_active.erase(id)
			continue
		if action.next_release_tick() == tick:
			_due.append(action)
		if tick >= action.end_tick:
			_active.erase(id)
	for id: int in _sorted_ids(_pending):
		if _active.has(id):
			continue
		var action: ActionInstance = _pending[id]
		_pending.erase(id)
		var code := _start(action, tick, combatants)
		if code != &"":
			diagnostics.add(code, action.source.label(), "action_start", String(action.definition.action_id))
			continue
		_started.append(action.duplicate_instance())
		if action.next_release_tick() == tick:
			_due.append(action)
		if tick < action.end_tick:
			_active[id] = action
	return true


## Phase 2: a committed area overrides the controller move. A charge traverses
## the same fixed line that was published at cast start.
func area_locks_movement(actor: ActorRef) -> bool:
	var action: ActionInstance = _active.get(actor.actor_id)
	return action != null and action.source.equals(actor) and (action.definition.area_locks_movement or action.definition.traverse_targets or action.lunge_duration_ticks > 0)


## Walk the admitted line segment while the action owns movement.
func advance_lunges(tick: int, combatants: Dictionary) -> void:
	for action: ActionInstance in _active.values():
		if action.definition.traverse_targets:
			_advance_leg(action, tick, combatants)
			continue
		var elapsed := tick - action.start_tick + (0 if action.definition.traverse_line else 1)
		if action.lunge_duration_ticks == 0 or elapsed > action.lunge_duration_ticks:
			continue
		var source := _find(action.source, combatants)
		if source == null or not source.is_alive():
			continue
		if action.definition.traverse_line and elapsed == action.lunge_duration_ticks:
			var line := action.area_telegraph.get_shape()
			var reach := _landing_range(line, source, combatants)
			if reach < line.range_units:
				if reach <= CombatConstants.EPS:
					source.position = _cancel_landing(action.lunge_origin, source, combatants)
					action.area_telegraph.cancel()
					continue
				action.area_telegraph.shorten_line(reach)
				action.lunge_endpoint = line.center + line.facing * reach
		source.position = action.lunge_origin.lerp(action.lunge_endpoint, float(elapsed) / action.lunge_duration_ticks)
		source.update_facing(action.lunge_origin.direction_to(action.lunge_endpoint))


## Only actual free endpoints are legal. The current arena has no interior walls.
func _free_landing(point: Vector2, source: Combatant, combatants: Dictionary) -> bool:
	if source.team == Combatant.Team.PLAYER and point.length() > _skill_leash + CombatConstants.EPS:
		return false
	var bounds := _arena_half_extents.min(_safe_half_extents) - Vector2.ONE * source.radius
	if not point.is_finite() or absf(point.x) > bounds.x or absf(point.y) > bounds.y:
		return false
	for body: Combatant in combatants.values():
		if body != source and body.is_alive() and point.distance_to(body.position) + CombatConstants.EPS < source.radius + body.radius:
			return false
	return true


## Like a lunge, each leg approaches a particular body on the scaled action clock.
## Check the destination again after the other actors move. Losing a leg ends the string.
func _advance_leg(action: ActionInstance, tick: int, combatants: Dictionary) -> void:
	if action.released or action.leg_blocked:
		return
	var source := _find(action.source, combatants)
	if source == null or not source.is_alive():
		return
	if action.leg_start_tick < 0:
		action.leg_start_tick = action.start_tick if action.next_impact_index == 0 else action.impact_ticks[action.next_impact_index - 1]
		action.lunge_origin = source.position
		var target := _nearest_hostile(source, combatants, action.definition.range_units, source.position, action.visited_targets)
		if target == null:
			action.leg_blocked = true
			return
		action.target = target.actor()
		action.visited_targets.append(target.actor_id())
	var victim := _find(action.target, combatants)
	if victim == null or not victim.is_alive() or not TargetSelector.within_reach(
			action.lunge_origin, victim.position, action.definition.range_units):
		action.leg_blocked = true
		return
	var direction := ActorFacing.normalized_or(victim.position - action.lunge_origin, source.facing)
	var endpoint := victim.position - direction * (victim.radius + source.radius)
	if not _free_landing(endpoint, source, combatants):
		action.leg_blocked = true
		return
	var duration := action.next_release_tick() - action.leg_start_tick
	var fraction := float(tick - action.leg_start_tick) / maxi(1, duration)
	# Crossing a previous victim is legal, as for other line traversals.
	source.position = action.lunge_origin.lerp(endpoint, fraction)
	source.update_facing(direction)
	source.travel_from = action.lunge_origin
	source.travel_tick = tick


func contact_dash_pending(tick: int) -> bool:
	for action: ActionInstance in _active.values():
		if action.definition.area_dash_first_contact and not action.released and tick >= action.release_tick:
			return true
	return false


func advance_area_dashes(tick: int, combatants: Dictionary, previous_centers: Dictionary[int, Vector2] = {}) -> void:
	for id: int in _active:
		var action: ActionInstance = _active[id]
		var speed := action.definition.area_dash_speed
		if speed <= 0.0 or tick < action.release_tick:
			continue
		var source := _find(action.source, combatants)
		if source == null or not source.is_alive():
			continue
		var line := action.area_telegraph.get_shape()
		var endpoint := line.center + line.facing * line.range_units
		if action.definition.area_dash_first_contact:
			if not action.released:
				_advance_contact_dash(action, source, line, endpoint, tick, combatants, previous_centers)
			continue
		source.position = MovementRules.step_toward(source.position, endpoint, speed, 0.0)
		source.update_facing(line.facing)


func _advance_contact_dash(action: ActionInstance, source: Combatant, line: ImpactShape, endpoint: Vector2,
		tick: int, combatants: Dictionary, previous_centers: Dictionary[int, Vector2]) -> void:
	var from := source.position
	var next := MovementRules.step_toward(from, endpoint, action.definition.area_dash_speed, 0.0)
	var span := minf(1.0, from.distance_to(next) * CombatConstants.TICK_RATE / action.definition.area_dash_speed)
	var winner: Combatant
	var best := INF
	var contact_center := Vector2.ZERO
	for id: int in _sorted_ids(combatants):
		var target: Combatant = combatants[id]
		if target.team == source.team or not target.is_alive():
			continue
		var before: Vector2 = previous_centers.get(id, target.position)
		var during := before.lerp(target.position, span)
		var fraction := ActionFlight.first_contact_fraction(from - before, next - during,
			line.width * 0.5 + CombatConstants.EPS)
		if fraction < 0.0:
			continue
		var center := before.lerp(during, fraction)
		if not line.contains(center):
			continue
		if winner == null or fraction < best or (fraction == best and id < winner.actor_id()):
			winner = target
			best = fraction
			contact_center = center
	source.position = from.lerp(next, best) if winner != null else next
	source.update_facing(line.facing)
	if winner == null:
		if next.distance_to(endpoint) > CombatConstants.EPS:
			return
		source.position = endpoint
	# One terminal per dash: a contact on this tick or the exact endpoint
	# miss. Full recovery ticks are the following contiguous fixed ticks.
	action.released = true
	action.end_tick = tick + 1 + (action.definition.area_dash_hit_recovery if winner != null
		else action.definition.area_dash_miss_recovery)
	var release := action.duplicate_instance()
	release.release_tick = tick
	release.release_origin = source.position
	if winner != null:
		release.target = winner.actor()
		release.release_target = contact_center
		_dash_contacts.append(release)
	else:
		release.release_target = source.position
		var miss := ActionImpact.create(release, tick)
		miss.miss_reason = DASH_MISS
		_missed.append(miss)


## Phase 3: collect this tick’s scheduled child against post-movement positions.
func finish_tick(tick: int, combatants: Dictionary, diagnostics: ValidationResult) -> Array[ActionInstance]:
	var releases: Array[ActionInstance] = []
	if not _tick_open or tick != _last_tick:
		diagnostics.add(INVALID_TICK, "actions", "tick", "No matching open tick.")
		return releases
	releases.append_array(_dash_contacts)
	_dash_contacts.clear()
	for action: ActionInstance in _due:
		if not action.definition.area_dash_first_contact:
			_collect_release(action, tick, combatants, releases)
	_due.clear()
	_tick_open = false
	releases.sort_custom(ActionInstance.before)
	return releases


func take_started() -> Array[ActionInstance]:
	var out: Array[ActionInstance] = _started.duplicate()
	_started.clear()
	return out


func take_cancelled() -> Array[ActionInstance]:
	var out: Array[ActionInstance] = _cancelled.duplicate()
	_cancelled.clear()
	return out


func take_missed() -> Array[ActionImpact]:
	var out: Array[ActionImpact] = _missed.duplicate()
	_missed.clear()
	return out


## An area action owned by no live actor: warning starts now at `center`, lands after the
## authored windup unscaled, with the stats handed in. Null without a legal warning.
func detached(def: ActionDef, source: ActorRef, target: ActorRef, stats: StatBlock,
		center: Vector2, tick: int) -> ActionInstance:
	if (def == null or def.area_shape == null or stats == null or not def.impact_offsets.is_empty()
			or not def.validate().is_valid()):
		return null
	var shape := def.area_shape.duplicate_shape()
	shape.center = center
	var identity := StringName("%s/%d/%d" % [String(def.action_id), source.actor_id, _next_sequence])
	var telegraph := TelegraphedImpact.create(identity, shape, source, _attempt_id, tick,
		tick + def.windup_ticks, def.area_boss)
	if telegraph == null:
		return null
	var action := ActionInstance.pending(source, target, def)
	action.sequence = _next_sequence
	_next_sequence += 1
	action.attempt_id = _attempt_id
	action.source_stats = stats.duplicate_block()
	action.start_tick = tick
	action.release_tick = tick + def.windup_ticks
	action.end_tick = action.release_tick
	action.speed_bps = StatRegistry.BPS
	action.released = true
	action.release_origin = center
	action.release_target = center
	action.area_telegraph = telegraph
	action.area_max_targets = def.area_max_targets
	action.detached = true
	return action


func _start(action: ActionInstance, tick: int, combatants: Dictionary) -> StringName:
	var source := _find(action.source, combatants)
	var target := _find(action.target, combatants)
	var code := _validate_target(source, target, action.definition)
	if code != &"":
		return code
	if is_stunned(action.source, tick):
		return STUNNED
	if cooldown_ready_tick(action.source, action.definition.cooldown_group) > tick:
		return IntentRejection.ON_COOLDOWN
	var speed_rows: Array[TypedStatContribution] = []
	if action.definition.speed_channel == StatRegistry.ATTACK_SPEED:
		for effect: ConditionalSkillEffect in source.conditional_effects:
			var bonus := 0
			match effect.kind:
				ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED:
					bonus = effect.bonus_bps(source.state)
				ConditionalSkillEffect.Kind.NORMAL_CHAIN_SPEED:
					bonus = source.chain_stacks(tick) * effect.value_bps
			if bonus > 0:
				speed_rows.append(TypedStatContribution.create(effect.source_id, StatRegistry.ATTACK_SPEED,
					StatRegistry.FLAT, bonus))
	var stats := source.state.combat_stats(speed_rows)
	if stats == null:
		return IntentRejection.INVALID_PAYLOAD
	var pre_defense_total := ActionDamageMath.INVALID_TOTAL
	var primary: EffectivePrimarySnapshot = null
	if action.definition.uses_pre_defense_math():
		if action.definition.supplemental_attribute_id != &"":
			primary = source.state.effective_primary_snapshot()
		pre_defense_total = ActionDamageMath.capture_authoritative_total(action.definition, stats, primary)
		if pre_defense_total == ActionDamageMath.INVALID_TOTAL:
			return IntentRejection.INVALID_PAYLOAD
	var speed: int = stats.get_integer(action.definition.speed_channel)
	var windup := ActionTiming.duration_ticks(action.definition.windup_ticks, speed)
	var recovery := ActionTiming.duration_ticks(action.definition.recovery_ticks, speed)
	var cooldown := ActionTiming.cooldown_ticks(action.definition.cooldown_ticks, stats.cooldown_reduction)
	if windup < 0 or recovery < 0 or cooldown < 0:
		return IntentRejection.INVALID_PAYLOAD
	var end_tick := tick + windup + recovery
	var area_shape: ImpactShape = null
	var area_telegraph: TelegraphedImpact = null
	var area_zone: GroundZone = null
	if action.definition.area_shape != null or action.definition.projectile_warning_radius > 0.0:
		var boss_warning := action.definition.area_boss or action.definition.projectile_boss_warning
		var minimum_warning := TelegraphedImpact.minimum_warning_ticks(source.team, boss_warning)
		var harmless_move := action.definition.area_signal_only and action.definition.area_blink_offset > 0.0
		if windup < (20 if harmless_move and not boss_warning else minimum_warning):
			return IntentRejection.INVALID_PAYLOAD
		area_shape = (frozen_area_shape(action.definition, source, target, _arena_half_extents)
			if action.definition.area_shape != null else ImpactShape.circle(source.position, action.definition.projectile_warning_radius))
		if action.definition.traverse_line:
			area_shape.range_units = _landing_range(area_shape, source, combatants)
			if area_shape.range_units <= CombatConstants.EPS:
				return IntentRejection.OUT_OF_REACH
		if action.definition.area_blink_offset > 0.0:
			area_shape.center = _blink_destination(action.definition, source, target, tick + windup)
		if area_shape.kind == ImpactShape.Kind.OUTSIDE_RECT:
			area_shape = ImpactShape.outside_rect(_arena_half_extents)
		if area_shape.kind == ImpactShape.Kind.OUTSIDE_CIRCLE:
			_place_shelter(area_shape, target, tick, windup)
		if action.definition.area_dash_first_contact:
			# This movement is unscaled world velocity, not an animator duration.
			var travel_ticks := ceili(area_shape.range_units * CombatConstants.TICK_RATE / action.definition.area_dash_speed)
			end_tick = tick + windup + travel_ticks + maxi(action.definition.area_dash_hit_recovery,
				action.definition.area_dash_miss_recovery) + 1
		var identity := StringName("%s/%d/%d" % [String(action.definition.action_id), source.actor_id(), _next_sequence])
		area_telegraph = TelegraphedImpact.create(identity, area_shape, action.source, _attempt_id, tick, tick + windup, boss_warning,
			source.team, harmless_move)
		if area_telegraph == null:
			return IntentRejection.INVALID_PAYLOAD
		if action.definition.area_zone_duration_ticks > 0:
			area_zone = GroundZone.create(identity, area_shape, action.source, _attempt_id, tick + windup,
				action.definition.area_zone_duration_ticks, action.definition.area_zone_pulse_interval_ticks)
			if area_zone == null:
				return IntentRejection.INVALID_PAYLOAD
	var impacts: Array[int] = []
	var previous := tick - 1
	for authored: int in action.definition.impact_offsets:
		var due := tick + ActionTiming.duration_ticks(authored, speed)
		if due <= previous or due > end_tick or end_tick > MAX_TICK:
			return IntentRejection.INVALID_PAYLOAD
		impacts.append(due)
		previous = due
	impacts.make_read_only()
	# All potentially failing target/timing/cooldown checks are complete.
	# No mutation on rejection; a successful debit commits with action start.
	if action.definition.category == ActionDef.CLASS_ACTIVE:
		var pool: ClassActionState = _class_actions.get(action.source.actor_id)
		if pool == null:
			return RESOURCE_PENDING
		code = pool.try_debit(action.definition)
		if code != &"":
			return code
	action.sequence = _next_sequence
	_next_sequence += 1
	action.attempt_id = _attempt_id
	if action.definition.traverse_line:
		action.lunge_duration_ticks = windup
		action.lunge_origin = area_shape.center
		action.lunge_endpoint = area_shape.center + area_shape.facing * area_shape.range_units
	elif action.definition.lunge_ticks > 0:
		action.lunge_duration_ticks = mini(windup, ActionTiming.duration_ticks(action.definition.lunge_ticks, speed))
		action.lunge_origin = source.position
		# Admit one bounded endpoint along the cast-start ray. Stop outside
		# the original body when its radii fit inside the authored reach.
		var stop := minf(action.definition.lunge_contact_units, source.radius + target.radius)
		var distance := maxf(0.0, source.position.distance_to(target.position) - stop)
		action.lunge_endpoint = source.position + source.position.direction_to(target.position) * distance
	action.source_stats = stats
	action.source_effective_primary = primary
	if source.equipped_condition != null:
		action.source_damage_effects.append(source.equipped_condition.duplicate_effect())
	for effect: ConditionalSkillEffect in source.conditional_effects:
		if effect.kind not in [ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED,
				ConditionalSkillEffect.Kind.NORMAL_CHAIN_SPEED, ConditionalSkillEffect.Kind.LOW_HP_RECOVERY,
				ConditionalSkillEffect.Kind.NORMAL_STUN]:
			action.source_damage_effects.append(effect.duplicate_effect())
	if action.definition.category == ActionDef.NORMAL:
		var stamp := source.state.mastery_combat_stamp()
		if stamp != null and stamp.qualifies_for(action.definition):
			action.source_mastery = stamp
	action.pre_defense_total = pre_defense_total
	action.start_tick = tick
	action.release_tick = tick + windup
	action.end_tick = end_tick
	action.speed_bps = speed
	action.impact_ticks = impacts
	action.area_telegraph = area_telegraph
	action.area_zone = area_zone
	action.area_max_targets = action.definition.area_max_targets
	action.area_zone_coefficient_bps = action.definition.area_zone_coefficient_bps
	if cooldown > 0:
		var groups: Dictionary = _cooldowns.get(action.source.actor_id, {})
		groups[action.definition.cooldown_group] = tick + cooldown
		_cooldowns[action.source.actor_id] = groups
	return &""


## Return to the start on a canceled traversal. If the start was also
## occupied mid-cast, search bounded rings around it in a stable order.
func _cancel_landing(origin: Vector2, source: Combatant, combatants: Dictionary) -> Vector2:
	var bounds := (_arena_half_extents - Vector2.ONE * source.radius).max(Vector2.ZERO)
	var stride := maxf(source.radius, 1.0)
	var bodies := combatants.values()
	for ring in range(0, ceili(2.0 * bounds.length() / stride) + 1):
		for sample in (1 if ring == 0 else 16):
			var point := (origin + Vector2.from_angle(TAU * sample / 16.0) * stride * ring).clamp(-bounds, bounds)
			var occupied := false
			for other: Combatant in bodies:
				if other != source and other.is_alive() and point.distance_to(other.position) < source.radius + other.radius:
					occupied = true
					break
			if not occupied:
				return point
	return origin.clamp(-bounds, bounds)


## Crossing bodies is allowed. Project each occupied interval onto the cast
## ray and walk its far endpoint back through overlapping intervals. Results
## do not depend on registration order, including when several bodies overlap.
static func _landing_range(line: ImpactShape, source: Combatant, combatants: Dictionary) -> float:
	var reach := line.range_units
	for pass_index in combatants.size():
		var previous := reach
		for other: Combatant in combatants.values():
			if other == source or not other.is_alive():
				continue
			var delta := other.position - line.center
			var radius := source.radius + other.radius
			var across := delta.cross(line.facing)
			if absf(across) >= radius:
				continue
			var along := delta.dot(line.facing)
			var half := sqrt(radius * radius - across * across)
			if reach > along - half and reach < along + half:
				reach = maxf(0.0, along - half)
		if reach == previous or reach == 0.0:
			break
	return reach


## The world shape an area action freezes when it starts now at `target`. The accepted start and
## the auto-caster's victim check share it.
static func frozen_area_shape(def: ActionDef, source: Combatant, target: Combatant, arena_half_extents: Vector2 = Vector2.INF) -> ImpactShape:
	var shape := def.area_shape.duplicate_shape()
	shape.center = source.position if def.area_center_source else target.position
	if def.area_world_horizontal:
		shape.center = Vector2(-shape.range_units * 0.5, target.position.y)
		shape.facing = Vector2.RIGHT
		return shape
	if is_aimed(shape):
		shape.facing = _aim(source, target, source.facing)
	if def.area_dash_first_contact:
		shape.range_units = minf(shape.range_units, source.position.distance_to(target.position) + def.area_dash_target_extra)
	if def.area_dash_first_contact or def.traverse_line:
		# Clamp the ray to the actual arena bounds; the published marker and
		# the traversed endpoint are the very same geometry.
		var extents := ArenaDefinition.fixture().half_extents if arena_half_extents == Vector2.INF else arena_half_extents
		if def.traverse_line:
			extents = (extents - Vector2.ONE * source.radius).max(Vector2.ZERO)
		for axis: int in 2:
			var component: float = shape.facing[axis]
			if absf(component) > CombatConstants.EPS:
				var edge: float = extents[axis] if component > 0.0 else -extents[axis]
				shape.range_units = minf(shape.range_units, (edge - shape.center[axis]) / component)
		shape.range_units = maxf(CombatConstants.EPS, shape.range_units)
	return shape


## V101-D79: the shape on the caster's position after movement. A cone or line aims at the
## original target while it is alive and in reach, else at the nearest living hostile in reach,
## then the lowest actor id; with nobody in reach the last aim stays.
func _followed_shape(action: ActionInstance, source: Combatant, combatants: Dictionary) -> ImpactShape:
	var shape := action.area_telegraph.get_shape()
	shape.center = source.position
	if not is_aimed(shape):
		return shape
	var reach := action.definition.range_units
	var victim := _find(action.target, combatants)
	if victim == null or not victim.is_alive() or not TargetSelector.within_reach(source.position, victim.position, reach):
		victim = _nearest_hostile(source, combatants, reach)
	if victim != null:
		shape.facing = _aim(source, victim, shape.facing)
	return shape


static func _nearest_hostile(source: Combatant, combatants: Dictionary, reach: float,
		origin: Vector2 = Vector2.INF, excluded: Array[int] = []) -> Combatant:
	if origin == Vector2.INF:
		origin = source.position
	var best: Combatant = null
	var best_distance := INF
	for id: int in combatants:
		var body: Combatant = combatants[id]
		if (body.team == source.team or not body.is_alive() or excluded.has(id)
				or not TargetSelector.within_reach(origin, body.position, reach)):
			continue
		var distance := origin.distance_squared_to(body.position)
		if distance < best_distance or (distance == best_distance and id < best.actor_id()):
			best = body
			best_distance = distance
	return best


## A cone, line or offset shape has a facing that matters.
static func is_aimed(shape: ImpactShape) -> bool:
	return shape.kind in [ImpactShape.Kind.CONE, ImpactShape.Kind.LINE] or not shape.offsets.is_empty()


static func _aim(source: Combatant, victim: Combatant, fallback: Vector2) -> Vector2:
	var aim := source.position.direction_to(victim.position)
	return ActorFacing.normalized_or(aim if aim.length_squared() > CombatConstants.EPS * CombatConstants.EPS else fallback)


func scripted_action_ready(source: ActorRef, next_tick: int) -> bool:
	var active: ActionInstance = _active.get(source.actor_id)
	return not is_stunned(source, next_tick) and not _pending.has(source.actor_id) and (active == null or next_tick >= active.end_tick)


func set_safe_half_extents(value: Vector2) -> void:
	_safe_half_extents = value


func collapse_warning() -> ImpactShape:
	for id: int in _active:
		var action: ActionInstance = _active[id]
		if action.definition.area_collapse and not action.released:
			return action.area_telegraph.get_shape()
	return null


func _blink_destination(def: ActionDef, source: Combatant, target: Combatant, due: int) -> Vector2:
	var bearing := -target.facing if def.area_blink_behind else Vector2.from_angle(
		TAU * float(source.actor_id() % 16) / 16.0)
	var bounds := (_arena_half_extents - Vector2.ONE * source.radius).max(Vector2.ZERO)
	if _safe_half_extents.is_finite():
		bounds = bounds.min((_safe_half_extents - Vector2.ONE * source.radius).max(Vector2.ZERO))
	# Keep a locked landing legal through the release despite an advancing edge.
	if _safe_half_extents.is_finite():
		var extra := ceili(float(maxi(0, due - _last_tick)) / ArenaCollapse.TICKS_PER_UNIT)
		var final_safe := (_arena_half_extents - Vector2.ONE * (ArenaCollapse.INSET_UNITS + source.radius)).max(Vector2.ZERO)
		bounds = (bounds - Vector2.ONE * extra).max(final_safe)
	return (target.position + bearing * def.area_blink_offset).clamp(-bounds, bounds)


func _place_shelter(shape: ImpactShape, target: Combatant, tick: int, warning: int) -> void:
	var locked_through: int = int(_stunned.get(target.actor_id(), tick))
	var active: ActionInstance = _active.get(target.actor_id())
	if active != null and area_locks_movement(target.actor()):
		locked_through = maxi(locked_through, active.end_tick - 1)
	var available := maxi(0, warning - maxi(ShelterPlacement.REACTION_TICKS, locked_through - tick))
	var bounds := (_arena_half_extents - Vector2.ONE * target.radius).max(Vector2.ZERO)
	var danger := _pending_damage_shapes(target.actor(), tick + warning)
	var seed := hash([_encounter_seed, _attempt_id, _next_sequence, target.actor_id()])
	shape.center = ShelterPlacement.choose(target.position, bounds, shape.radius,
		available * target.move_speed / CombatConstants.TICK_RATE, seed, danger)


## Query only the live accepted shelter warning; the exact same shape is used at impact.
func shelter_destination(actor: Combatant, tick: int) -> Vector2:
	for id: int in _sorted_ids(_active):
		var active: ActionInstance = _active[id]
		if active.area_telegraph == null or active.released or not active.target.equals(actor.actor()):
			continue
		var shape := active.area_telegraph.get_shape()
		if (shape.kind == ImpactShape.Kind.OUTSIDE_CIRCLE and tick <= active.area_telegraph.get_impact_tick()):
			var due := active.area_telegraph.get_impact_tick()
			var remaining := (due - tick + 1) * actor.move_speed / CombatConstants.TICK_RATE
			return ShelterPlacement.destination(shape.center, actor.position, shape.radius,
				_pending_damage_shapes(actor.actor(), due), remaining)
	return Vector2.INF


func _pending_damage_shapes(target: ActorRef, due: int) -> Array[ImpactShape]:
	var danger: Array[ImpactShape] = []
	for id: int in _sorted_ids(_active):
		var attack: ActionInstance = _active[id]
		if (attack.definition.area_shape != null and not attack.definition.area_signal_only and not attack.released
				and attack.target.equals(target) and attack.area_telegraph != null and attack.area_telegraph.get_impact_tick() <= due):
			var shape := attack.area_telegraph.get_shape()
			if shape.kind != ImpactShape.Kind.OUTSIDE_CIRCLE:
				danger.append(shape)
	return danger


## Nearest sampled escape reachable before the fixed impact. Preserve direction
## across ticks by choosing from stable angles and favouring the shortest move.
func warned_danger_destination(actor: Combatant, tick: int) -> Vector2:
	var danger: Array[ImpactShape] = []
	var first_due := MAX_TICK
	for id: int in _sorted_ids(_active):
		var active: ActionInstance = _active[id]
		if not active.definition.area_idle_evade or active.released or not active.target.equals(actor.actor()):
			continue
		var shape := active.area_telegraph.get_shape()
		var due := active.area_telegraph.get_impact_tick()
		if due >= tick:
			danger.append(shape)
			if shape.contains(actor.position):
				first_due = mini(first_due, due)
	if first_due == MAX_TICK or actor.move_speed <= 0.0:
		return Vector2.INF
	var budget := actor.move_speed * float(first_due - tick + 1) / CombatConstants.TICK_RATE
	var bounds := (_arena_half_extents - Vector2.ONE * actor.radius).max(Vector2.ZERO).min(_safe_half_extents)
	var best := Vector2.INF
	var best_distance := INF
	for sample: int in 16:
		var ray := Vector2.from_angle(TAU * float(sample) / 16.0)
		var endpoint := (actor.position + ray * budget).clamp(-bounds, bounds)
		if _inside_any(endpoint, danger):
			continue
		var inside := actor.position
		for iteration: int in 8:
			var middle := inside.lerp(endpoint, 0.5)
			if _inside_any(middle, danger):
				inside = middle
			else:
				endpoint = middle
		var distance := actor.position.distance_squared_to(endpoint)
		if distance < best_distance:
			best = endpoint
			best_distance = distance
	return best


static func _inside_any(point: Vector2, danger: Array[ImpactShape]) -> bool:
	return danger.any(func(shape: ImpactShape) -> bool: return shape.contains(point))


func _collect_release(action: ActionInstance, tick: int, combatants: Dictionary, out: Array[ActionInstance]) -> void:
	if tick != action.next_release_tick():
		return
	# An owed child is consumed once, even if post-movement validation fails.
	var multi := not action.impact_ticks.is_empty()
	var release := action.duplicate_instance() if multi else action
	var source := _find(action.source, combatants)
	if multi:
		release.release_tick = tick
		release.impact_index = action.next_impact_index
		if release.impact_index == 1 and release.definition.echo_bps > 0:
			@warning_ignore("integer_division")
			release.definition.coefficient_bps = release.definition.coefficient_bps * release.definition.echo_bps / StatRegistry.BPS
			release.definition.statuses.clear()
		action.next_impact_index += 1
		action.released = action.next_impact_index == action.impact_ticks.size()
		# V101-D52: same frozen geometry, a fresh one-shot schedule for each later impact.
		# V101-D79: a following action places the shape on its living caster instead.
		if release.impact_index > 0 and action.area_telegraph != null:
			var follows: bool = (release.definition.area_follows_caster
				and source != null and source.is_alive())
			var placed: ImpactShape = _followed_shape(action, source, combatants) if follows else null
			release.area_telegraph = action.area_telegraph.repeat_at(tick, placed)
			# The parent keeps the placed shape, so its facing is the last aim of this cast.
			if follows and release.area_telegraph != null:
				action.area_telegraph = release.area_telegraph
	release.released = true
	var target: Combatant = null
	var reason: StringName = &""
	if release.definition.freeze_projectile_heading and action.frozen_heading != Vector2.ZERO:
		release.carries_frozen_heading = true
		if source == null or not source.is_alive():
			reason = IntentRejection.ACTOR_DEAD
		elif not source.state.uses_typed_stats() or not source.position.is_finite():
			reason = IntentRejection.INVALID_PAYLOAD
	else:
		target = _find(action.target, combatants)
		if release.definition.prefer_other_target and release.impact_index == 1 and source != null:
			var other := _nearest_hostile(source, combatants, release.definition.range_units,
				source.position, [action.target.actor_id])
			if other != null:
				target = other
				release.target = other.actor()
		if release.is_chain_hop() and source != null:
			target = _nearest_hostile(source, combatants, release.definition.chain_radius,
				action.release_target, action.visited_targets)
			if target != null:
				release.target = target.actor()
		if release.definition.area_shape != null:
			reason = IntentRejection.ACTOR_DEAD if source == null or not source.is_alive() else &""
			if release.definition.traverse_line and release.area_telegraph.is_canceled():
				reason = IntentRejection.OUT_OF_REACH
		else:
			reason = _validate_target(source, target, release.definition, true,
				not release.is_chain_hop() and release.definition.projectile_warning_radius == 0.0)
		if release.definition.traverse_targets:
			if action.leg_blocked or action.leg_start_tick < 0:
				reason = IntentRejection.OUT_OF_REACH
			action.leg_start_tick = -1
		if reason == &"" and release.definition.charge_bps > 0:
			var endpoint := target.position - target.facing * (source.radius + target.radius)
			if not _free_landing(endpoint, source, combatants):
				reason = IntentRejection.OUT_OF_REACH
			else:
				source.blink_from = source.position
				source.blink_tick = tick
				source.position = endpoint
				source.update_facing(target.position - endpoint)
				source.charge_until = tick + release.definition.charge_ticks
				source.charge_bps = release.definition.charge_bps
		if reason == &"" and release.definition.freeze_projectile_heading:
			var heading := source.position.direction_to(target.position)
			if not heading.is_finite() or not heading.is_normalized():
				reason = IntentRejection.INVALID_PAYLOAD
			else:
				action.frozen_heading = heading
				action.release_target = target.position
				release.frozen_heading = heading
	if reason != &"":
		# Strict locked chains use the same target and post-movement validity
		# check as every release. Write no HP, cooldown, identity or recovery here.
		var stop_legacy := (release.definition.stop_on_lost_target
			and reason in [IntentRejection.TARGET_MISSING, IntentRejection.TARGET_DEAD])
		if release.definition.traverse_targets or release.definition.stop_on_invalid_original_target or stop_legacy or release.definition.chain_radius > 0.0:
			action.next_impact_index = action.impact_ticks.size()
			action.released = true
		var missed := ActionImpact.create(release, tick)
		missed.miss_reason = reason
		_missed.append(missed)
		return
	if release.definition.area_blink_offset > 0.0:
		source.position = release.area_telegraph.get_shape().center
	release.release_origin = action.release_target if release.is_chain_hop() else source.position
	if release.definition.chain_radius > 0.0:
		action.visited_targets.append(target.actor_id())
		action.release_target = target.position
	release.release_target = action.release_target if release.carries_frozen_heading else (target.position if target != null else release.release_origin)
	out.append(release if multi else release.duplicate_instance())


## Phase 0 may replace a weapon binding only after foreground recovery and
## after any still-owed release. A zero-recovery release can fall at end_tick.
func can_rebind_weapon(source: ActorRef, tick: int) -> bool:
	if not _valid_next_tick(tick) or source == null or source.generation != _generation or source.actor_id <= 0:
		return false
	var active: ActionInstance = _active.get(source.actor_id)
	return active == null or (active.source.equals(source) and active.released and tick >= active.end_tick)


## Called only on the accepted rebind, never on prepare. Unstarted weapon
## intents have paid nothing. A queued class request survives and takes its
## definition from `incoming` (V101-D64). Do not touch committed actions,
## accepted cancel fences, cooldowns or the delivery's admitted flight copies.
func discard_unstarted_weapon_for_rebind(source: ActorRef, tick: int, incoming: Dictionary = {},
		regen: ClassResourceRule = null) -> bool:
	if not can_rebind_weapon(source, tick) or (regen != null and not accepts_regen(source, regen)):
		return false
	if regen != null:
		(_class_actions[source.actor_id] as ClassActionState).replace_regen(regen)
	var pending: ActionInstance = _pending.get(source.actor_id)
	if pending != null and pending.definition.category in [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE]:
		_pending.erase(source.actor_id)
	elif pending != null and incoming.has(pending.definition.action_id):
		pending.definition = (incoming[pending.definition.action_id] as ActionDef).duplicate_def()
	return true


## Shorten each existing lane once. Odd remaining durations round up.
@warning_ignore("integer_division")
func refund_mark(source: Combatant, victim: Combatant, tick: int) -> void:
	if source == null or victim == null or victim.mark_source == null or not victim.mark_source.equals(source.actor()) \
			or victim.refund_group == &"" or tick > victim.mark_until:
		return
	var groups: Dictionary = _cooldowns.get(source.actor_id(), {})
	for group: StringName in [victim.mark_group, victim.refund_group]:
		var remaining: int = int(groups.get(group, tick)) - tick
		if remaining > 0:
			groups[group] = tick + (remaining + 1) / 2
			source.refund_tick = tick
	victim.refund_group = &""


func cooldown_ready_tick(source: ActorRef, group: StringName) -> int:
	if source == null or source.generation != _generation:
		return -1
	var groups: Dictionary = _cooldowns.get(source.actor_id, {})
	return int(groups.get(group, 0))


## V101-D75: true while the request a manual press queued in `category` waits to start.
func has_pressed_pending(source: ActorRef, category: StringName) -> bool:
	if source == null or source.generation != _generation:
		return false
	var action: ActionInstance = _pending.get(source.actor_id)
	return (action != null and action == _pressed.get(source.actor_id)
		and action.definition.category == category)


## Category of the not-yet-started request in the single pending slot, else the empty name.
func pending_category(source: ActorRef) -> StringName:
	if source == null or source.generation != _generation:
		return &""
	var action: ActionInstance = _pending.get(source.actor_id)
	return action.definition.category if action != null else &""


func active_snapshot(source: ActorRef) -> ActionInstance:
	if source == null or source.generation != _generation:
		return null
	var action: ActionInstance = _active.get(source.actor_id)
	return action.duplicate_instance() if action != null else null


## Host calls this on actor removal; released copies belong to delivery, not
## this scheduler. Host discards the whole scheduler on attempt stop/retry.
func forget_actor(source: ActorRef) -> void:
	if source == null or source.generation != _generation:
		return
	_active.erase(source.actor_id)
	_pending.erase(source.actor_id)
	_cooldowns.erase(source.actor_id)
	_class_actions.erase(source.actor_id)
	_class_slots.erase(source.actor_id)
	_auto_pending.erase(source.actor_id)
	_pressed.erase(source.actor_id)
	_cancel_successors.erase(source.actor_id)
	_stunned.erase(source.actor_id)


func _prune_cooldowns(tick: int) -> void:
	for id: int in _cooldowns.keys():
		var groups: Dictionary = _cooldowns[id]
		for group: StringName in groups.keys():
			if int(groups[group]) <= tick:
				groups.erase(group)
		if groups.is_empty():
			_cooldowns.erase(id)


func _valid_next_tick(tick: int) -> bool:
	return not _tick_open and _generation >= 0 and tick >= 0 and tick <= MAX_TICK and (_last_tick < 0 or tick == _last_tick + 1)


static func _find(ref: ActorRef, combatants: Dictionary) -> Combatant:
	var actor: Combatant = combatants.get(ref.actor_id)
	if actor == null or actor.state == null or not actor.actor().equals(ref):
		return null
	return actor


static func _validate_target(source: Combatant, target: Combatant, def: ActionDef,
		contact: bool = false, check_range: bool = true) -> StringName:
	if source == null or not source.is_alive():
		return IntentRejection.ACTOR_DEAD
	if def.delivery_kind == ActionDef.SELF:
		return &"" if target == source and source.state.uses_typed_stats() and source.position.is_finite() \
			else IntentRejection.INVALID_PAYLOAD
	if target == null:
		return IntentRejection.TARGET_MISSING
	if not target.is_alive():
		return IntentRejection.TARGET_DEAD
	if target.team == source.team:
		return IntentRejection.TARGET_FRIENDLY
	if not source.state.uses_typed_stats() or not target.state.uses_typed_stats():
		return IntentRejection.INVALID_PAYLOAD
	if not source.position.is_finite() or not target.position.is_finite():
		return IntentRejection.INVALID_PAYLOAD
	if check_range and not TargetSelector.within_reach(source.position, target.position, def.contact_reach_units() if contact else def.range_units):
		return IntentRejection.OUT_OF_REACH
	if def.area_dash_first_contact and source.position.distance_to(target.position) + CombatConstants.EPS < def.area_dash_min_range:
		return IntentRejection.OUT_OF_REACH
	return &""


static func _sorted_ids(values: Dictionary) -> Array[int]:
	var ids: Array[int] = []
	for id: int in values:
		ids.append(id)
	ids.sort()
	return ids
