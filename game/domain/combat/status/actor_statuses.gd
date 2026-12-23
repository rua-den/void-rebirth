class_name ActorStatuses
extends RefCounted
## N2 (V101-D53) statuses of one actor in one attempt: one entry per status id. The host
## merges an application on the tick after it landed; the entry is active through
## `applied tick + duration`. No clock, HP write or stat write here.

const ARMOR_BREAK_SOURCE: StringName = &"status_armor_break"
const HASTE_SOURCE: StringName = &"status_haste"


class Entry extends RefCounted:
	var magnitude_bps: int
	var expires_tick: int
	var haste_cast_speed: bool
	## Burn only: the detached action that applied it (caster stats and attribution).
	var action: ActionInstance
	var next_pulse_tick: int


var _entries: Dictionary = {}  # status id -> Entry


## Keeps the larger magnitude and the later expiry; a refresh never moves the Burn cadence.
## Burn follows the larger magnitude, then the larger caster MATK.
func merge(def: StatusDef, magnitude_bps: int, applied_tick: int, action: ActionInstance = null) -> void:
	var expires := applied_tick + def.duration_ticks
	var entry: Entry = _entries.get(def.status_id)
	if entry == null:
		entry = Entry.new()
		entry.magnitude_bps = magnitude_bps
		entry.expires_tick = expires
		entry.haste_cast_speed = def.haste_cast_speed
		entry.action = action
		entry.next_pulse_tick = applied_tick + StatusDef.BURN_PULSE_TICKS
		_entries[def.status_id] = entry
		return
	entry.expires_tick = maxi(entry.expires_tick, expires)
	if magnitude_bps > entry.magnitude_bps:
		entry.magnitude_bps = magnitude_bps
		entry.haste_cast_speed = def.haste_cast_speed
		entry.action = action
	elif magnitude_bps == entry.magnitude_bps:
		entry.haste_cast_speed = entry.haste_cast_speed or def.haste_cast_speed
		if action != null and action.source_stats.magic_atk > entry.action.source_stats.magic_atk:
			entry.action = action


## Removes entries whose last active tick is before `tick`; true when any left.
func drop_expired(tick: int) -> bool:
	var dropped := false
	for id: StringName in _entries.keys():
		if (_entries[id] as Entry).expires_tick < tick:
			_entries.erase(id)
			dropped = true
	return dropped


func is_empty() -> bool:
	return _entries.is_empty()


func magnitude_bps(status_id: StringName) -> int:
	var entry: Entry = _entries.get(status_id)
	return 0 if entry == null else entry.magnitude_bps


## Last active tick, -1 without the status.
func expires_tick(status_id: StringName) -> int:
	var entry: Entry = _entries.get(status_id)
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
	var haste: Entry = _entries.get(StatusDef.HASTE)
	if haste != null:
		rows.append(TypedStatContribution.create(HASTE_SOURCE, StatRegistry.ATTACK_SPEED,
			StatRegistry.FLAT, haste.magnitude_bps))
		if haste.haste_cast_speed:
			rows.append(TypedStatContribution.create(HASTE_SOURCE, StatRegistry.CAST_SPEED,
				StatRegistry.FLAT, haste.magnitude_bps))
	return rows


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
	for id: StringName in _entries:
		var entry: Entry = _entries[id]
		var row := {"magnitude_bps": entry.magnitude_bps, "expires_tick": entry.expires_tick}
		row.make_read_only()
		result[id] = row
	result.make_read_only()
	return result
