class_name SkillLoadoutTransaction
extends RefCounted
## Stages a skill command or an entire class loadout on a stored Rank I row.
## Pure: returns a detached row or a stable reason; inputs are never mutated. Gates and costs
## belong to SkillPointLedger, slots to SkillLoadoutRules; the menu boundary and the save
## belong to the caller. It also turns a character's learned skills into what a run binds.

const LEARN: StringName = &"learn"
const RANK_UP: StringName = &"rank_up"
const SET_SLOT: StringName = &"set_slot"
const CLEAR_SLOT: StringName = &"clear_slot"
## V101-D74: refund every class skill for gold.
const RESPEC: StringName = &"respec"
const RESPEC_GOLD_PER_LEVEL: int = 50

const NOT_RANK_1: StringName = &"not_rank_1"
const INVALID_ROW: StringName = &"invalid_row"
## Only capstones with a shipped upgrade can be learned.
const CAPSTONE_UNAVAILABLE: StringName = &"capstone_unavailable"
const UNKNOWN_OPERATION: StringName = &"unknown_operation"
## V101-D61: learn and rank up need a skill with a live combat definition.
const NOT_AVAILABLE: StringName = &"skill_not_available"
const NOTHING_LEARNED: StringName = &"nothing_learned"
const NOT_ENOUGH_GOLD: StringName = &"not_enough_gold"


class Staged extends RefCounted:
	## Empty on success, else one of the reasons here, of the ledger or of the slot rules.
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## The candidate row; empty on rejection.
	var row: Dictionary = {}


## `skill_id` is unused by clear_slot; `slot` by learn and rank_up; respec uses neither.
static func stage(row: Dictionary, operation: StringName, skill_id: StringName = &"",
		slot: int = -1) -> Staged:
	if not _ranked(row):
		return _rejected(NOT_RANK_1)
	var ledger := V101ProfileSaveCodec.skill_ledger(row, ValidationResult.new())
	if ledger == null:
		return _rejected(INVALID_ROW)
	var slots: Array = row["skill_loadout"].duplicate()
	var reason := SkillLoadoutRules.check(ledger, slots)
	if reason != SkillLoadoutRules.OK:
		return _rejected(reason)
	if operation == RESPEC:
		return _respec(row, ledger)
	match operation:
		LEARN, RANK_UP:
			var kind := ledger.kind_of(skill_id) # Empty outside the tree: the ledger refuses it.
			if kind == SkillNodeDef.CAPSTONE:
				if not V101SkillCombatCatalog.is_live_capstone(V101SkillCatalog.find(skill_id)):
					return _rejected(CAPSTONE_UNAVAILABLE)
			elif kind != &"" and not ClassSkillCompiler.has_live_definition(skill_id):
				return _rejected(NOT_AVAILABLE)
			var spend := ledger.learn(skill_id, skill_books(row)) if operation == LEARN else ledger.rank_up(skill_id)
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
	out.row[V101ProfileSaveCodec.CAPSTONE_FIELD] = ledger.known_capstones()
	out.row["skill_points"] = ledger.unspent()
	out.row["skill_loadout"] = slots
	return out


## Validate and replace all class slots together, in cast order. The caller owns the
## character, revision and menu checks and commits the detached row in one save.
static func stage_loadout(row: Dictionary, ordered_slots: Array) -> Staged:
	if not _ranked(row):
		return _rejected(NOT_RANK_1)
	if not row.get("class_id") is String or not row.get("level") is int \
			or not row.get("skill_points") is int or not row.get("world_progress") is Dictionary \
			or not row.get("learned_skills") is Dictionary:
		return _rejected(INVALID_ROW)
	var ledger := V101ProfileSaveCodec.skill_ledger(row, ValidationResult.new())
	if ledger == null:
		return _rejected(INVALID_ROW)
	var reason := SkillLoadoutRules.check(ledger, ordered_slots)
	if reason != SkillLoadoutRules.OK:
		return _rejected(reason)
	var slots: Array = []
	for entry: Variant in ordered_slots:
		if not ClassSkillCompiler.has_live_definition(StringName(entry)):
			return _rejected(NOT_AVAILABLE)
		slots.append(String(entry))
	var out := Staged.new()
	out.row = row.duplicate(true)
	out.row["skill_loadout"] = slots
	return out


## Every rank from Rank I up has the class tree (V101-D89).
static func _ranked(row: Dictionary) -> bool:
	return RankRules.order(StringName(row.get("rank_id", ""))) >= 1


## V101-D74: the gold price of a respec at a character level.
static func respec_cost(level: int) -> int:
	return RESPEC_GOLD_PER_LEVEL * level


