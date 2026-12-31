class_name SkillPointLedger
extends RefCounted
## SP ledger of one character (V101-D50/D51). Points are derived from level and cleared
## Areas 04-08, never granted. Pure and detached: the caller commits `learned()`,
## `unspent()` and the consumed books in one transaction. Menu-only and save rules are
## the caller's.

const BONUS_AREA_IDS: Array[String] = ["area_04", "area_05", "area_06", "area_07", "area_08"]

const OK: StringName = &""
const UNKNOWN_SKILL: StringName = &"unknown_skill"
const ALREADY_LEARNED: StringName = &"already_learned"
const NOT_LEARNED: StringName = &"not_learned"
const MAX_RANK: StringName = &"max_rank"
const LEVEL_TOO_LOW: StringName = &"level_too_low"
const BRANCH_SP_TOO_LOW: StringName = &"branch_sp_too_low"
const TARGET_NOT_LEARNED: StringName = &"target_not_learned"
const NOT_ENOUGH_POINTS: StringName = &"not_enough_points"
const NO_SKILL_BOOK: StringName = &"no_skill_book"


class SpendResult extends RefCounted:
	var reason: StringName = &""
	var accepted: bool:
		get:
			return reason == &""
	## Both stay zero on rejection.
	var sp_spent: int = 0
	var books_consumed: int = 0


var _class_id: StringName = &""
var _rank_id: StringName = &""
var _level: int = 0
var _earned: int = 0
var _nodes: Dictionary = {} # skill id (String) -> SkillNodeDef
var _learned: Dictionary = {} # skill id (String) -> rank
var _known_capstones: Dictionary = {} # skill id (String) -> true


## -1 for an unplayable rank/level. Base has no tree and earns nothing.
@warning_ignore("integer_division")
static func earned_for(level: int, rank_id: StringName, cleared_area_ids: Array) -> int:
	if AttributeAllocation.earned_for(level, rank_id) < 0:
		return -1
	if rank_id == AttributeAllocation.BASE:
		return 0
	var cleared: Dictionary = {}
	for id: Variant in cleared_area_ids:
		if typeof(id) in [TYPE_STRING, TYPE_STRING_NAME] and BONUS_AREA_IDS.has(String(id)):
			cleared[String(id)] = true
	# V101-D50/D96: one point per level to 80, one per two levels to 150, none above.
	return clampi(level - RankRules.BASE_CAP, 0, RankRules.RANK_1_CAP - RankRules.BASE_CAP) \
		+ clampi(level - RankRules.RANK_1_CAP, 0, RankRules.RANK_2_CAP - RankRules.RANK_1_CAP) / 2 \
		+ cleared.size()


## SP already spent on a {skill_id: rank} dictionary in `tree`. Skills outside the tree and
## ranks outside 1..max_rank count nothing; validity is `restore`'s job.
static func spent_for(tree: Array[SkillNodeDef], learned: Dictionary) -> int:
	var total := 0
	for node: SkillNodeDef in tree:
		var id := String(node.skill_id)
		if learned.has(id):
			total += maxi(0, node.cost_to_reach(int(learned[id])))
	return total


## `tree` is the profession's authored nodes (empty for Base). `learned` is
## {skill_id: rank} with exact integers, `unspent_points` the redundant saved value.
## `known_capstones` were paid with a book before and need none again. Returns null and
## adds diagnostics for any state the learn/rank operations could not have produced.
static func restore(tree: Array[SkillNodeDef], of_class: StringName, of_rank: StringName,
		level: int, cleared_area_ids: Array, learned: Dictionary, unspent_points: int,
		diagnostics: ValidationResult, known_capstones: Array = []) -> SkillPointLedger:
	var points := earned_for(level, of_rank, cleared_area_ids)
	if points < 0 or not V101ItemTemplate.CLASSES.has(of_class) \
			or (of_rank == AttributeAllocation.BASE) != (of_class == &"base"):
		return _reject(diagnostics, "class_id", "Invalid class/rank/level combination.")
	var ledger := SkillPointLedger.new()
	ledger._class_id = of_class
	ledger._rank_id = of_rank
	ledger._level = level
	ledger._earned = points
	for node: SkillNodeDef in tree:
		if node.class_id == of_class and node.kind != SkillNodeDef.CORE:
			ledger._nodes[String(node.skill_id)] = node
	for key: Variant in learned:
		var node: SkillNodeDef = ledger._node(key)
		if node == null or ledger._learned.has(String(key)) or typeof(learned[key]) != TYPE_INT \
				or node.cost_to_reach(learned[key]) < 0:
			return _reject(diagnostics, "learned_skills", "Unknown skill or rank: %s." % str(key))
		ledger._learned[String(key)] = int(learned[key])
	for id: Variant in known_capstones:
		var node: SkillNodeDef = ledger._node(id)
		if node == null or node.kind != SkillNodeDef.CAPSTONE:
			return _reject(diagnostics, "known_capstones", "Not a capstone of this class: %s." % str(id))
		ledger._known_capstones[String(id)] = true
	if not ledger._gates_hold():
		return _reject(diagnostics, "learned_skills", "Learned skills cannot satisfy their gates.")
	if ledger.unspent() < 0 or unspent_points != ledger.unspent():
		return _reject(diagnostics, "skill_points", "Points must equal earned minus spent.")
	for id: String in ledger._learned:
		if ledger._nodes[id].kind == SkillNodeDef.CAPSTONE:
			ledger._known_capstones[id] = true
	return ledger


