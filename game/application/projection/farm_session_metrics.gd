extends RefCounted
## Bounded, volatile observations only. Never owns or writes a reward, clock or profile.
const LIMIT := SaveWireNumbers.MAX_SAFE_INTEGER

var _character: StringName = &""
var _generation := 0
var _attempt := 0
var _last_tick := -1
var _reward_tick := -1
var _started_ms := 0
var _frozen_ms := -1
var _rift_serial := 0
var _rift_floor := 0
var _pending_silver_floor := 0
var _floor_ids: Array[int] = []
var _last_floor_id := 0
var _totals: Dictionary = {}


func reset() -> void:
	_character = &""
	_generation = 0
	_attempt = 0
	_last_tick = -1
	_reward_tick = -1
	_started_ms = 0
	_frozen_ms = -1
	_rift_serial = 0
	_rift_floor = 0
	_pending_silver_floor = 0
	_floor_ids.clear()
	_last_floor_id = 0
	_totals = {"kills": 0, "deaths": 0, "sim_ticks": 0, "gross_xp": 0,
		"xp_applied": 0, "xp_reserve": 0, "xp_capped": 0, "xp_unknown_gross": 0, "xp_unknown_rewards": 0,
		"xp_breakdown_complete": true, "currency_complete": true,
		"direct_gold": 0, "direct_cogs": 0, "capped_gold": 0, "capped_cogs": 0,
		"first_clear_gold": 0, "first_clear_cogs": 0, "filtered": 0,
		"filtered_gold": 0, "filtered_cogs": 0, "admitted": 0,
		"floor_lost": 0, "loot_rejected": 0, "rift_cogs": 0, "rift_silver": 0}


func begin(character: StringName, generation: int, attempt: int, continuation: bool, now: int, rift_serial: int = 0) -> void:
	if character.is_empty() or generation < 1 or attempt < 1:
		return
	if not continuation or _character != character or _frozen_ms >= 0:
		reset()
		_started_ms = now
	_character = character
	_generation = generation
	_attempt = attempt
	_last_tick = -1
	_reward_tick = -1
	_rift_serial = rift_serial


func _active() -> bool:
	return not _character.is_empty() and _frozen_ms < 0


func _matches(step: StepResult) -> bool:
	return _active() and step != null and step.ran and step.character_id == _character \
		and step.generation == _generation and step.attempt_id == _attempt


func _add(key: String, amount: int) -> void:
	_totals[key] = int(_totals[key]) + clampi(amount, 0, LIMIT - int(_totals[key]))


func observe_step(step: StepResult, kills: int, deaths: int) -> bool:
	if not _matches(step) or step.tick <= _last_tick:
		return false
	_last_tick = step.tick
	_add("sim_ticks", 1)
	_add("kills", kills)
	_add("deaths", deaths)
	return true


