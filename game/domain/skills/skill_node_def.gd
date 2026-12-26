class_name SkillNodeDef
extends RefCounted
## One skill and its tree node (SKILLS_AND_WEAPONS 5 and 7, EXT-33/34, V101-D50).
## Structure, gates, costs, resource cost and cooldown only: combat values belong to
## the class slices. No owner state.

const ACTIVE: StringName = &"active"
const PASSIVE: StringName = &"passive"
const CAPSTONE: StringName = &"capstone"
const CORE: StringName = &"core"

const RANKED_MAX: int = 5
const LEARN_COST_SP: int = 1
const RANK_COSTS_SP: Array[int] = [1, 2, 2, 3]
const CAPSTONE_COST_SP: int = 3
const CAPSTONE_BOOKS: int = 1
const LIVE_CAPSTONE_LEVEL: int = 60
## Indexed by row - 1. Gates apply when learning, never when ranking up.
const ROW_MIN_LEVEL: Array[int] = [31, 40, 50, 65]
const ROW_MIN_BRANCH_SP: Array[int] = [0, 3, 6, 10]
const ROW_KINDS: Array[StringName] = [ACTIVE, PASSIVE, ACTIVE, CAPSTONE]

var skill_id: StringName = &""
var class_id: StringName = &""
## Empty for the core passive, which is on no branch and has row 0.
var branch_id: StringName = &""
var row: int = 0
var kind: StringName = CORE
var synergy_family_id: StringName = &""
var capstone_target_skill_id: StringName = &""
var max_rank: int = 1
var min_character_level: int = 31
var min_branch_sp: int = 0
var learn_cost_sp: int = 0
var rank_costs_sp: Array[int] = []
var books_required: int = 0
var resource_id: StringName = &""
## Hundredths of a point (V101-D46).
var resource_cost: int = 0
var cooldown_ticks: int = 0
## Change a capstone makes to the cooldown of its target active.
var cooldown_delta_ticks: int = 0


static func core(id: StringName, owner_class: StringName) -> SkillNodeDef:
	var node := SkillNodeDef.new()
	node.skill_id = id
	node.class_id = owner_class
	return node


static func active(id: StringName, owner_class: StringName, branch: StringName, at_row: int,
		family: StringName, resource: StringName, cost_x100: int, cooldown: int) -> SkillNodeDef:
	var node := _ranked(id, owner_class, branch, at_row, family, ACTIVE)
	node.resource_id = resource
	node.resource_cost = cost_x100
	node.cooldown_ticks = cooldown
	return node


static func passive(id: StringName, owner_class: StringName, branch: StringName, at_row: int,
		family: StringName) -> SkillNodeDef:
	return _ranked(id, owner_class, branch, at_row, family, PASSIVE)


static func capstone(id: StringName, owner_class: StringName, branch: StringName,
		family: StringName, target: StringName, cooldown_delta: int = 0) -> SkillNodeDef:
	var node := _branch_node(id, owner_class, branch, 4, family, CAPSTONE)
	node.learn_cost_sp = CAPSTONE_COST_SP
	node.books_required = CAPSTONE_BOOKS
	node.capstone_target_skill_id = target
	node.cooldown_delta_ticks = cooldown_delta
	return node


## Total SP to hold `rank`, or -1 outside 1..max_rank.
func cost_to_reach(rank: int) -> int:
	if rank < 1 or rank > max_rank:
		return -1
	var total := learn_cost_sp
	for step: int in rank - 1:
		total += rank_costs_sp[step]
	return total


static func _ranked(id: StringName, owner_class: StringName, branch: StringName, at_row: int,
		family: StringName, node_kind: StringName) -> SkillNodeDef:
	var node := _branch_node(id, owner_class, branch, at_row, family, node_kind)
	node.max_rank = RANKED_MAX
	node.learn_cost_sp = LEARN_COST_SP
	node.rank_costs_sp = RANK_COSTS_SP.duplicate()
	return node


static func _branch_node(id: StringName, owner_class: StringName, branch: StringName, at_row: int,
		family: StringName, node_kind: StringName) -> SkillNodeDef:
	var node := SkillNodeDef.new()
	node.skill_id = id
	node.class_id = owner_class
	node.branch_id = branch
	node.row = at_row
	node.kind = node_kind
	node.synergy_family_id = family
	if at_row >= 1 and at_row <= ROW_MIN_LEVEL.size():
		node.min_character_level = ROW_MIN_LEVEL[at_row - 1]
		node.min_branch_sp = ROW_MIN_BRANCH_SP[at_row - 1]
	return node
