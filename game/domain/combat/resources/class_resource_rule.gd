class_name ClassResourceRule
extends RefCounted
## N3 / V101-D46, D47: one authored class resource row, detached and validated. Amounts are
## hundredths of a point, the loss is in bps and windows are host ticks. Content owns which
## class uses which row; this type and the pool never read a class id.

const KEYS: Array[StringName] = [
	&"resource_id", &"capacity_x100", &"initial_x100", &"regen_x100", &"regen_interval_ticks",
	&"gain_hit_dealt_x100", &"gain_hit_taken_x100", &"gain_kill_x100", &"gain_combo_x100",
	&"combo_window_ticks", &"gain_behind_x100", &"loss_hit_taken_bps", &"gain_delivery_kind",
]
const ID_KEYS: Array[StringName] = [&"resource_id", &"gain_delivery_kind"]
## Empty counts hits of every delivery; otherwise hit, combo and behind gains need this one.
const DELIVERY_FILTERS: Array[StringName] = [&"", ActionDef.MELEE, ActionDef.PROJECTILE, ActionDef.INSTANT]

var resource_id: StringName = &""
var capacity_x100: int = 0
var initial_x100: int = 0
var regen_x100: int = 0
var regen_interval_ticks: int = 0
var gain_hit_dealt_x100: int = 0
var gain_hit_taken_x100: int = 0
var gain_kill_x100: int = 0
var gain_combo_x100: int = 0
var combo_window_ticks: int = 0
var gain_behind_x100: int = 0
var loss_hit_taken_bps: int = 0
var gain_delivery_kind: StringName = &""


## A row carries exactly KEYS, ids as text and every number as an int. Null otherwise.
static func from_row(row: Dictionary) -> ClassResourceRule:
	if row.size() != KEYS.size():
		return null
	for key: StringName in KEYS:
		if not row.has(key):
			return null
		var type := typeof(row[key])
		if (type != TYPE_STRING and type != TYPE_STRING_NAME) if ID_KEYS.has(key) else type != TYPE_INT:
			return null
	var rule := ClassResourceRule.new()
	rule.resource_id = StringName(row[&"resource_id"])
	rule.capacity_x100 = row[&"capacity_x100"]
	rule.initial_x100 = row[&"initial_x100"]
	rule.regen_x100 = row[&"regen_x100"]
	rule.regen_interval_ticks = row[&"regen_interval_ticks"]
	rule.gain_hit_dealt_x100 = row[&"gain_hit_dealt_x100"]
	rule.gain_hit_taken_x100 = row[&"gain_hit_taken_x100"]
	rule.gain_kill_x100 = row[&"gain_kill_x100"]
	rule.gain_combo_x100 = row[&"gain_combo_x100"]
	rule.combo_window_ticks = row[&"combo_window_ticks"]
	rule.gain_behind_x100 = row[&"gain_behind_x100"]
	rule.loss_hit_taken_bps = row[&"loss_hit_taken_bps"]
	rule.gain_delivery_kind = StringName(row[&"gain_delivery_kind"])
	return rule if rule.is_valid() else null


func is_valid() -> bool:
	if resource_id == &"" or capacity_x100 <= 0 or capacity_x100 > StatRegistry.MAX_VALUE:
		return false
	# Every amount is bounded by the pool, so sums over one tick cannot overflow.
	for amount: int in [initial_x100, regen_x100, gain_hit_dealt_x100, gain_hit_taken_x100,
			gain_kill_x100, gain_combo_x100, gain_behind_x100]:
		if amount < 0 or amount > capacity_x100:
			return false
	if regen_interval_ticks <= 0 or regen_interval_ticks > ActionTiming.MAX_BASE_TICKS:
		return false
	if combo_window_ticks < 0 or combo_window_ticks > ActionTiming.MAX_BASE_TICKS:
		return false
	if gain_combo_x100 > 0 and combo_window_ticks == 0:
		return false
	if loss_hit_taken_bps < 0 or loss_hit_taken_bps > StatRegistry.BPS:
		return false
	return DELIVERY_FILTERS.has(gain_delivery_kind)


func duplicate_rule() -> ClassResourceRule:
	var copy := ClassResourceRule.new()
	copy.resource_id = resource_id
	copy.capacity_x100 = capacity_x100
	copy.initial_x100 = initial_x100
	copy.regen_x100 = regen_x100
	copy.regen_interval_ticks = regen_interval_ticks
	copy.gain_hit_dealt_x100 = gain_hit_dealt_x100
	copy.gain_hit_taken_x100 = gain_hit_taken_x100
	copy.gain_kill_x100 = gain_kill_x100
	copy.gain_combo_x100 = gain_combo_x100
	copy.combo_window_ticks = combo_window_ticks
	copy.gain_behind_x100 = gain_behind_x100
	copy.loss_hit_taken_bps = loss_hit_taken_bps
	copy.gain_delivery_kind = gain_delivery_kind
	return copy