func class_id() -> StringName:
	return _class_id


func rank_id() -> StringName:
	return _rank_id


func earned() -> int:
	return _earned


func spent() -> int:
	var tree: Array[SkillNodeDef] = []
	tree.assign(_nodes.values())
	return spent_for(tree, _learned)


func unspent() -> int:
	return _earned - spent()


func spent_in_branch(branch_id: StringName) -> int:
	var total := 0
	for id: String in _learned:
		var node: SkillNodeDef = _nodes[id]
		if node.branch_id == branch_id:
			total += node.cost_to_reach(_learned[id])
	return total


## Zero when not learned.
func rank_of(skill_id: StringName) -> int:
	return _learned.get(String(skill_id), 0)


## Kind of a skill in this profession's tree, empty when it is not in it.
func kind_of(skill_id: StringName) -> StringName:
	var node: SkillNodeDef = _node(skill_id)
	return &"" if node == null else node.kind


## Detached save shape.
func learned() -> Dictionary:
	return _learned.duplicate()


func known_capstones() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_known_capstones.keys())
	ids.sort()
	return ids


## `books_available` is the class Skill Book count the caller holds. Rejection changes
## nothing and consumes nothing.
func learn(skill_id: StringName, books_available: int = 0) -> SpendResult:
	var node: SkillNodeDef = _node(skill_id)
	if node == null:
		return _rejected(UNKNOWN_SKILL)
	if _learned.has(String(skill_id)):
		return _rejected(ALREADY_LEARNED)
	if _level < node.min_character_level:
		return _rejected(LEVEL_TOO_LOW)
	if spent_in_branch(node.branch_id) < node.min_branch_sp:
		return _rejected(BRANCH_SP_TOO_LOW)
	if node.capstone_target_skill_id != &"" and rank_of(node.capstone_target_skill_id) == 0:
		return _rejected(TARGET_NOT_LEARNED)
	if unspent() < node.learn_cost_sp:
		return _rejected(NOT_ENOUGH_POINTS)
	var books := 0 if _known_capstones.has(String(skill_id)) else node.books_required
	if books_available < books:
		return _rejected(NO_SKILL_BOOK)
	_learned[String(skill_id)] = 1
	if node.kind == SkillNodeDef.CAPSTONE:
		_known_capstones[String(skill_id)] = true
	var result := SpendResult.new()
	result.sp_spent = node.learn_cost_sp
	result.books_consumed = books
	return result


## One rank up. Row gates apply to learning only.
func rank_up(skill_id: StringName) -> SpendResult:
	var node: SkillNodeDef = _node(skill_id)
	if node == null:
		return _rejected(UNKNOWN_SKILL)
	var rank := rank_of(skill_id)
	if rank == 0:
		return _rejected(NOT_LEARNED)
	if rank >= node.max_rank:
		return _rejected(MAX_RANK)
	var cost := node.rank_costs_sp[rank - 1]
	if unspent() < cost:
		return _rejected(NOT_ENOUGH_POINTS)
	_learned[String(skill_id)] = rank + 1
	var result := SpendResult.new()
	result.sp_spent = cost
	return result


func _node(skill_id: Variant) -> SkillNodeDef:
	if typeof(skill_id) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return null
	return _nodes.get(String(skill_id))


## True when some learn/rank order reaches this state. Per branch, ascending rows with
## every earlier node already at its final rank is the most permissive order.
func _gates_hold() -> bool:
	var ordered: Array = _learned.keys()
	ordered.sort_custom(func(a: String, b: String) -> bool: return _nodes[a].row < _nodes[b].row)
	var branch_sp: Dictionary = {}
	for id: String in ordered:
		var node: SkillNodeDef = _nodes[id]
		var before: int = branch_sp.get(node.branch_id, 0)
		if _level < node.min_character_level or before < node.min_branch_sp:
			return false
		if node.capstone_target_skill_id != &"" and rank_of(node.capstone_target_skill_id) == 0:
			return false
		branch_sp[node.branch_id] = before + node.cost_to_reach(_learned[id])
	return true


static func _rejected(reason: StringName) -> SpendResult:
	var result := SpendResult.new()
	result.reason = reason
	return result


static func _reject(diagnostics: ValidationResult, field: String, message: String) -> SkillPointLedger:
	diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "skill_points", field, message)
	return null