## One first-learn credit per eligible boss cleared by this character. Durable clear proof
## and persistent knowledge are both part of the same saved row.
static func skill_books(row: Dictionary) -> int:
	if not _ranked(row):
		return 0
	var earned := V101ProfileSaveCodec.skill_book_credits(row["world_progress"])
	return maxi(0, earned - row.get(V101ProfileSaveCodec.CAPSTONE_FIELD, []).size())


## Every learned skill is refunded, with or without a combat definition. The price comes
## from the stored level. Gold stays in the wallet's exact decimal string form.
static func _respec(row: Dictionary, ledger: SkillPointLedger) -> Staged:
	if ledger.learned().is_empty():
		return _rejected(NOTHING_LEARNED)
	var wallet: Variant = row.get("wallet")
	if not wallet is Dictionary or not wallet.get("gold") is String:
		return _rejected(INVALID_ROW)
	var wire: String = wallet["gold"]
	if wire.length() > str(SaveWireNumbers.MAX_SAFE_INTEGER).length(): # to_int would overflow.
		return _rejected(INVALID_ROW)
	var gold := wire.to_int()
	if gold < 0 or str(gold) != wire:
		return _rejected(INVALID_ROW)
	var cost := respec_cost(int(row["level"]))
	if gold < cost:
		return _rejected(NOT_ENOUGH_GOLD)
	var out := Staged.new()
	out.row = row.duplicate(true)
	out.row["learned_skills"] = {}
	out.row["skill_points"] = ledger.earned()
	out.row["skill_loadout"] = []
	out.row["wallet"]["gold"] = str(gold - cost)
	return out


## The profession's live actives, passives and capstones in tree order.
## Learned ones included; level and gates are the screen's to explain.
static func available(tree: Array[SkillNodeDef]) -> Array[String]:
	var ids: Array[String] = []
	for node: SkillNodeDef in tree:
		if ((node.kind in [SkillNodeDef.ACTIVE, SkillNodeDef.PASSIVE]
				and ClassSkillCompiler.has_live_definition(node.skill_id))
				or V101SkillCombatCatalog.is_live_capstone(node)):
			ids.append(String(node.skill_id))
	return ids


## Stat rows of every learned passive, for any weapon or none (V101-D22).
static func passive_rows(tree: Array[SkillNodeDef], learned: Dictionary,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	for node: SkillNodeDef in tree:
		if node.kind == SkillNodeDef.PASSIVE:
			var compiled := _compiled(node, learned, &"", diag)
			if compiled != null:
				rows.append_array(compiled.rows)
	return rows


static func timed_regen_bps(tree: Array[SkillNodeDef], learned: Dictionary, diag: ValidationResult) -> int:
	var total := 0
	for node: SkillNodeDef in tree:
		if node.kind == SkillNodeDef.PASSIVE:
			var compiled := _compiled(node, learned, &"", diag)
			if compiled != null:
				total += compiled.timed_regen_bps
	return total


## Conditional contributions are bound separately from the permanent stat rows.
static func passive_conditions(tree: Array[SkillNodeDef], learned: Dictionary,
		diag: ValidationResult) -> Array[ConditionalSkillEffect]:
	var conditions: Array[ConditionalSkillEffect] = []
	for node: SkillNodeDef in tree:
		if node.kind == SkillNodeDef.PASSIVE:
			var compiled := _compiled(node, learned, &"", diag)
			if compiled != null:
				conditions.append_array(compiled.conditions)
	return conditions

## The slotted actives in slot order, compiled for the equipped family (V101-D64).
static func class_actions(tree: Array[SkillNodeDef], learned: Dictionary, loadout: Array,
		family: StringName, diag: ValidationResult) -> Array[ActionDef]:
	var actions: Array[ActionDef] = []
	for entry: Variant in loadout:
		for node: SkillNodeDef in tree:
			if node.kind == SkillNodeDef.ACTIVE and String(node.skill_id) == String(entry):
				var compiled := _compiled(node, learned, family, diag)
				if compiled != null:
					actions.append(compiled.action)
	return actions


## Null for a skill that is not learned or has no combat definition: it has no effect and never
## blocks a run (V101-D61). A definition that does not compile is reported.
static func _compiled(node: SkillNodeDef, learned: Dictionary, family: StringName,
		diag: ValidationResult) -> ClassSkillCompiler.Compiled:
	var id := String(node.skill_id)
	if not learned.has(id) or not ClassSkillCompiler.has_live_definition(node.skill_id):
		return null
	var compiled := ClassSkillCompiler.compile_definition(node,
		V101SkillCombatCatalog.definition(node.skill_id), node.class_id, int(learned[id]), family, learned)
	if not compiled.accepted:
		diag.add(compiled.reason, "skills", id, "Learned skill cannot be bound.")
		return null
	return compiled


static func _rejected(reason: StringName) -> Staged:
	var out := Staged.new()
	out.reason = reason
	return out
