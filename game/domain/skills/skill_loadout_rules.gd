class_name SkillLoadoutRules
extends RefCounted
## Class-active slots (V101-D22/D51/D89): an ordered list of up to the rank's slot count of learned, distinct actives of
## the character's class, with no empty placeholders. Pure: inputs are never mutated.
## The menu-only rule belongs to the transaction that commits the list.

## What the current build screen shows (wave 1 of Rank II keeps two on screen).
const RANK_1_SLOTS: int = 2

const OK: StringName = &""
const TOO_MANY_SLOTS: StringName = &"too_many_slots"
const BAD_SLOT: StringName = &"bad_slot"
const UNKNOWN_SKILL: StringName = &"unknown_skill"
const NOT_ACTIVE: StringName = &"not_active"
const NOT_LEARNED: StringName = &"not_learned"
const DUPLICATE_SKILL: StringName = &"duplicate_skill"


class SlotResult extends RefCounted:
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## The new list, or a copy of the old one on rejection.
	var slots: Array = []


static func slot_count(rank_id: StringName) -> int:
	return RankRules.class_slots(rank_id)


## Empty when the whole list is legal for this ledger.
static func check(ledger: SkillPointLedger, slots: Array) -> StringName:
	if slots.size() > slot_count(ledger.rank_id()):
		return TOO_MANY_SLOTS
	var seen: Dictionary = {}
	for entry: Variant in slots:
		if typeof(entry) not in [TYPE_STRING, TYPE_STRING_NAME]:
			return UNKNOWN_SKILL
		var id := StringName(entry)
		var kind := ledger.kind_of(id)
		if kind == &"":
			return UNKNOWN_SKILL
		if kind != SkillNodeDef.ACTIVE:
			return NOT_ACTIVE
		if ledger.rank_of(id) == 0:
			return NOT_LEARNED
		if seen.has(id):
			return DUPLICATE_SKILL
		seen[id] = true
	return OK


## Replaces slot `index`, or appends when `index` is the first free slot.
static func set_slot(ledger: SkillPointLedger, slots: Array, index: int,
		skill_id: StringName) -> SlotResult:
	var reason := check(ledger, slots)
	if reason == OK and (index < 0 or index > slots.size() or index >= slot_count(ledger.rank_id())):
		reason = BAD_SLOT
	if reason != OK:
		return _result(reason, slots)
	var next := slots.duplicate()
	if index == next.size():
		next.append(String(skill_id))
	else:
		next[index] = String(skill_id)
	reason = check(ledger, next)
	return _result(reason, next if reason == OK else slots)


## Later slots move up.
static func clear_slot(ledger: SkillPointLedger, slots: Array, index: int) -> SlotResult:
	var reason := check(ledger, slots)
	if reason == OK and (index < 0 or index >= slots.size()):
		reason = BAD_SLOT
	if reason != OK:
		return _result(reason, slots)
	var next := slots.duplicate()
	next.remove_at(index)
	return _result(OK, next)


static func _result(reason: StringName, slots: Array) -> SlotResult:
	var result := SlotResult.new()
	result.reason = reason
	result.slots = slots.duplicate()
	return result
