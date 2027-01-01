extends RefCounted
## One attempt. Bound definitions are supplied anew each decision, including after a swap.
const Rules = preload("res://game/controllers/idle/tactics_rules.gd")
const Evaluator = preload("res://game/controllers/idle/tactics_evaluator.gd")

enum LineWait { CLEAR, ACTIVE, CAPPED }

var draft: Dictionary
var counts := {}
var decision := {}
var decision_tick := -1
var bounds: Vector2
var _ranged := EnemyArchetypeContent.hold_ranges()
var _params := WarriorControllerParams.fixture()


func _init(config: Dictionary) -> void:
	draft = config.duplicate(true)


func run(scheduler: ActionScheduler, tick: int, source: Combatant, foes: Array[Combatant],
		definitions: Dictionary, weapon: ActionDef, normal: ActionDef, statuses: ActorStatuses,
		line_wait_state: Callable = Callable(), observe_line_wait: Callable = Callable()) -> void:
	var actor := source.actor()
	if tick % 6 != actor.actor_id % 6 or not source.is_alive() or scheduler.is_stunned(actor, tick):
		return
	if scheduler.has_pressed_pending(actor, ActionDef.WEAPON_ACTIVE):
		return
	scheduler.withdraw_auto(actor, ActionDef.WEAPON_ACTIVE)
	scheduler.withdraw_auto(actor, ActionDef.CLASS_ACTIVE)
	var slots := {}
	if weapon != null:
		slots.weapon = weapon
	var classes := scheduler.class_slots(actor)
	for i in classes.size():
		slots[Rules.CLASS_SLOTS[i]] = definitions[classes[i]]
	var snap := {"hp": source.state.hp(), "max_hp": source.state.max_hp(),
		"resource": scheduler.resource_amount(actor), "current": source.target.actor_id,
		"reach": source.attack_range, "statuses": {} if statuses == null else statuses.describe(),
		"foes": []}
	var haste := 0 if statuses == null else statuses.magnitude_bps(StatusDef.HASTE)
	var ranged := normal.delivery_kind == ActionDef.PROJECTILE
	var pending_by_foe := {}
	for foe: Combatant in foes:
		var blocks := {}
		var reserves: Array[String] = []
		var pending: Array[String] = []
		for slot: String in slots:
			var def: ActionDef = slots[slot]
			blocks[slot] = _reason(scheduler, tick, def, source, foe, haste)
			# Explicit rules keep their existing reason priority. Resource can mask range or Haste;
			# fallback may reserve only for an otherwise legal cast on this particular target.
			if (def.auto_reserve and blocks[slot] == "resource"
					and ClassAutoCastPolicy.pick_target(def, source, foe, [foe], haste, tick) != null):
				var wait: int = line_wait_state.call(def, foe) if line_wait_state.is_valid() else LineWait.CLEAR
				if wait != LineWait.CLEAR:
					pending.append(slot)
				if wait != LineWait.ACTIVE:
					reserves.append(slot)
		pending_by_foe[foe.actor_id()] = pending
		var distance := source.position.distance_to(foe.position)
		var eligible := foe.position.length() <= _params.leash_limit() \
			or (ranged and TargetSelector.within_reach(source.position, foe.position, source.attack_range)) \
			or EnemyArchetypeContent.is_rift(foe.definition_id)
		blocks.make_read_only()
		var facts := {"id": foe.actor_id(), "hp": foe.state.hp(), "max_hp": foe.state.max_hp(),
			"boss": AutoSkillPolicy.is_boss(foe.definition_id), "elite": foe.elite_affix != &"",
			"ranged": _ranged.has(foe.definition_id), "distance": distance,
			"eligible": eligible, "blocks": blocks}
		if not reserves.is_empty():
			reserves.make_read_only()
			facts["reserve_slots"] = reserves
		facts.make_read_only()
		snap.foes.append(facts)
	snap.foes.make_read_only()
	snap.make_read_only()
	decision_tick = tick
	decision = Evaluator.evaluate(draft, snap)
	if observe_line_wait.is_valid():
		observe_line_wait.call(_selected_line_waits(snap, pending_by_foe, slots))
	for id: String in decision.matched:
		counts[id] = counts.get(id, 0) + 1
	for foe: Combatant in foes:
		if foe.actor_id() != decision.target:
			continue
		source.target = foe.actor().duplicate_ref()
		if decision.cast != "":
			var chosen: ActionDef = slots[decision.cast]
			scheduler.submit_auto(actor, actor if chosen.delivery_kind == ActionDef.SELF else source.target, chosen)
		break


## Observe only the selected fallback path up to its first cast or reserve.
## Explicit rules and the pure evaluator continue reading the original reason facts.
func _selected_line_waits(snap: Dictionary, pending_by_foe: Dictionary, slots: Dictionary) -> Array[StringName]:
	var observed: Array[StringName] = []
	if not decision.fallback:
		return observed
	for facts: Dictionary in snap.foes:
		if facts.id != decision.target:
			continue
		for slot: String in Rules.CLASS_SLOTS:
			if slot in decision.held:
				continue
			if slot in pending_by_foe[facts.id]:
				observed.append(slots[slot].action_id)
			if facts.blocks.get(slot) == "" or slot in facts.get("reserve_slots", []):
				break
		break
	return observed


static func _reason(scheduler: ActionScheduler, tick: int, def: ActionDef, source: Combatant,
		foe: Combatant, haste: int) -> String:
	if scheduler.cooldown_ready_tick(source.actor(), def.cooldown_group) > tick:
		return "cooldown"
	if def.resource_cost > 0 and scheduler.resource_amount(source.actor()) < def.resource_cost:
		return "resource"
	if ClassAutoCastPolicy.pick_target(def, source, foe, [foe], haste, tick) == null:
		return "active" if def.delivery_kind == ActionDef.SELF else "out of reach"
	return ""


## A stance modifies just this step. Every position still goes through MoveIntent.
func movement(view: SimulationSnapshot, me: CombatantSnapshot, target: CombatantSnapshot,
		ranged: bool, patrol: float) -> Dictionary:
	var stance: String = decision.stance if decision_tick == view.tick else ""
	var pos := me.actor.position
	var distance := pos.distance_to(target.actor.position)
	var goal := target.actor.position
	var preset: String = draft.preference
	var reach := me.attack_range
	if ranged:
		reach = {"aggressive": 0.6 * reach, "balanced": 0.85 * reach, "defensive": maxf(0, reach - 10)}[preset]
	var retreat := 0.0
	if stance == "close_in":
		reach = 0.0
	elif stance == "kite":
		retreat = 60.0
	elif preset != "aggressive":
		var safe := preset == "defensive"
		if me.actor.hp * 100 < me.actor.max_hp * (60 if safe else 35):
			var nearest := INF
			for other: CombatantSnapshot in view.actors:
				if other.team == me.team or other.actor.hp <= 0 or (not safe and _ranged.has(other.actor.definition_id)):
					continue
				var d := pos.distance_to(other.actor.position)
				if d <= (70 if safe else 50) and d < nearest:
					goal = other.actor.position
					nearest = d
					retreat = 90.0 if safe else 60.0
	if retreat > 0:
		var point := (pos + goal.direction_to(pos) * retreat).limit_length(patrol).clamp(-bounds, bounds)
		return {"point": point, "stop": 0.0} if point.distance_to(goal) > pos.distance_to(goal) else {}
	return {"point": goal, "stop": reach} if distance > reach else {}
