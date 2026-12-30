extends RefCounted
## Hosted Farm evidence. One clock epoch per running application. Only complete cycles enter saves.
const VERSION := 1
const WINDOW := 5
const CAP_SECONDS := preload("res://game/application/farm/farm_rates.gd").CAP_SECONDS
const CHANNELS := ["xp", "gold", "cogs"]
# Even the maximum rate times the capped tick count fits in a signed 64-bit product.
const RATE_LIMIT := 1000000000
const UTC_LIMIT := 253402300799

var utc_now: Callable = Time.get_unix_time_from_system
var uptime: Callable = Time.get_ticks_msec
var suspended_ms := -1
var summary: Dictionary = {}
var _scope: Dictionary = {}


static func initial() -> Dictionary:
	return {"version": VERSION, "windows": {}, "source": ""}


static func initial_clock() -> Dictionary:
	return {"last_seen_utc": 0, "max_seen_utc": 0, "active": true, "last_grant_id": "", "recipient": ""}


static func valid_clock(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 5 or not data.get("active") is bool \
			or not data.get("last_grant_id") is String or not data.get("recipient") is String:
		return false
	for key: String in ["last_seen_utc", "max_seen_utc"]:
		if not SaveWireNumbers.is_safe_integer(data.get(key)) or data[key] < 0 or data[key] > UTC_LIMIT:
			return false
	if data.last_seen_utc > data.max_seen_utc:
		return false
	if data.last_grant_id == "":
		return data.recipient == ""
	var anchor := int(String(data.last_grant_id).trim_prefix("offline|"))
	return anchor > 0 and anchor + 60 <= data.max_seen_utc and data.last_grant_id == "offline|%d" % anchor \
		and not data.recipient.is_empty()


static func valid(data: Variant, world: Dictionary = {}) -> bool:
	if not data is Dictionary or data.size() != 3 or data.get("version") != VERSION \
			or not data.get("windows") is Dictionary or not data.get("source") is String:
		return false
	for area: Variant in data.windows:
		if not area is String or StringName(area) not in AreaCatalog.AREA_IDS:
			return false
		if not world.is_empty() and not world.get("areas", {}).get(area, {}).get("cleared", false):
			return false
		var rows: Variant = data.windows[area]
		if not rows is Array or rows.is_empty() or rows.size() > WINDOW:
			return false
		for sample: Variant in rows:
			if not sample is Array or sample.size() != 3:
				return false
			for value: Variant in sample:
				if not SaveWireNumbers.is_safe_integer(value) or value < 0 or value > RATE_LIMIT:
					return false
	return data.source == best(data).area


static func best(data: Dictionary) -> Dictionary:
	var result := {"area": "", "rates": [], "count": 0}
	for id: StringName in AreaCatalog.AREA_IDS:
		var rows: Array = data.windows.get(String(id), [])
		result.count = maxi(result.count, rows.size())
		if rows.size() != WINDOW:
			continue
		var rates: Array[int] = []
		for index: int in CHANNELS.size():
			var values: Array[int] = []
			for sample: Array in rows:
				values.append(int(sample[index]))
			values.sort()
			rates.append(values[2])
		if result.rates.is_empty() or rates[0] > result.rates[0]:
			result.area = String(id)
			result.rates = rates
	return result


func interrupt() -> void:
	_scope = {}


## The following wave start proves that the entire rest was played, including its last tick.
func start(row: Dictionary, area: String, attempt: int, cycle: int, tick: int, retry: bool) -> bool:
	var old := _scope
	interrupt()
	if retry or not row.world_progress.areas.get(area, {}).get("cleared", false):
		return false
	_scope = {"id": row.character_id, "area": area, "attempt": attempt, "cycle": cycle, "tick": tick,
		"amounts": [0, 0, 0], "end": -1}
	if old.is_empty() or old.id != row.character_id or old.area != area or old.attempt != attempt \
			or old.cycle + 1 != cycle or old.end <= old.tick or tick - old.end != WaveFixture.FARM_INTERMISSION_TICKS:
		return false
	return record(row.offline, area, old.amounts, tick - old.tick)


func credit(event: Dictionary) -> void:
	if _scope.is_empty() or _scope.end >= 0:
		return
	var direct: Dictionary = event.get("wallet_credit", {})
	_scope.amounts[0] += int(event.exp)
	_scope.amounts[1] += int(direct.get("gold", 0)) + int(direct.get("capped_gold", 0))
	_scope.amounts[2] += int(direct.get("cogs", 0)) + int(direct.get("capped_cogs", 0))


func complete(attempt: int, cycle: int, tick: int) -> void:
	if not _scope.is_empty() and attempt == _scope.attempt and cycle == _scope.cycle:
		_scope.end = tick


@warning_ignore("integer_division")
static func record(data: Dictionary, area: String, amounts: Array, ticks: int) -> bool:
	if ticks <= WaveFixture.FARM_INTERMISSION_TICKS or amounts.size() != 3 or StringName(area) not in AreaCatalog.AREA_IDS:
		return false
	var rates: Array[int] = []
	for amount: int in amounts:
		if amount < 0 or amount > SaveWireNumbers.MAX_SAFE_INTEGER or amount * 1000 / ticks > RATE_LIMIT:
			return false
		rates.append(amount * 1000 / ticks)
	var window: Array = data.windows.get(area, [])
	window.append(rates)
	if window.size() > WINDOW:
		window.pop_front()
	data.windows[area] = window
	data.source = best(data).area
	return true


func stamp(profile: Dictionary, active := true) -> void:
	var now := clampi(int(utc_now.call()), 0, UTC_LIMIT)
	var clock: Dictionary = profile.offline_clock
	clock.last_seen_utc = now
	clock.max_seen_utc = maxi(clock.max_seen_utc, now)
	clock.active = active


## A caller-owned detached candidate only. The owner publishes this report after durable replacement.
@warning_ignore("integer_division")
func settle(candidate: Dictionary, diag: ValidationResult) -> Dictionary:
	var clock: Dictionary = candidate.offline_clock
	var anchor := int(clock.max_seen_utc)
	var interrupted := bool(clock.active)
	stamp(candidate)
	var elapsed := int(clock.last_seen_utc) - anchor
	if elapsed < -300:
		return {"warning": "Clock moved backwards. No time-away rewards."}
	if interrupted or anchor <= 0 or elapsed < 60 or int(clock.last_seen_utc) == 0:
		return {}
	if suspended_ms >= 0:
		var duration := int(uptime.call()) - suspended_ms
		if duration < 0 or absi(duration / 1000 - elapsed) > 300:
			return {"warning": "Clock changed during suspension. No time-away rewards."}
	var recipient := String(candidate.last_character_id)
	var row: Dictionary = candidate.characters.get(recipient, {})
	var id := "offline|%d" % anchor
	if row.is_empty() or row.offline.source.is_empty() or clock.last_grant_id == id:
		return {}
	var measured := best(row.offline)
	elapsed = mini(elapsed, CAP_SECONDS)
	var report := {"seconds": elapsed, "area": measured.area, "levels": 0, "overflow": {}}
	for index: int in CHANNELS.size():
		report[CHANNELS[index]] = int(measured.rates[index]) * elapsed * 60 / 2000
	var rank := StringName(row.rank_id)
	var table := ExpFixtureData.for_rank(ExpFixtureData.w1_table(), rank)
	var record_row := ProgressionRecord.from_dict(row, table, diag)
	var allocation := AttributeAllocation.restore(row.level, rank, row.earned_attribute_points,
		row.attribute_allocations, row.unspent_attribute_points, diag)
	if record_row == null or allocation == null:
		return {}
	var award := LevelingService.apply_exp(record_row, table, report.xp)
	diag.merge(award.diagnostics)
	if not award.accepted:
		return {}
	var before := row.duplicate(true)
	if award.levels_gained > 0 and not allocation.grant_levels(row.level, record_row.level, rank):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "offline", "level", "Invalid level transition.")
		return {}
	row.level = record_row.level
	row.exp = record_row.exp_points
	row.earned_attribute_points = allocation.earned()
	row.unspent_attribute_points = allocation.unspent()
	report.levels = award.levels_gained
	var reserve := mini(award.discarded, SaveWireNumbers.MAX_SAFE_INTEGER - int(row.exp_reserve))
	row.exp_reserve += reserve
	report.overflow.xp = award.discarded - reserve
	report.xp -= report.overflow.xp
	for key: String in ["gold", "cogs"]:
		var balance := int(row.wallet[key])
		var paid := mini(report[key], SaveWireNumbers.MAX_SAFE_INTEGER - balance)
		report.overflow[key] = report[key] - paid
		report[key] = paid
		row.wallet[key] = str(balance + paid)
	report.milestones = MilestoneRules.grant(row, MilestoneRules.transitions(before, row))
	clock.last_grant_id = id
	clock.recipient = recipient
	return report
