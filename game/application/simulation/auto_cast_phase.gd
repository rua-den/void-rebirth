class_name AutoCastPhase
extends RefCounted
## The auto-cast phase of SimulationHost.step() and the read-only class action status (V101-D63).
## Owns the opted-in actor, its gate and the hold timer. ClassAutoCastPolicy and AutoSkillPolicy
## choose, the scheduler validates.
##
## The scheduler and tick come with each call, as both change with the host's generation. The
## dictionaries are the host's own, mutated in place and never replaced. The callables are plain
## host methods, which hold no reference, so they form no cycle that would keep a host alive.

const Tactics = preload("res://game/application/simulation/tactics_phase.gd")
var tactics: Tactics

const MAX_SHOT_WAIT_TICKS := 40
var _line_wait: Dictionary[StringName, int] = {}

var hold_since: int = -1
var hold_action: StringName = &""  # bound active the hold timer belongs to

# Opt-in auto-cast (weapon active and class slots): one trusted player and a gate that reads only deterministic
# application state (run phase) at the tick boundary. Never persisted, never a timer.
var _actor: ActorRef
var _gate: Callable = Callable()
var _combatants: Dictionary  # actor id (int) -> Combatant
var _bound_actions: Dictionary
var _normal_actions: Dictionary
var _statuses: Dictionary  # actor id -> ActorStatuses
var _find: Callable  # (ActorRef) -> Combatant, null when stale
var _sorted_ids: Callable  # () -> Array[int], ascending actor ids
var _weapon_active: Callable  # (ActorRef) -> ActionDef, the equipped active or null


func _init(combatants: Dictionary, bound_actions: Dictionary, normal_actions: Dictionary,
		statuses: Dictionary, find: Callable, sorted_ids: Callable, weapon_active: Callable) -> void:
	_combatants = combatants
	_bound_actions = bound_actions
	_normal_actions = normal_actions
	_statuses = statuses
	_find = find
	_sorted_ids = sorted_ids
	_weapon_active = weapon_active


## The host has validated the actor. An invalid gate disables auto-cast.
func opt_in(actor: ActorRef, gate: Callable) -> void:
	if not gate.is_valid():
		reset()
		return
	_line_wait.clear()
	_actor = actor.duplicate_ref()
	_gate = gate
	hold_since = -1


func reset() -> void:
	tactics = null
	_line_wait.clear()
	_actor = null
	_gate = Callable()
	hold_since = -1


func forget_actor(actor: ActorRef) -> void:
	if _actor != null and _actor.equals(actor):
		reset()


## Phase 1 of a typed attempt, before the controllers. V101-D63: class slot 1, slot 2, then the
## weapon active; at most one request. A slot request that has not started yet is taken back and
## chosen again, so the victim check reads the positions of the tick it starts on.
func run(scheduler: ActionScheduler, tick: int, delivery: ActionDelivery = null) -> void:
	if _actor == null or not _gate.is_valid():
		return
	if tactics != null:
		if not bool(_gate.call()) or not tactics.draft.auto:
			scheduler.withdraw_auto(_actor, ActionDef.WEAPON_ACTIVE)
			scheduler.withdraw_auto(_actor, ActionDef.CLASS_ACTIVE)
			tactics.decision_tick = -1
			_line_wait.clear()
			return
		var source: Combatant = _find.call(_actor)
		if source != null and tick % 6 == _actor.actor_id % 6:
			var defs: Dictionary = _bound_actions[_actor.actor_id]
			tactics.run(scheduler, tick, source, _living_hostiles(source), defs,
				_weapon_active.call(_actor), defs[_normal_actions[_actor.actor_id]], _statuses.get(_actor.actor_id),
				_line_wait_state.bind(source, tick, delivery), _observe_tactics_line_wait.bind(tick))
		return
	var slotted := scheduler.has_class_slots(_actor)
	if slotted:
		scheduler.withdraw_auto(_actor, ActionDef.CLASS_ACTIVE)
	if not bool(_gate.call()):
		# Pause/intermission/not WAVE: a stale hold must not carry into the next wave.
		hold_since = -1
		_line_wait.clear()
		return
	if slotted and _cast_class_active(scheduler, tick, delivery):
		return
	_cast_equipped_weapon_active(scheduler, tick)


