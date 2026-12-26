extends GutTest
## W3-03 costs 1 + 1/2/2/3, capstone 3, branch 30, tree 90, and the learn-only gates.

const BOSSES: Array = ["area_04", "area_05", "area_06", "area_07", "area_08"]


func _ledger(level: int, class_id: StringName = &"warrior", areas: Array = BOSSES,
		tree: Array[SkillNodeDef] = []) -> SkillPointLedger:
	var diag := ValidationResult.new()
	var nodes := tree if not tree.is_empty() else V101SkillCatalog.for_class(class_id)
	var ledger := SkillPointLedger.restore(nodes, class_id, &"rank_1", level, areas, {},
		SkillPointLedger.earned_for(level, &"rank_1", areas), diag)
	assert_true(diag.is_valid(), diag.summary())
	return ledger


func _rank_to(ledger: SkillPointLedger, id: StringName, rank: int) -> void:
	if ledger.rank_of(id) == 0:
		assert_true(ledger.learn(id, 1).accepted, "learn %s" % id)
	while ledger.rank_of(id) < rank:
		assert_true(ledger.rank_up(id).accepted, "rank %s" % id)


func test_ranks_cost_1_1_2_2_3_and_stop_at_five() -> void:
	var ledger := _ledger(80)
	assert_eq(ledger.learn(&"warrior_war_cry").sp_spent, 1)
	var costs: Array[int] = []
	for step: int in 4:
		costs.append(ledger.rank_up(&"warrior_war_cry").sp_spent)
	assert_eq(costs, [1, 2, 2, 3] as Array[int])
	assert_eq([ledger.spent(), ledger.unspent(), ledger.rank_of(&"warrior_war_cry")], [9, 46, 5])
	var over := ledger.rank_up(&"warrior_war_cry")
	assert_eq([over.accepted, over.reason, over.sp_spent, ledger.spent()], [false, SkillPointLedger.MAX_RANK, 0, 9])
	assert_eq(ledger.learn(&"warrior_war_cry").reason, SkillPointLedger.ALREADY_LEARNED)
	assert_eq(ledger.rank_up(&"warrior_whirl").reason, SkillPointLedger.NOT_LEARNED)
	assert_eq(ledger.rank_up(&"warrior_iron_will").reason, SkillPointLedger.UNKNOWN_SKILL)
	assert_eq(ledger.learn(&"archer_volley").reason, SkillPointLedger.UNKNOWN_SKILL)


func test_a_branch_costs_30_and_a_tree_90() -> void:
	for class_id: StringName in V101SkillCatalog.class_ids():
		var total := 0
		var branches: Dictionary = {}
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			if node.kind == SkillNodeDef.CORE:
				assert_eq(node.cost_to_reach(1), 0)
				continue
			total += node.cost_to_reach(node.max_rank)
			branches[node.branch_id] = int(branches.get(node.branch_id, 0)) + node.cost_to_reach(node.max_rank)
		assert_eq(total, 90, String(class_id))
		assert_eq(branches.values(), [30, 30, 30], String(class_id))
	var capstone := V101SkillCatalog.find(&"warrior_maelstrom")
	assert_eq([capstone.cost_to_reach(1), capstone.cost_to_reach(2), capstone.cost_to_reach(0)], [3, -1, -1])


func test_row_level_gates_at_their_boundaries() -> void:
	# Row 1 opens at 31.
	var diag := ValidationResult.new()
	var at_30 := SkillPointLedger.restore(V101SkillCatalog.for_class(&"warrior"), &"warrior", &"rank_1", 30,
		BOSSES, {}, 5, diag)
	assert_eq(at_30.learn(&"warrior_war_cry").reason, SkillPointLedger.LEVEL_TOO_LOW)
	assert_true(_ledger(31).learn(&"warrior_war_cry").accepted)
	# [level below, level at, skill, setup {skill: rank}]
	var cases: Array = [
		[39, 40, &"warrior_iron_skin", {&"warrior_war_cry": 3}],
		[49, 50, &"warrior_whirl", {&"warrior_war_cry": 5}],
		[59, 60, &"warrior_maelstrom", {&"warrior_war_cry": 5, &"warrior_whirl": 1}],
		[64, 65, &"warrior_endless_rampage", {&"warrior_rending_slash": 5, &"warrior_rampage": 1}],
	]
	for case: Array in cases:
		for level: int in [case[0], case[1]]:
			var ledger := _ledger(level)
			for id: StringName in case[3]:
				_rank_to(ledger, id, case[3][id])
			var result := ledger.learn(case[2], 1)
			assert_eq(result.reason, &"" if level == case[1] else SkillPointLedger.LEVEL_TOO_LOW,
				"%s at %d" % [case[2], level])


