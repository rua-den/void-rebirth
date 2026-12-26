class_name SkillTreeRules
extends RefCounted
## Structural validation of one profession's tree (SKILLS_AND_WEAPONS 7). Pure.

const BRANCH_COUNT: int = 3


static func validate(nodes: Array[SkillNodeDef], class_id: StringName,
		resource_id: StringName) -> ValidationResult:
	var result := ValidationResult.new()
	var by_id: Dictionary = {}
	var branches: Dictionary = {} # branch id -> {row: node}
	var cores := 0
	for node: SkillNodeDef in nodes:
		if node == null:
			result.add(ValidationResult.CODE_NULL_VALUE, String(class_id), "nodes", "Null node.")
			continue
		var source := String(node.skill_id)
		if (not V101ItemTemplate.valid_id(node.skill_id)
				or not source.begins_with(String(class_id) + "_")):
			result.add(ValidationResult.CODE_EMPTY_ID, source, "skill_id", "Expected <class>_<skill> in snake_case.")
		if by_id.has(node.skill_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, source, "skill_id", "Repeated skill id.")
		by_id[node.skill_id] = node
		if node.class_id != class_id:
			result.add(ValidationResult.CODE_UNKNOWN_CLASS, source, "class_id", "Node of another class.")
		if node.kind == SkillNodeDef.CORE:
			cores += 1
			if (node.row != 0 or node.branch_id != &"" or node.max_rank != 1 or node.learn_cost_sp != 0
					or not node.rank_costs_sp.is_empty() or node.books_required != 0):
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "core", "The core is free and on no branch.")
		else:
			_validate_branch_node(node, branches, result)
		if node.kind == SkillNodeDef.ACTIVE:
			if node.resource_id != resource_id or node.resource_cost <= 0 or node.cooldown_ticks <= 0:
				result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "resource",
					"An active needs the class resource, a positive cost and a cooldown.")
		elif node.resource_id != &"" or node.resource_cost != 0 or node.cooldown_ticks != 0:
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "resource", "Only actives have cost and cooldown.")
		if node.kind != SkillNodeDef.CAPSTONE and (node.capstone_target_skill_id != &""
				or node.cooldown_delta_ticks != 0):
			result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "capstone_target_skill_id",
				"Only a capstone upgrades another skill.")
	if cores != 1:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, String(class_id), "core", "Exactly one core passive.")
	_validate_branches(class_id, branches, by_id, result)
	return result


static func _validate_branch_node(node: SkillNodeDef, branches: Dictionary,
		result: ValidationResult) -> void:
	var source := String(node.skill_id)
	if node.row < 1 or node.row > SkillNodeDef.ROW_KINDS.size() \
			or node.kind != SkillNodeDef.ROW_KINDS[node.row - 1]:
		result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "row",
			"Rows 1 and 3 are actives, row 2 a passive, row 4 a capstone.")
		return
	var rows: Dictionary = branches.get_or_add(node.branch_id, {})
	if not V101ItemTemplate.valid_id(node.branch_id) or rows.has(node.row):
		result.add(ValidationResult.CODE_DUPLICATE_ID, source, "branch_id", "One node per branch row.")
	rows[node.row] = node
	var capped := node.kind == SkillNodeDef.CAPSTONE
	var ranks := 1 if capped else SkillNodeDef.RANKED_MAX
	if (node.max_rank != ranks or node.rank_costs_sp.size() != ranks - 1 or node.learn_cost_sp < 0
			or node.rank_costs_sp.any(func(cost: int) -> bool: return cost < 0)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "costs", "Rank costs must match max_rank.")
	if node.books_required != (SkillNodeDef.CAPSTONE_BOOKS if capped else 0):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "books_required", "Only a capstone uses a book.")
	var valid_level := node.min_character_level == SkillNodeDef.ROW_MIN_LEVEL[node.row - 1] \
		or (capped and node.min_character_level == SkillNodeDef.LIVE_CAPSTONE_LEVEL)
	if (not valid_level
			or node.min_branch_sp != SkillNodeDef.ROW_MIN_BRANCH_SP[node.row - 1]):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "gates", "Gates must match the row.")


static func _validate_branches(class_id: StringName, branches: Dictionary, by_id: Dictionary,
		result: ValidationResult) -> void:
	if branches.size() != BRANCH_COUNT:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, String(class_id), "branches", "Exactly three branches.")
	var families: Dictionary = {}
	for branch: StringName in branches:
		var rows: Dictionary = branches[branch]
		if rows.size() != SkillNodeDef.ROW_KINDS.size():
			result.add(ValidationResult.CODE_OUT_OF_RANGE, String(branch), "rows", "Four rows per branch.")
			continue
		var family: StringName = rows[1].synergy_family_id
		if (V101ItemTemplate.FAMILY_CLASSES.get(family) != class_id or families.has(family)
				or rows.values().any(func(node: SkillNodeDef) -> bool: return node.synergy_family_id != family)):
			result.add(ValidationResult.CODE_UNKNOWN_KIND, String(branch), "synergy_family_id",
				"Each branch is themed on one own-class family.")
		families[family] = true
		var cap: SkillNodeDef = rows[4]
		var target: SkillNodeDef = by_id.get(cap.capstone_target_skill_id)
		if target == null or target.kind != SkillNodeDef.ACTIVE or target.branch_id != branch:
			result.add(ValidationResult.CODE_UNKNOWN_KIND, String(cap.skill_id), "capstone_target_skill_id",
				"A capstone names an active of its own branch.")
