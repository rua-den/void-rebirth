class_name ActorStatuses
extends RefCounted
## N2 (V101-D53) statuses of one actor in one attempt: one entry per status id, except Haste,
## which keeps one per source action (V101-D72). The host merges an application on the tick
## after it landed; the entry is active through `applied tick + duration`. No clock, HP write or
## stat write here.

const ARMOR_BREAK_SOURCE: StringName = &"status_armor_break"
const HASTE_SOURCE: StringName = &"status_haste"


class Entry extends RefCounted:
	var magnitude_bps: int
	var expires_tick: int
	var haste_cast_speed: bool
	## Haste only (V101-D73).
	var normal_gain_x100: int
	var haste_effect: StringName
	var extensions: int
	## Burn only: the detached action that applied it (caster stats and attribution).
	var action: ActionInstance
	var next_pulse_tick: int


var _entries: Dictionary = {}  # status id -> Entry, every status but Haste
var _hastes: Dictionary = {}  # source action id -> Entry


## Keeps the larger magnitude and the later expiry; a refresh never moves the Burn cadence.
## Burn follows the larger magnitude, then the larger caster MATK. `source_id` separates Hastes
## only; no other status reads it.
func merge(def: StatusDef, magnitude_bps: int, applied_tick: int, action: ActionInstance = null,
		source_id: StringName = &"") -> void:
	var expires := applied_tick + def.duration_ticks
	var haste := def.status_id == StatusDef.HASTE
	var table := _hastes if haste else _entries
	var key := source_id if haste else def.status_id
	var entry: Entry = table.get(key)
	if entry == null:
		entry = Entry.new()
		entry.magnitude_bps = magnitude_bps
		entry.expires_tick = expires
		entry.haste_cast_speed = def.haste_cast_speed
		entry.normal_gain_x100 = def.normal_gain_x100
		entry.haste_effect = def.haste_effect
		entry.action = action
		entry.next_pulse_tick = applied_tick + StatusDef.BURN_PULSE_TICKS
		table[key] = entry
		return
	if haste:
		entry.haste_effect = def.haste_effect
		entry.extensions = 0
	entry.expires_tick = maxi(entry.expires_tick, expires)
	entry.normal_gain_x100 = maxi(entry.normal_gain_x100, def.normal_gain_x100)
	if magnitude_bps > entry.magnitude_bps:
		entry.magnitude_bps = magnitude_bps
		entry.haste_cast_speed = def.haste_cast_speed
		entry.action = action
	elif magnitude_bps == entry.magnitude_bps:
		entry.haste_cast_speed = entry.haste_cast_speed or def.haste_cast_speed
		if action != null and action.source_stats.magic_atk > entry.action.source_stats.magic_atk:
			entry.action = action


## The damage resolver produces one lethal receipt per victim. Do not extend
## another Haste source even if it currently provides the displayed magnitude.
func extend_on_kill(tick: int) -> int:
	for entry: Entry in _hastes.values():
		if entry.haste_effect == StatusDef.ENDLESS and entry.expires_tick >= tick and entry.extensions < 4:
			entry.extensions += 1
			entry.expires_tick += 60
			return entry.extensions
	return 0


func forks_normal(tick: int) -> bool:
	for entry: Entry in _hastes.values():
		if entry.haste_effect == StatusDef.APEX and entry.expires_tick >= tick:
			return true
	return false


## Removes entries whose last active tick is before `tick`; true when any left.
func drop_expired(tick: int) -> bool:
	var dropped := false
	for table: Dictionary in [_entries, _hastes]:
		for id: StringName in table.keys():
			if (table[id] as Entry).expires_tick < tick:
				table.erase(id)
				dropped = true
	return dropped


func is_empty() -> bool:
	return _entries.is_empty() and _hastes.is_empty()


## The effective Haste: the largest active entry, never a sum. Among equals it lasts as long as
## the longest and raises cast speed if any of them does. Null without one.
func _haste() -> Entry:
	var best: Entry = null
	for entry: Entry in _hastes.values():
		if best == null or entry.magnitude_bps > best.magnitude_bps:
			best = Entry.new()
			best.magnitude_bps = entry.magnitude_bps
			best.expires_tick = entry.expires_tick
			best.haste_cast_speed = entry.haste_cast_speed
		elif entry.magnitude_bps == best.magnitude_bps:
			best.expires_tick = maxi(best.expires_tick, entry.expires_tick)
			best.haste_cast_speed = best.haste_cast_speed or entry.haste_cast_speed
	return best


func _entry(status_id: StringName) -> Entry:
	return _haste() if status_id == StatusDef.HASTE else _entries.get(status_id)


func magnitude_bps(status_id: StringName) -> int:
	var entry := _entry(status_id)
	return 0 if entry == null else entry.magnitude_bps


## Last active tick, -1 without the status.
func expires_tick(status_id: StringName) -> int:
	var entry := _entry(status_id)
	return -1 if entry == null else entry.expires_tick


## Share of move speed left: Stun stops the actor, Slow scales it.
func move_speed_factor() -> float:
	if _entries.has(StatusDef.STUN):
		return 0.0
	return float(StatRegistry.BPS - magnitude_bps(StatusDef.SLOW)) / float(StatRegistry.BPS)


func stat_rows() -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	var broken: Entry = _entries.get(StatusDef.ARMOR_BREAK)
	if broken != null:
		rows.append(TypedStatContribution.create(ARMOR_BREAK_SOURCE, StatRegistry.PHYSICAL_DEF,
			StatRegistry.PERCENT_BPS, -broken.magnitude_bps))
	var haste := _haste()
	if haste != null:
		rows.append(TypedStatContribution.create(HASTE_SOURCE, StatRegistry.ATTACK_SPEED,
			StatRegistry.FLAT, haste.magnitude_bps))
		if haste.haste_cast_speed:
			rows.append(TypedStatContribution.create(HASTE_SOURCE, StatRegistry.CAST_SPEED,
				StatRegistry.FLAT, haste.magnitude_bps))
	return rows


## V101-D73: the gain of the largest active Haste that has one (the larger gain among equals),
## whether or not a stronger Haste without one is active. It ends with its own entry.
func normal_gain_x100() -> int:
	var best: Entry = null
	for entry: Entry in _hastes.values():
		if entry.normal_gain_x100 > 0 and (best == null or entry.magnitude_bps > best.magnitude_bps
				or (entry.magnitude_bps == best.magnitude_bps and entry.normal_gain_x100 > best.normal_gain_x100)):
			best = entry
	return 0 if best == null else best.normal_gain_x100


## The Burn entry pulsing on `tick`, consumed once; null otherwise.
func take_burn_pulse(tick: int) -> Entry:
	var entry: Entry = _entries.get(StatusDef.BURN)
	if entry == null or tick != entry.next_pulse_tick:
		return null
	entry.next_pulse_tick += StatusDef.BURN_PULSE_TICKS
	return entry


## Detached read model: status id -> {magnitude_bps, expires_tick}.
func describe() -> Dictionary:
	var result: Dictionary = {}
	var ids: Array = _entries.keys()
	if not _hastes.is_empty():
		ids.append(StatusDef.HASTE)
	for id: StringName in ids:
		var entry := _entry(id)
		var row := {"magnitude_bps": entry.magnitude_bps, "expires_tick": entry.expires_tick}
		row.make_read_only()
		result[id] = row
	result.make_read_only()
	return result
