class_name AttributeAllocation
extends RefCounted
## C02 / D12-D16. Point ledger for one character; no EXP, class or HP authority.
## Rank and level are supplied by the progression owner, never modified here.
## W1 fixture starts at zero points; promotion/refund is composed by W2.

const STR: StringName = &"str"
const AGI: StringName = &"agi"
const VIT: StringName = &"vit"
const INT: StringName = &"int"
const IDS: Array[StringName] = [STR, AGI, VIT, INT]
## V101-D105: how many points one menu press may ask for.
const STEPS: Array[int] = [1, 10, 50]
## Aliases of RankRules (V101-D89), the only source of these numbers.
const BASE: StringName = RankRules.BASE
const RANK_1: StringName = RankRules.RANK_1
const BASE_CAP: int = RankRules.BASE_CAP
const RANK_1_CAP: int = RankRules.RANK_1_CAP
const BASE_RATE: int = RankRules.BASE_POINTS
const RANK_1_RATE: int = RankRules.RANK_1_POINTS
## Entitlement at the highest level of the highest rank.
const MAX_EARNED: int = (BASE_CAP - 1) * BASE_RATE + (RANK_1_CAP - BASE_CAP) * RANK_1_RATE \
	+ (RankRules.RANK_2_CAP - RANK_1_CAP) * RankRules.RANK_2_POINTS \
	+ (RankRules.RANK_3_CAP - RankRules.RANK_2_CAP) * RankRules.RANK_3_POINTS

var _earned: int = 0
var _allocations: Dictionary = {STR: 0, AGI: 0, VIT: 0, INT: 0}


## Fixture entitlement from legal level transitions; -1 for unplayable rank/level.
static func earned_for(level: int, rank_id: StringName) -> int:
	return RankRules.earned_attribute_points(level, rank_id)


## Restores a detached ledger from already-decoded integer values, including the redundant
## unspent field for wire corruption detection. JSON type conversion belongs to the codec.
static func restore(
	level: int, rank_id: StringName, earned: int, allocations: Dictionary,
	unspent_points: int, diagnostics: ValidationResult
) -> AttributeAllocation:
	var expected := earned_for(level, rank_id)
	if expected < 0 or earned != expected:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "attributes", "earned_attribute_points", "Rank/level entitlement mismatch.")
		return null
	if allocations.size() != IDS.size():
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "attributes", "attribute_allocations", "Exactly four attributes required.")
		return null
	var sum: int = 0
	for id: StringName in IDS:
		if not allocations.has(id) or typeof(allocations[id]) != TYPE_INT:
			diagnostics.add(ValidationResult.CODE_UNKNOWN_KIND, "attributes", String(id), "Integer allocation required.")
			return null
		var value: int = allocations[id]
		if value < 0 or value > earned:
			diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "attributes", String(id), "Allocation outside earned points.")
			return null
		sum += value
	if sum > earned or unspent_points != earned - sum:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "attributes", "unspent_attribute_points", "Points must be conserved.")
		return null
	var ledger := AttributeAllocation.new()
	ledger._earned = earned
	for id: StringName in IDS:
		ledger._allocations[id] = int(allocations[id])
	return ledger


func earned() -> int:
	return _earned


func points(id: StringName) -> int:
	if not IDS.has(id):
		return -1
	return int(_allocations[id])


func unspent() -> int:
	var used: int = 0
	for id: StringName in IDS:
		used += int(_allocations[id])
	return _earned - used


func allocations() -> Dictionary:
	return _allocations.duplicate()


## No negative allocation or ordinary respec. Reject unchanged.
func allocate(id: StringName, amount: int) -> bool:
	if not IDS.has(id) or amount <= 0 or amount > unspent():
		return false
	_allocations[id] = int(_allocations[id]) + amount
	return true


## Called once by the progression owner after an authorized level transition.
## Replay of an already-applied transition is rejected by the old entitlement check.
func grant_levels(old_level: int, new_level: int, rank_id: StringName) -> bool:
	var old_earned := earned_for(old_level, rank_id)
	var new_earned := earned_for(new_level, rank_id)
	if old_earned < 0 or new_earned < 0 or _earned != old_earned or new_level <= old_level:
		return false
	_earned = new_earned
	return true


## Stages the refund for the one legal Base -> Rank I promotion. The caller must
## commit this copy, class/rank and reserve release in one transaction; never mutate
## the original ledger on a failed advancement. No live respec command is exposed.
func stage_first_advancement(level: int, current_rank: StringName, boss_defeated: bool) -> AttributeAllocation:
	if current_rank != BASE or level != BASE_CAP or not boss_defeated or _earned != earned_for(level, BASE):
		return null
	return _refunded()


## The same staged refund for Rank II and III (V101-D15/D95). The advancement owner checks
## the gate; here the ledger only has to sit at the current rank's cap.
func stage_rank_advancement(level: int, current_rank: StringName) -> AttributeAllocation:
	if RankRules.order(current_rank) < 1 or RankRules.next(current_rank) == &"" \
			or level != RankRules.cap(current_rank) or _earned != earned_for(level, current_rank):
		return null
	return _refunded()


func _refunded() -> AttributeAllocation:
	var refunded := AttributeAllocation.new()
	refunded._earned = _earned
	return refunded
