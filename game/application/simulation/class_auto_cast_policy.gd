class_name ClassAutoCastPolicy
extends RefCounted
## V101-D63: which class action the auto-caster requests. Pure choice from detached data and
## read-only combatants; AutoCastPhase checks cost, cooldown and stun, the scheduler validates.
## Behaviour follows the authored delivery and shape only.


## The first slot, in order, that has a legal victim: {"def": ActionDef, "target": ActorRef},
## empty when none. `current` is the controller's living target, `hostiles` every living
## hostile in ascending actor id, `haste_bps` the caster's effective Haste.
static func choose(slots: Array[ActionDef], source: Combatant, current: Combatant,
		hostiles: Array[Combatant], haste_bps: int = 0) -> Dictionary:
	for def: ActionDef in slots:
		var target := pick_target(def, source, current, hostiles, haste_bps)
		if target != null:
			return {"def": def, "target": target}
	return {}


## Null without a controller target. A self-cast targets its caster, and V101-D72 skips it while
## a Haste at least as strong is active. Otherwise the controller
## target if the action covers it, else the nearest covered hostile, then the lowest actor id.
static func pick_target(def: ActionDef, source: Combatant, current: Combatant,
		hostiles: Array[Combatant], haste_bps: int = 0, tick: int = 0) -> ActorRef:
	if current == null:
		return null
	if def.delivery_kind == ActionDef.SELF:
		return null if _covered_by_haste(def, haste_bps) else source.actor()
	if not def.traverse_targets and _covers(def, source, current, tick):
		return current.actor()
	var best: Combatant = null
	var best_distance := INF
	for body: Combatant in hostiles:
		var distance := source.position.distance_squared_to(body.position)
		if distance < best_distance and _covers(def, source, body, tick):
			best = body
			best_distance = distance
	return null if best == null else best.actor()


static func _covered_by_haste(def: ActionDef, haste_bps: int) -> bool:
	return haste_bps > 0 and def.statuses.all(func(status: StatusDef) -> bool:
		return status.status_id == StatusDef.HASTE and status.magnitude_bps <= haste_bps)


## A cast at `victim` would be accepted and, for an area, its frozen shape would hold them.
static func _covers(def: ActionDef, source: Combatant, victim: Combatant, tick: int) -> bool:
	if def.delivery_kind == ActionDef.UTILITY and not def.statuses.is_empty() and victim.mark_until >= tick \
			and victim.mark_bps >= def.statuses[0].magnitude_bps:
		return false
	if not TargetSelector.within_reach(source.position, victim.position, def.range_units):
		return false
	return def.area_shape == null \
		or ActionScheduler.frozen_area_shape(def, source, victim).contains(victim.position)
