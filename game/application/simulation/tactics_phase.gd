extends RefCounted
## One attempt. Bound definitions are supplied anew each decision, including after a swap.
const Rules = preload("res://game/controllers/idle/tactics_rules.gd")
const Evaluator = preload("res://game/controllers/idle/tactics_evaluator.gd")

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
		definitions: Dictionary, weapon: ActionDef, normal: ActionDef, statuses: ActorStatuses) -> void:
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
	for foe: Combatant in foes:
		var blocks := {}
		for slot: String in slots:
			blocks[slot] = _reason(scheduler, tick, slots[slot], source, foe, haste)
		var distance := source.position.distance_to(foe.position)
		var eligible := foe.position.length() <= _params.leash_limit() \
			or (ranged and TargetSelector.within_reach(source.position, foe.position, source.attack_range)) \
			or EnemyArchetypeContent.is_rift(foe.definition_id)
		blocks.make_read_only()
		var facts := {"id": foe.actor_id(), "hp": foe.state.hp(), "max_hp": foe.state.max_hp(),
			"boss": AutoSkillPolicy.is_boss(foe.definition_id), "elite": foe.elite_affix != &"",
			"ranged": _ranged.has(foe.definition_id), "distance": distance,
			"eligible": eligible, "blocks": blocks}
		facts.make_read_only()
		snap.foes.append(facts)
	snap.foes.make_read_only()
	snap.make_read_only()
	decision_tick = tick
	decision = Evaluator.evaluate(draft, snap)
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