## One detached row per class slot of a living registered actor, in slot order.
## {skill_id (the action id), cost_x100, cooldown_remaining, cooldown_total, ready}; times are
## ticks. `ready` means the auto-caster could request it now, apart from the gate.
func class_action_status(scheduler: ActionScheduler, tick: int, actor: ActorRef,
		source: Combatant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: StringName in scheduler.class_slots(actor):
		var def: ActionDef = _bound_actions[actor.actor_id][id]
		var remaining := maxi(0, scheduler.cooldown_ready_tick(actor, def.cooldown_group) - tick)
		var total := ActionTiming.cooldown_ticks(def.cooldown_ticks, source.state.combat_stats().cooldown_reduction)
		var row := {"skill_id": id, "cost_x100": def.resource_cost, "cooldown_remaining": remaining,
			"cooldown_total": maxi(total, remaining),
			"ready": (_affordable(scheduler, tick, actor, def) and not scheduler.is_stunned(actor, tick)
				and ClassAutoCastPolicy.pick_target(def, source, _living_target(source),
					_living_hostiles(source), _haste_bps(actor), tick) != null)}
		row.make_read_only()
		rows.append(row)
	return rows


## True when a slot can cast: it takes the pending request, over an unstarted auto-cast weapon
## active too. An authored reserve stops lower class slots only when resource alone is missing.
func _cast_class_active(scheduler: ActionScheduler, tick: int, delivery: ActionDelivery) -> bool:
	var source: Combatant = _find.call(_actor)
	if source == null or not source.is_alive() or scheduler.is_stunned(_actor, tick):
		return false
	var slots: Array[ActionDef] = []
	for id: StringName in scheduler.class_slots(_actor):
		var def: ActionDef = _bound_actions[_actor.actor_id][id]
		if _affordable(scheduler, tick, _actor, def) or (def.auto_reserve
				and scheduler.cooldown_ready_tick(_actor, def.cooldown_group) <= tick):
			slots.append(def)
		else:
			_line_wait.erase(id)
	if slots.is_empty():
		return false
	var current := _living_target(source)
	var hostiles := _living_hostiles(source)
	var haste := _haste_bps(_actor)
	for chosen: ActionDef in slots:
		var target: ActorRef = ClassAutoCastPolicy.pick_target(chosen, source, current, hostiles, haste, tick)
		if target == null:
			_line_wait.erase(chosen.action_id)
			continue
		# A released shot can remove a victim before a fixed line lands. Recheck on the
		# next tick while leaving the other slot and manual requests available.
		if _line_shot_pending(chosen, _combatants.get(target.actor_id), source, tick, delivery):
			if not _line_wait.has(chosen.action_id):
				_line_wait[chosen.action_id] = tick
			if _line_wait_active(chosen.action_id, tick):
				continue
		else:
			_line_wait.erase(chosen.action_id)
		if chosen.auto_reserve and scheduler.resource_amount(_actor) < chosen.resource_cost:
			return false  # Leave weapon/normal/manual requests alone. Reevaluate on next tick.
		scheduler.withdraw_auto(_actor, ActionDef.WEAPON_ACTIVE)
		scheduler.submit_auto(_actor, target, chosen)
		return true
	return false


## The same pending impact can disqualify a resource-only reserve in both fallback paths.
func _line_shot_pending(def: ActionDef, target: Combatant, source: Combatant, tick: int,
		delivery: ActionDelivery) -> bool:
	return (delivery != null and target != null and def.area_shape != null and def.area_center_source
		and not def.area_follows_caster and def.area_shape.kind == ImpactShape.Kind.LINE
		and delivery.pending_shot_can_finish(source, target, _statuses.get(target.actor_id()), tick))


## Read-only lookahead uses exactly the existing bound; a new wait would start now.
func _line_wait_active(id: StringName, tick: int) -> bool:
	return tick - _line_wait.get(id, tick) < MAX_SHOT_WAIT_TICKS


## Tactics can examine many foes, but examining a candidate is not observing a wait.
func _line_wait_state(def: ActionDef, target: Combatant, source: Combatant, tick: int,
		delivery: ActionDelivery) -> int:
	if not _line_shot_pending(def, target, source, tick, delivery):
		return Tactics.LineWait.CLEAR
	return Tactics.LineWait.ACTIVE if _line_wait_active(def.action_id, tick) else Tactics.LineWait.CAPPED


## Commit only the pending waits actually encountered by the selected fallback.
## This reuses the same attempt-local timer table, never one entry per possible victim.
func _observe_tactics_line_wait(ids: Array[StringName], tick: int) -> void:
	for id: StringName in _line_wait.keys():
		if id not in ids:
			_line_wait.erase(id)
	for id: StringName in ids:
		if not _line_wait.has(id):
			_line_wait[id] = tick


func _haste_bps(actor: ActorRef) -> int:
	var statuses: ActorStatuses = _statuses.get(actor.actor_id)
	return 0 if statuses == null else statuses.magnitude_bps(StatusDef.HASTE)


func _affordable(scheduler: ActionScheduler, tick: int, actor: ActorRef, def: ActionDef) -> bool:
	return (scheduler.cooldown_ready_tick(actor, def.cooldown_group) <= tick
		and scheduler.resource_amount(actor) >= def.resource_cost)


func _living_target(source: Combatant) -> Combatant:
	var target: Combatant = _find.call(source.target)
	return target if target != null and target.team != source.team and target.is_alive() else null


func _living_hostiles(source: Combatant) -> Array[Combatant]:
	var hostiles: Array[Combatant] = []
	for id: int in _sorted_ids.call():
		var body: Combatant = _combatants[id]
		if body.team != source.team and body.is_alive():
			hostiles.append(body)
	return hostiles


## A silent best-effort submit through the same scheduler path as the manual
## request: it never cancels an in-flight action (the pending request starts at the existing
## action boundary) and records no rejection, so ineligible ticks leave traces unchanged.
func _cast_equipped_weapon_active(scheduler: ActionScheduler, tick: int) -> void:
	var def: ActionDef = _weapon_active.call(_actor)
	if def == null or scheduler.cooldown_ready_tick(_actor, def.cooldown_group) > tick:
		hold_since = -1
		return
	if hold_action != def.action_id:
		# Weapon swap/rebind: the hold belongs to the previous active.
		hold_action = def.action_id
		hold_since = -1
	var source: Combatant = _find.call(_actor)
	# The controller's acquired target stays the precondition (as in the baseline); the policy may only
	# redirect the cast to a better in-range hostile.
	if source.target == null or source.target.is_none():
		hold_since = -1
		return
	var pick := AutoSkillPolicy.choose(AutoSkillPolicy.rule_for(def.origin_family_id), source.target,
		_weapon_rows(source), 0 if hold_since < 0 else tick - hold_since)
	if bool(pick.hold):
		if hold_since < 0:
			hold_since = tick
		return
	var target: ActorRef = pick.target
	if target == null:
		hold_since = -1
		return
	# Same scheduler path as the manual request; the policy only picked the victim.
	var capped := hold_since >= 0 and tick - hold_since \
		>= int(AutoSkillPolicy.rule_for(def.origin_family_id).hold_cap_ticks)
	var code := scheduler.submit_auto(_actor, target, def)
	# A rejected cap cast (queue full, cancel denied) keeps the timer so the cast retries next tick.
	if code == &"" or not capped:
		hold_since = -1


## In-range living hostiles of the auto-casting actor, ascending actor id, with the equipped normal's
## damage against each (authoritative pre-DEF capture, then the victim's DEF; integer, deterministic).
func _weapon_rows(source: Combatant) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var def: ActionDef = _weapon_active.call(source.actor())
	var normal: ActionDef = _bound_actions.get(source.actor_id(), {}).get(_normal_actions.get(source.actor_id(), &""))
	if def == null or normal == null:
		return rows
	var total := ActionDamageMath.capture_authoritative_total(normal, source.state.final_stats(),
		source.state.effective_primary_snapshot()) if normal.uses_pre_defense_math() else -1
	for id: int in _sorted_ids.call():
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
