class_name ClassActionState
extends RefCounted
## W1 C05/C09: attempt-local class-active slots and one resource pool.
## Only the trusted host registers an already-validated learned/loadout projection.
## No skill learning, permanent class state, independent clock or persistence here.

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


static func create(
	rank_id: StringName, action_ids: Array[StringName], resource_id: StringName,
	capacity: int, initial: int, regen_amount: int, interval_ticks: int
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
	var state := ClassActionState.new()
	state._action_ids = action_ids.duplicate()
	state._resource_id = resource_id
	state._capacity = capacity
	state._amount = initial
	state._regen_amount = regen_amount
	state._interval_ticks = interval_ticks
	return state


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
