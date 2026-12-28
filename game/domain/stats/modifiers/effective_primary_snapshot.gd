class_name EffectivePrimarySnapshot
extends RefCounted
## C03 W2 allocation-only authority. No base/growth or gear primary stats are
## inferred here. Zero is known when published; an absent snapshot is unknown.

const SCALE: int = StatRegistry.BPS
const MAX_Q: int = StatRegistry.MAX_VALUE * SCALE


class PassiveTerm extends RefCounted:
	var attribute_id: StringName = &""
	var percent_bps: int = 0

	static func create(id: StringName, bps: int) -> PassiveTerm:
		var term := PassiveTerm.new()
		term.attribute_id = id
		term.percent_bps = bps
		return term


var _family_id: StringName = &""
var _values_q: Dictionary[StringName, int] = {}


## Only trusted composition supplies the committed family and its one passive
## group. A family may have no primary terms, but cannot borrow another's group.
static func from_allocation(allocation: AttributeAllocation, committed_family_id: StringName,
		passive_family_id: StringName, terms: Array[PassiveTerm], diagnostics: ValidationResult,
		core_terms: Array[PassiveTerm] = []) -> EffectivePrimarySnapshot:
	if allocation == null or committed_family_id == &"" or passive_family_id != committed_family_id:
		diagnostics.add(ValidationResult.CODE_UNKNOWN_KIND, "effective_primary", "inputs",
			"Validated allocation and a matching committed-family passive group required.")
		return null
	var earned := allocation.earned()
	var points := allocation.allocations()
	if earned < 0 or earned > AttributeAllocation.MAX_EARNED or points.size() != AttributeAllocation.IDS.size():
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "effective_primary", "allocation", "Invalid allocation ledger.")
		return null
	var allocated := 0
	for id: StringName in AttributeAllocation.IDS:
		var raw: Variant = points.get(id)
		if typeof(raw) != TYPE_INT or raw < 0 or raw > earned:
			diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "effective_primary", String(id), "Invalid allocation value.")
			return null
		allocated += int(raw)
	if allocated > earned or terms.size() > AttributeAllocation.IDS.size():
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "effective_primary", "inputs", "Allocation or passive group outside bounds.")
		return null
	var passives: Dictionary[StringName, int] = {}
	# Validate independently so the same attribute can occur once in each source.
	if not _add_group(passives, terms, "family", diagnostics) or not _add_group(passives, core_terms, "core", diagnostics):
		return null
	var snapshot := EffectivePrimarySnapshot.new()
	snapshot._family_id = committed_family_id
	for id: StringName in AttributeAllocation.IDS:
		snapshot._values_q[id] = int(points[id]) * (SCALE + passives.get(id, 0))
	snapshot._values_q.make_read_only()
	var issues := snapshot.validate()
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	return snapshot


static func _add_group(totals: Dictionary[StringName, int], terms: Array[PassiveTerm],
		source: String, diagnostics: ValidationResult) -> bool:
	var seen := {}
	for term: PassiveTerm in terms:
		if term == null or not AttributeAllocation.IDS.has(term.attribute_id) or term.percent_bps <= 0 \
				or term.percent_bps > StatRegistry.MAX_PERCENT_BPS - totals.get(term.attribute_id, 0):
			diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "effective_primary", source, "Invalid primary passive term.")
			return false
		if seen.has(term.attribute_id):
			diagnostics.add(ValidationResult.CODE_DUPLICATE_ID, "effective_primary", source, "Repeated primary in one group.")
			return false
		seen[term.attribute_id] = true
		totals[term.attribute_id] = totals.get(term.attribute_id, 0) + term.percent_bps
	return true


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if _family_id == &"" or _values_q.size() != AttributeAllocation.IDS.size():
		result.add(ValidationResult.CODE_UNKNOWN_KIND, "effective_primary", "shape",
			"Committed family and exactly four effective primary values required.")
		return result
	for id: StringName in AttributeAllocation.IDS:
		var q := value_q(id)
		if q < 0 or q > MAX_Q:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, "effective_primary", String(id), "Missing or unbounded primary value.")
	return result


func family_id() -> StringName:
	return _family_id


func value_q(id: StringName) -> int:
	return _values_q.get(id, -1)


func duplicate_snapshot() -> EffectivePrimarySnapshot:
	var copy := EffectivePrimarySnapshot.new()
	copy._family_id = _family_id
	copy._values_q = _values_q.duplicate()
	copy._values_q.make_read_only()
	return copy