## Called once, at the already accepted ordinary reward batch boundary. The
## currency arc is only an upper bound for the public direct-credit receipts;
## it includes known filtered conversions, not later milestone/bounty writes.
static func _safe_amount(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value <= LIMIT


static func _text(value: Variant) -> String:
	return String(value) if typeof(value) in [TYPE_STRING, TYPE_STRING_NAME] else ""


func accept_rewards(step: StepResult, receipts: Array[Dictionary], xp: Dictionary, delta: Dictionary) -> void:
	if not _matches(step) or step.tick != _last_tick or step.tick <= _reward_tick:
		return
	_reward_tick = step.tick
	if delta.get("complete", true) != true:
		_totals["currency_complete"] = false
	var ids := {}
	var gross := 0
	var filtered := 0
	var xp_exact := true
	var reported := {"gold": 0, "cogs": 0}
	for event: Dictionary in receipts:
		var id := _text(event.get("spawn_id"))
		if id.is_empty() or ids.has(id):
			_totals["currency_complete"] = false
			xp_exact = false
			continue
		ids[id] = true
		var amount: Variant = event.get("exp")
		if not _safe_amount(amount):
			xp_exact = false
		else:
			if int(amount) > LIMIT - gross:
				xp_exact = false
			gross += mini(int(amount), LIMIT - gross)
		var raw: Variant = event.get("wallet_credit")
		if not raw is Dictionary:
			_totals["currency_complete"] = false
			raw = {}
		for coin: String in reported:
			var paid: Variant = raw.get(coin)
			var capped: Variant = raw.get("capped_" + coin)
			if not _safe_amount(paid):
				_totals["currency_complete"] = false
			else:
				if int(paid) > LIMIT - int(reported[coin]):
					_totals["currency_complete"] = false
				reported[coin] = int(reported[coin]) + mini(int(paid), LIMIT - int(reported[coin]))
			var cap_key := "capped_" + coin
			if not _safe_amount(capped):
				_totals["currency_complete"] = false
			else:
				if int(capped) > LIMIT - int(_totals[cap_key]):
					_totals["currency_complete"] = false
				_add(cap_key, int(capped))
		match StringName(_text(event.get("loot_status"))):
			LootDelivery.STATUS_ADMITTED:
				if not _text(event.get("loot_item_instance_id")).is_empty():
					_add("admitted", 1)
			&"filtered":
				filtered += 1
			LootDelivery.STATUS_REJECTED:
				if not _safe_amount(event.get("loot_floor_id")):
					_add("loot_rejected", 1)
	if gross > LIMIT - int(_totals["gross_xp"]):
		xp_exact = false
	_add("gross_xp", gross)
	var residual := gross
	for part: String in ["applied", "reserve", "capped"]:
		var value: Variant = xp.get(part)
		if not _safe_amount(value) or int(value) > residual or int(value) > LIMIT - int(_totals["xp_" + part]):
			xp_exact = false
		else:
			residual -= int(value)
	if xp_exact and residual == 0:
		for part: String in ["applied", "reserve", "capped"]:
			_add("xp_" + part, int(xp[part]))
	elif gross > 0 or not xp_exact and not receipts.is_empty():
		_totals["xp_breakdown_complete"] = false
		_add("xp_unknown_gross", gross)
		_add("xp_unknown_rewards", receipts.size())
	_add("filtered", filtered)
	for coin: String in reported:
		var observed: Variant = delta.get(coin, 0)
		if not _safe_amount(observed):
			_totals["currency_complete"] = false
			continue
		var actual := int(observed)
		var converted := mini(filtered, actual)
		var bound := maxi(0, actual - converted)
		var direct := mini(int(reported[coin]), bound)
		if converted > LIMIT - int(_totals["filtered_" + coin]) or direct > LIMIT - int(_totals["direct_" + coin]):
			_totals["currency_complete"] = false
		_add("filtered_" + coin, converted)
		_add("direct_" + coin, direct)
		if converted != filtered or int(reported[coin]) != bound:
			_totals["currency_complete"] = false


func first_clear(paid: Vector2i) -> void:
	if _active():
		_add("first_clear_gold", paid.x)
		_add("first_clear_cogs", paid.y)


func floor_added(id: int) -> void:
	if not _active() or id <= _last_floor_id:
		return
	_last_floor_id = id
	_floor_ids.append(id)
	if _floor_ids.size() > FloorLoot.CAPACITY:
		_floor_ids.pop_front()
		_add("floor_lost", 1)


func floor_picked(ids: Array[int]) -> void:
	if not _active():
		return
	for id: int in ids:
		if _floor_ids.has(id):
			_floor_ids.erase(id)
			_add("admitted", 1)


func floor_cleared() -> void:
	if _active():
		_add("floor_lost", _floor_ids.size())
	_floor_ids.clear()


## The caller has committed the existing Rift floor transaction. No ordinary
## enemy reward is counted, and the pending Silver remains run-local until claimed.
func rift_cleared(character: StringName, serial: int, floor_id: int, paid: int, silver_admitted: bool, pending: bool) -> void:
	if not _active() or character != _character or serial != _rift_serial or serial < 1 or floor_id <= _rift_floor:
		return
	_rift_floor = floor_id
	_add("rift_cogs", paid)
	if silver_admitted:
		_add("rift_silver", 1)
		_add("admitted", 1)
	_pending_silver_floor = floor_id if pending else 0


func rift_claimed(character: StringName, serial: int, floor_id: int) -> void:
	if character == _character and serial == _rift_serial and serial > 0 \
			and _pending_silver_floor > 0 and _pending_silver_floor == floor_id:
		_pending_silver_floor = 0
		_add("rift_silver", 1)
		_add("admitted", 1)


func freeze(now: int) -> void:
	if _active():
		_frozen_ms = maxi(now, _started_ms)


func snapshot(now: int) -> Dictionary:
	if _character.is_empty():
		return {"available": false}
	var result := _totals.duplicate()
	result.merge({"available": true, "character_id": String(_character), "generation": _generation,
		"attempt_id": _attempt, "frozen": _frozen_ms >= 0,
		"wall_elapsed_ms": maxi(0, (_frozen_ms if _frozen_ms >= 0 else now) - _started_ms),
		"floor_pending": _floor_ids.size(), "rift_pending": int(_pending_silver_floor > 0),
		"rift_serial": _rift_serial, "memory_only": true})
	return result
