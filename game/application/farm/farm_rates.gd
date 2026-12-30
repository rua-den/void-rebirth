extends RefCounted
## Pure projections. The caller owns completion receipts, save revision and grants.
## Supply only uninterrupted Farm kills and direct drops after the entire rest elapsed.
const CHANNELS := ["xp_x100", "gold", "cogs"]
const WINDOW := 5
const CAP_SECONDS := 4 * 3600
const LIMIT := SaveWireNumbers.MAX_SAFE_INTEGER


static func sample(combat_ticks: int, rest_ticks: int, xp_x100: int, gold: int, cogs: int) -> Dictionary:
	if rest_ticks != WaveFixture.FARM_INTERMISSION_TICKS or combat_ticks < 1 or combat_ticks > LIMIT - rest_ticks:
		return {}
	var rates := {"xp_x100": xp_x100, "gold": gold, "cogs": cogs}
	for key: String in CHANNELS:
		var amount: int = rates[key]
		if amount < 0 or amount > LIMIT:
			return {}
		# LIMIT * 1000 still fits signed int64.
		@warning_ignore("integer_division")
		rates[key] = amount * 1000 / (combat_ticks + rest_ticks)
	return rates if _valid(rates) else {}


static func _valid(rate: Variant) -> bool:
	if not rate is Dictionary or rate.size() != CHANNELS.size():
		return false
	for key: String in CHANNELS:
		if not rate.get(key) is int or rate[key] < 0 or rate[key] > LIMIT:
			return false
	return true


static func append(window: Array, rate: Dictionary) -> Array:
	if window.size() > WINDOW or not _valid(rate) or not window.all(_valid):
		return []
	var updated := window.duplicate(true)
	updated.append(rate.duplicate())
	if updated.size() > WINDOW:
		updated.pop_front()
	return updated


static func best(windows: Dictionary) -> Dictionary:
	var chosen := {}
	for area: Variant in windows:
		if not area is String or not AreaCatalog.AREA_IDS.has(StringName(area)):
			return {}
		var entries: Variant = windows[area]
		if not entries is Array or entries.size() > WINDOW or not entries.all(_valid):
			return {}
	for id: StringName in AreaCatalog.AREA_IDS:
		var rows: Array = windows.get(String(id), [])
		if rows.size() != WINDOW:
			continue
		var median := {}
		for key: String in CHANNELS:
			var values: Array[int] = []
			for row: Dictionary in rows:
				values.append(row[key])
			values.sort()
			median[key] = values[2]
		if chosen.is_empty() or median.xp_x100 > chosen.rate.xp_x100:
			chosen = {"area": String(id), "rate": median}
	return chosen


## Before wallet and progression caps. Never serialize the uncapped quote as a balance.
static func quote(rate: Dictionary, elapsed_seconds: int) -> Dictionary:
	if not _valid(rate):
		return {}
	var seconds := 0 if elapsed_seconds < 60 else mini(elapsed_seconds, CAP_SECONDS)
	var amounts := {}
	for key: String in CHANNELS:
		var value: int = rate[key]
		# Reduce 60/2000 to 3/100 and split the product before multiplying.
		@warning_ignore("integer_division")
		var total := (value / 100) * (3 * seconds) + (value % 100) * (3 * seconds) / 100
		amounts[key] = total
	return amounts
