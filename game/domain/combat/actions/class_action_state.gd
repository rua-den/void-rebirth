class_name ClassActionState
extends RefCounted
## W1 C05/C09: attempt-local class-active slots and one resource pool.
## Only the trusted host registers an already-validated learned/loadout projection.
## No skill learning, permanent class state, independent clock or persistence here.
## Amount units are the registrant's; a ClassResourceRule pool uses hundredths (V101-D46).

const MAX_RANK_1_SLOTS: int = 2
const NOT_LOADED: StringName = &"class_action_not_loaded"
const WRONG_RESOURCE: StringName = &"class_action_wrong_resource"
const INSUFFICIENT_RESOURCE: StringName = &"class_action_insufficient_resource"

var _action_ids: Array[StringName] = []
var _resource_id: StringName = &""
var _capacity: int = 0
var _amount: int = 0
var _regen_amount: int = 0
var _interval_ticks: int = 0
var _next_regen_tick: int = -1
## Null keeps a time-regeneration pool with no combat generation.
var _rule: ClassResourceRule
var _last_generation_tick: int = -1
var _last_hit_tick: int = -1


## A rule must describe this same pool; disagreeing numbers reject the registration.
static func create(
	rank_id: StringName, action_ids: Array[StringName], resource_id: StringName,
	capacity: int, initial: int, regen_amount: int, interval_ticks: int,
	rule: ClassResourceRule = null
) -> ClassActionState:
	# Base has no class-active slots; future ranks are not playable.
	if rank_id != &"rank_1" or action_ids.size() > MAX_RANK_1_SLOTS:
		return null
	if resource_id == &"" or capacity <= 0 or capacity > StatRegistry.MAX_VALUE:
		return null
	if initial < 0 or initial > capacity or regen_amount < 0 or regen_amount > capacity:
		return null
	if interval_ticks <= 0 or interval_ticks > ActionTiming.MAX_BASE_TICKS:
		return null
	var seen: Dictionary = {}
	for id: StringName in action_ids:
		if id == &"" or seen.has(id):
			return null
		seen[id] = true
	if rule != null and (not rule.is_valid() or rule.resource_id != resource_id
			or rule.capacity_x100 != capacity or rule.initial_x100 != initial
			or rule.regen_x100 != regen_amount or rule.regen_interval_ticks != interval_ticks):
		return null
	var state := ClassActionState.new()
	state._action_ids = action_ids.duplicate()
	state._resource_id = resource_id
	state._capacity = capacity
	state._amount = initial
	state._regen_amount = regen_amount
	state._interval_ticks = interval_ticks
	state._rule = rule.duplicate_rule() if rule != null else null
	return state


## Validate an equipment update without changing the clock, balance or combat gains.
func accepts_regen(rule: ClassResourceRule) -> bool:
	return rule != null and rule.is_valid() and rule.resource_id == _resource_id \
		and rule.capacity_x100 == _capacity and rule.regen_interval_ticks == _interval_ticks


func replace_regen(rule: ClassResourceRule) -> void:
	if accepts_regen(rule):
		_regen_amount = rule.regen_x100


func amount() -> int:
	return _amount


## Called once per valid contiguous host tick before intents start. First tick
## anchors the interval; no free regeneration at spawn or on duplicate ticks.
func advance_tick(tick: int) -> void:
	if _next_regen_tick < 0:
		_next_regen_tick = tick + _interval_ticks
	elif tick == _next_regen_tick:
		_amount = mini(_capacity, _amount + _regen_amount)
		_next_regen_tick += _interval_ticks


## V101-D47: called once per tick with that tick's resolved impacts, before deaths are
## consumed. The hit-taken loss applies first, then the summed gains, then the clamp.
## `normal_gain_x100` (V101-D73) is paid once for each counted impact of a NORMAL action.
@warning_ignore("integer_division")
func generate(tick: int, owner: Combatant, outcomes: Array[ActionImpact], combatants: Dictionary,
		status_damage: Array[ActionImpact] = [], normal_gain_x100: int = 0) -> void:
	if _rule == null or tick <= _last_generation_tick or owner == null or not owner.is_alive():
		return
	_last_generation_tick = tick
	var me := owner.actor()
	var hits: Dictionary = {}  # delivery key of one action impact -> any victim struck from behind
	var normal_hits: Dictionary = {}  # the keys among them that a normal attack made
	var taken := 0
	var kills := 0
	for outcome: ActionImpact in outcomes:
		var damage := outcome.damage
		if damage == null or not damage.accepted or damage.applied <= 0:
			continue
		if damage.target.equals(me):
			taken += 1
			continue
		if not outcome.action.source.equals(me):
			continue
		var victim: Combatant = combatants.get(damage.target.actor_id)
		if victim == null or victim.team == owner.team:
			continue
		if damage.killed:
			kills += 1
		if _counts_as_hit(outcome):
			var key: Variant = outcome.action.delivery_key()
			hits[key] = bool(hits.get(key, false)) or ActorFacing.from_behind(
				victim.position, victim.facing, owner.position)
			if outcome.action.definition.category == ActionDef.NORMAL:
				normal_hits[key] = true
	# V101-D53: status damage is not a hit; only its kills count (D47).
	for pulse: ActionImpact in status_damage:
		if pulse.damage.killed and pulse.action.source.equals(me):
			kills += 1
	var combos := 0
	if not hits.is_empty():
		# Hits sharing a tick are zero ticks apart; only the first can break the chain.
		var chained := _last_hit_tick >= 0 and tick - _last_hit_tick <= _rule.combo_window_ticks
		combos = hits.size() if chained else hits.size() - 1
		_last_hit_tick = tick
	var gain := (hits.size() * _rule.gain_hit_dealt_x100 + combos * _rule.gain_combo_x100
		+ hits.values().count(true) * _rule.gain_behind_x100
		+ taken * _rule.gain_hit_taken_x100 + kills * _rule.gain_kill_x100
		+ normal_hits.size() * normal_gain_x100)
	if taken > 0:
		_amount -= _amount * _rule.loss_hit_taken_bps / StatRegistry.BPS
	_amount = mini(_capacity, _amount + gain)


## Primary hits of a normal or weapon active only: mastery splash, ground-zone pulses
## (later ordinals of a zone action) and class actives never count.
func _counts_as_hit(outcome: ActionImpact) -> bool:
	var action := outcome.action
	if outcome.mastery_secondary or outcome.repeat_projectile_damage or (action.area_zone != null and action.impact_index > 0):
		return false
	if action.definition.category not in [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE]:
		return false
	return _rule.gain_delivery_kind == &"" or action.definition.delivery_kind == _rule.gain_delivery_kind


## Called at the scheduler's final accepted-start boundary only. Rejection
## is mutation-free. Weapon actions never call this function.
func try_debit(def: ActionDef) -> StringName:
	if def == null or def.category != ActionDef.CLASS_ACTIVE or not _action_ids.has(def.action_id):
		return NOT_LOADED
	if def.resource_id != _resource_id:
		return WRONG_RESOURCE
	if def.resource_cost <= 0 or def.resource_cost > StatRegistry.MAX_VALUE:
		return IntentRejection.INVALID_PAYLOAD
	if def.resource_cost > _amount:
		return INSUFFICIENT_RESOURCE
	_amount -= def.resource_cost
	return &""
