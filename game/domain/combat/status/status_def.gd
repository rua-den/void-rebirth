class_name StatusDef
extends RefCounted
## N2 (V101-D53) authored status application. Data only: stacking (refresh, keep the
## maximum), boss handling and the Burn pulse interval are fixed rules, not fields.

const SLOW: StringName = &"slow"
const BURN: StringName = &"burn"
const STUN: StringName = &"stun"
const ARMOR_BREAK: StringName = &"armor_break"
const HASTE: StringName = &"haste"
const IDS: Array[StringName] = [SLOW, BURN, STUN, ARMOR_BREAK, HASTE]
const MAX_STUN_TICKS: int = 30
const BURN_PULSE_TICKS: int = 30

var status_id: StringName = &""
## Stun has none and requires zero.
var magnitude_bps: int = 0
var duration_ticks: int = 0
## Haste only: also raise cast speed.
var haste_cast_speed: bool = false
## Haste only (V101-D73): extra resource, in hundredths, for each normal impact that counts as a
## hit while this entry is active.
var normal_gain_x100: int = 0
const ENDLESS: StringName = &"extend_on_kill"
const APEX: StringName = &"normal_fork"
var haste_effect: StringName = &""


static func create(p_status_id: StringName, p_magnitude_bps: int, p_duration_ticks: int,
		p_haste_cast_speed: bool = false, p_normal_gain_x100: int = 0) -> StatusDef:
	var def := StatusDef.new()
	def.status_id = p_status_id
	def.magnitude_bps = p_magnitude_bps
	def.duration_ticks = p_duration_ticks
	def.haste_cast_speed = p_haste_cast_speed
	def.normal_gain_x100 = p_normal_gain_x100
	return def


func validate(source: String, path: String) -> ValidationResult:
	var result := ValidationResult.new()
	if haste_effect != &"" and (status_id != HASTE or haste_effect not in [ENDLESS, APEX]):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".haste_effect", "Unknown Haste effect.")
	if not IDS.has(status_id):
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, path + ".status_id", "Unknown status.")
		return result
	# A Burn is a damage coefficient; the others are shares of one stat.
	var lower := 0 if status_id == STUN else 1
	var upper := 0 if status_id == STUN else (DamageRequest.MAX_COEFFICIENT_BPS if status_id == BURN else StatRegistry.BPS)
	if magnitude_bps < lower or magnitude_bps > upper:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".magnitude_bps", "Magnitude outside status bounds.")
	var longest := MAX_STUN_TICKS if status_id == STUN else ActionTiming.MAX_BASE_TICKS
	if duration_ticks < 1 or duration_ticks > longest:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".duration_ticks", "Duration outside status bounds.")
	if haste_cast_speed and status_id != HASTE:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".haste_cast_speed", "Only Haste raises cast speed.")
	if normal_gain_x100 < 0 or normal_gain_x100 > StatRegistry.MAX_VALUE or (normal_gain_x100 > 0 and status_id != HASTE):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, path + ".normal_gain_x100",
			"Only Haste carries a bounded normal-hit gain.")
	return result


## One authored list names each status at most once.
static func validate_list(list: Array[StatusDef], source: String, path: String) -> ValidationResult:
	var result := ValidationResult.new()
	var seen: Dictionary = {}
	for index: int in list.size():
		var def := list[index]
		var entry := "%s[%d]" % [path, index]
		if def == null or seen.has(def.status_id):
			result.add(ValidationResult.CODE_NULL_VALUE if def == null else ValidationResult.CODE_OUT_OF_RANGE,
				source, entry, "Null or repeated status.")
			continue
		seen[def.status_id] = true
		result.merge(def.validate(source, entry))
	return result


static func copy_list(list: Array[StatusDef]) -> Array[StatusDef]:
	var copy: Array[StatusDef] = []
	for def: StatusDef in list:
		copy.append(null if def == null else create(def.status_id, def.magnitude_bps,
			def.duration_ticks, def.haste_cast_speed, def.normal_gain_x100))
		if def != null:
			copy.back().haste_effect = def.haste_effect
	return copy