func test_branch_sp_gates_count_only_their_own_branch() -> void:
	var ledger := _ledger(80)
	_rank_to(ledger, &"warrior_earthsplitter", 5)
	_rank_to(ledger, &"warrior_war_cry", 2) # 2 SP in Vanguard
	assert_eq(ledger.learn(&"warrior_iron_skin").reason, SkillPointLedger.BRANCH_SP_TOO_LOW)
	_rank_to(ledger, &"warrior_war_cry", 3) # 4 SP
	assert_true(ledger.learn(&"warrior_iron_skin").accepted) # 5 SP
	assert_eq(ledger.spent_in_branch(&"vanguard"), 5)
	assert_eq(ledger.learn(&"warrior_whirl").reason, SkillPointLedger.BRANCH_SP_TOO_LOW)
	assert_true(ledger.rank_up(&"warrior_iron_skin").accepted) # 6 SP
	assert_true(ledger.learn(&"warrior_whirl").accepted) # 7 SP
	assert_true(ledger.rank_up(&"warrior_whirl").accepted)
	assert_true(ledger.rank_up(&"warrior_iron_skin").accepted) # 10 SP
	assert_eq(ledger.spent_in_branch(&"vanguard"), 10)
	assert_true(ledger.learn(&"warrior_maelstrom", 1).accepted)


func test_capstone_branch_gate_rejects_9_sp() -> void:
	var ledger := _ledger(80)
	_rank_to(ledger, &"warrior_war_cry", 4) # 6 SP
	_rank_to(ledger, &"warrior_whirl", 3) # 4 SP, total 10
	assert_eq(ledger.spent_in_branch(&"vanguard"), 10)
	assert_true(ledger.learn(&"warrior_maelstrom", 1).accepted)
	var short := _ledger(80)
	_rank_to(short, &"warrior_war_cry", 5) # 9 SP
	assert_eq(short.learn(&"warrior_maelstrom", 1).reason, SkillPointLedger.BRANCH_SP_TOO_LOW)


func test_ranking_up_is_not_gated_and_a_short_ledger_is_unchanged() -> void:
	var ledger := _ledger(31, &"warrior", []) # 1 SP
	assert_true(ledger.learn(&"warrior_war_cry").accepted)
	assert_eq(ledger.rank_up(&"warrior_war_cry").reason, SkillPointLedger.NOT_ENOUGH_POINTS)
	assert_eq(ledger.learn(&"warrior_rending_slash").reason, SkillPointLedger.NOT_ENOUGH_POINTS)
	assert_eq([ledger.learned(), ledger.unspent()], [{"warrior_war_cry": 1}, 0])
	var later := _ledger(34, &"warrior", [])
	_rank_to(later, &"warrior_war_cry", 3) # Ranks have no level gate of their own.
	assert_eq(later.unspent(), 0)


func test_a_data_only_variant_uses_the_same_rules() -> void:
	var tree := V101SkillCatalog.for_class(&"warrior")
	for node: SkillNodeDef in tree:
		if node.skill_id == &"warrior_war_cry":
			node.rank_costs_sp = [3, 3, 3, 3] as Array[int]
	var ledger := _ledger(34, &"warrior", [], tree) # 4 SP
	assert_true(ledger.learn(&"warrior_war_cry").accepted)
	assert_eq(ledger.rank_up(&"warrior_war_cry").sp_spent, 3)
	assert_eq(ledger.unspent(), 0)
