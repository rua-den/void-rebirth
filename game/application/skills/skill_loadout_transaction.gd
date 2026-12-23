class_name SkillLoadoutTransaction
extends RefCounted
## Stages one skill command (learn, rank up, set or clear a slot) on a stored Rank I row.
## Pure: returns a detached row or a stable reason; inputs are never mutated. Gates and costs
## belong to SkillPointLedger, slots to SkillLoadoutRules; the menu boundary and the save
## belong to the caller.

const LEARN: StringName = &"learn"
const RANK_UP: StringName = &"rank_up"
const SET_SLOT: StringName = &"set_slot"
const CLEAR_SLOT: StringName = &"clear_slot"

const NOT_RANK_1: StringName = &"not_rank_1"
const INVALID_ROW: StringName = &"invalid_row"
## V101-D51: save v4 has no field for a known capstone, so none is learned before v5.
const CAPSTONE_UNAVAILABLE: StringName = &"capstone_unavailable"
const UNKNOWN_OPERATION: StringName = &"unknown_operation"


class Staged extends RefCounted:
	## Empty on success, else one of the reasons here, of the ledger or of the slot rules.
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## The candidate row; empty on rejection.
	var row: Dictionary = {}


## `skill_id` is unused by clear_slot; `slot` by learn and rank_up.
static func stage(row: Dictionary, operation: StringName, skill_id: StringName = &"",
		slot: int = -1) -> Staged:
	if row.get("rank_id") != String(AttributeAllocation.RANK_1):
		return _rejected(NOT_RANK_1)
	var ledger := V101ProfileSaveCodec.skill_ledger(row, ValidationResult.new())
	if ledger == null:
		return _rejected(INVALID_ROW)
	var slots: Array = row["skill_loadout"].duplicate()
	var reason := SkillLoadoutRules.check(ledger, slots)
	if reason != SkillLoadoutRules.OK:
		return _rejected(reason)
	match operation:
		LEARN, RANK_UP:
			if ledger.kind_of(skill_id) == SkillNodeDef.CAPSTONE:
				return _rejected(CAPSTONE_UNAVAILABLE)
			var spend := ledger.learn(skill_id) if operation == LEARN else ledger.rank_up(skill_id)
			reason = spend.reason
		SET_SLOT, CLEAR_SLOT:
			var change := SkillLoadoutRules.set_slot(ledger, slots, slot, skill_id) if operation == SET_SLOT \
				else SkillLoadoutRules.clear_slot(ledger, slots, slot)
			reason = change.reason
			slots = change.slots
		_:
			reason = UNKNOWN_OPERATION
	if reason != &"":
		return _rejected(reason)
	var out := Staged.new()
	out.row = row.duplicate(true)
	out.row["learned_skills"] = ledger.learned()
	out.row["skill_points"] = ledger.unspent()
	out.row["skill_loadout"] = slots
	return out


static func _rejected(reason: StringName) -> Staged:
	var out := Staged.new()
	out.reason = reason
	return out
