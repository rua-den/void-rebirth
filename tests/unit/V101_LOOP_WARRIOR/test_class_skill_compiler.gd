extends "res://tests/unit/V101_LOOP_WARRIOR/warrior_case.gd"
## W3-09: compiled actions and rows, rejections, D64 origin family, D65 synergy, and one
## real cast of every damage skill.

const ACTIONS: Array[StringName] = [&"warrior_whirl", &"warrior_rending_slash",
	&"warrior_earthsplitter", &"warrior_seismic_ring"]
const FAMILIES: Array[StringName] = [&"sword", &"saber", &"hammer"]


func _compile(id: StringName, rank: int = 1, family: StringName = &"sword") -> ClassSkillCompiler.Compiled:
	return ClassSkillCompiler.compile(&"warrior", id, rank, family)


func test_every_action_rank_and_family_compiles_and_validates() -> void:
	for id: StringName in ACTIONS:
		var node := V101SkillCatalog.find(id)
		for family: StringName in FAMILIES:
			for rank: int in range(1, 6):
				var out := _compile(id, rank, family)
				var label := "%s R%d %s" % [id, rank, family]
				assert_true(out.accepted, label + " " + out.reason)
				var def := out.action
				assert_true(def.validate().is_valid(), label + def.validate().summary())
				assert_eq([def.action_id, def.cooldown_group, def.origin_family_id], [id, id, family], label)
				assert_eq([def.category, def.delivery_kind, def.damage_channel, def.speed_channel],
					[ActionDef.CLASS_ACTIVE, ActionDef.INSTANT, DamageRequest.PHYSICAL, StatRegistry.ATTACK_SPEED], label)
				assert_eq([def.resource_id, def.resource_cost, def.cooldown_ticks],
					[node.resource_id, node.resource_cost, node.cooldown_ticks], label)
				assert_true(def.area_center_source, label)
				assert_eq(def.range_units, def.area_reach_units(), label)
				assert_eq(out.rows.size(), 0, label)


func test_timing_shape_and_statuses_of_the_compiled_actions() -> void:
	# [windup, recovery, impact offsets, cap, reach]
	var expected: Dictionary = {
		&"warrior_whirl": [10, 32, [10, 20, 30], 8, 90.0],
		&"warrior_rending_slash": [14, 20, [], 6, 70.0],
		&"warrior_earthsplitter": [18, 22, [], 6, 160.0],
		&"warrior_seismic_ring": [24, 24, [], 10, 110.0],
	}
	for id: StringName in expected:
		var def := _compile(id).action
		assert_eq([def.windup_ticks, def.recovery_ticks, Array(def.impact_offsets), def.area_max_targets,
			def.range_units], expected[id], String(id))
	var cone := _compile(&"warrior_rending_slash").action.area_shape
	assert_almost_eq(cone.half_angle_radians, PI / 4.0, 0.0001)
	var ring := _compile(&"warrior_seismic_ring").action.area_shape
	assert_eq([ring.inner_radius, ring.radius], [40.0, 110.0])
	assert_eq(_compile(&"warrior_earthsplitter").action.area_shape.width, 30.0)
	assert_eq(_compile(&"warrior_whirl").action.statuses.size(), 0)


func test_synergy_applies_only_with_the_branch_family() -> void:
	var base: Array[int] = [7000, 7700, 8400, 9100, 9800]
	var raised: Array[int] = [8050, 8855, 9660, 10465, 11270]
	for rank: int in range(1, 6):
		assert_eq(_compile(&"warrior_whirl", rank, &"sword").action.coefficient_bps, raised[rank - 1])
		for family: StringName in [&"saber", &"hammer"]:
			assert_eq(_compile(&"warrior_whirl", rank, family).action.coefficient_bps, base[rank - 1])
	assert_eq(_compile(&"warrior_rending_slash", 1, &"sword").action.coefficient_bps, 16000)
	assert_eq(_compile(&"warrior_rending_slash", 1, &"saber").action.coefficient_bps, 18400)
	assert_eq(_compile(&"warrior_earthsplitter", 5, &"hammer").action.coefficient_bps, 27600)
	# Never on the statuses of damage skills.
	var slash := _compile(&"warrior_rending_slash", 5, &"saber").action
	assert_eq([slash.statuses[0].magnitude_bps, slash.statuses[0].duration_ticks], [1500, 300])


func test_war_cry_synergy_values_for_the_self_cast_slice() -> void:
	var node := V101SkillCatalog.find(&"warrior_war_cry")
	var values: Array = V101SkillCombatCatalog.definition(&"warrior_war_cry")["statuses"][0]["magnitude_bps"]
	var with_sword: Array[int] = []
	var with_saber: Array[int] = []
	for rank: int in range(1, 6):
		with_sword.append(ClassSkillCompiler.synergy_value(node, values, rank, &"sword"))
		with_saber.append(ClassSkillCompiler.synergy_value(node, values, rank, &"saber"))
	assert_eq(with_sword, [1380, 1610, 1840, 2070, 2300] as Array[int])
	assert_eq(with_saber, [1200, 1400, 1600, 1800, 2000] as Array[int])


func test_passive_rows_ignore_synergy() -> void:
	for family: StringName in FAMILIES:
		for rank: int in range(1, 6):
			var out := _compile(&"warrior_iron_skin", rank, family)
			assert_true(out.accepted, out.reason)
			assert_null(out.action)
			var rows: Array = out.rows.map(func(row: TypedStatContribution) -> Array:
				return [row.source_id, row.stat_id, row.modifier_kind, row.value])
			var value := 300 + 100 * rank
			assert_eq(rows, [[&"warrior_iron_skin", StatRegistry.PHYSICAL_DEF, StatRegistry.PERCENT_BPS, value],
				[&"warrior_iron_skin", StatRegistry.MAGIC_DEF, StatRegistry.PERCENT_BPS, value]])


## V101-D22: a learned passive applies with any weapon, or with none.
func test_a_passive_compiles_for_any_family() -> void:
	for family: StringName in [&"", &"bow", &"wand", &"claw"]:
		var out := _compile(&"warrior_iron_skin", 5, family)
		assert_true(out.accepted, "%s %s" % [family, out.reason])
		assert_eq(out.rows.map(func(row: TypedStatContribution) -> int: return row.value), [800, 800])


## V101-D62/D65: a self-cast on the caster; a Sword raises the Haste magnitude.
func test_war_cry_compiles_as_a_self_cast_with_synergy_on_its_haste() -> void:
	assert_true(ClassSkillCompiler.has_live_definition(&"warrior_war_cry"))
	var plain := [1200, 1400, 1600, 1800, 2000]
	var synergy := [1380, 1610, 1840, 2070, 2300]
	for rank: int in range(1, 6):
		for family: StringName in FAMILIES:
			var out := _compile(&"warrior_war_cry", rank, family)
			assert_true(out.accepted, "%s %s" % [family, out.reason])
			var action := out.action
			assert_eq([action.action_id, action.category, action.delivery_kind, action.coefficient_bps],
				[&"warrior_war_cry", ActionDef.CLASS_ACTIVE, ActionDef.SELF, 0])
			assert_eq([action.origin_family_id, action.windup_ticks, action.recovery_ticks],
				[family, 4, 12])
			assert_eq([action.resource_id, action.resource_cost, action.cooldown_ticks, action.cooldown_group],
				[&"rage", 3000, 900, &"warrior_war_cry"])
			assert_eq(action.statuses.size(), 1)
			assert_eq([action.statuses[0].status_id, action.statuses[0].magnitude_bps,
				action.statuses[0].duration_ticks],
				[StatusDef.HASTE, synergy[rank - 1] if family == &"sword" else plain[rank - 1], 480])
			assert_null(action.area_shape)


func test_a_malformed_self_cast_row_is_refused() -> void:
	var node := V101SkillCatalog.find(&"warrior_war_cry")
	var good := V101SkillCombatCatalog.definition(&"warrior_war_cry")
	var bad: Array[Dictionary] = []
	for key: String in ["speed_channel", "impacts", "end_tick", "statuses"]:
		var row := good.duplicate(true)
		row.erase(key)
		bad.append(row)
	for change: Array in [["impacts", [4, 8]], ["impacts", []], ["statuses", []], ["end_tick", 16.0],
			["statuses", [{"id": StatusDef.HASTE, "duration_ticks": 480}]],
			["statuses", [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 30}]]]:
		var row := good.duplicate(true)
		row[change[0]] = change[1]
		bad.append(row)
	for row: Dictionary in bad:
		_assert_rejected(ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword"),
			ClassSkillCompiler.INVALID_DEFINITION)


func test_rejections_have_stable_reasons() -> void:
	assert_eq([ClassSkillCompiler.UNKNOWN_SKILL, ClassSkillCompiler.WRONG_CLASS,
		ClassSkillCompiler.NO_COMBAT_DEFINITION, ClassSkillCompiler.WRONG_RANK,
		ClassSkillCompiler.WRONG_FAMILY, ClassSkillCompiler.UNSUPPORTED_DELIVERY],
		[&"unknown_skill", &"wrong_class", &"no_combat_definition", &"wrong_rank", &"wrong_family",
			&"unsupported_delivery"])
	_assert_rejected(_compile(&"nothing"), ClassSkillCompiler.UNKNOWN_SKILL)
	_assert_rejected(_compile(&""), ClassSkillCompiler.UNKNOWN_SKILL)
	for class_id: StringName in [&"base", &"archer", &""]:
		_assert_rejected(ClassSkillCompiler.compile(class_id, &"warrior_whirl", 1, &"sword"),
			ClassSkillCompiler.WRONG_CLASS)
	for id: StringName in [&"warrior_iron_will",
			&"warrior_maelstrom", &"warrior_endless_rampage"]:
		_assert_rejected(_compile(id), ClassSkillCompiler.NO_COMBAT_DEFINITION)
	for rank: int in [-1, 0, 6]:
		for id: StringName in [&"warrior_whirl", &"warrior_iron_skin", &"warrior_war_cry"]:
			_assert_rejected(_compile(id, rank), ClassSkillCompiler.WRONG_RANK)
	for family: StringName in [&"bow", &"wand", &"", &"claw"]:
		for id: StringName in [&"warrior_whirl", &"warrior_war_cry"]:
			_assert_rejected(_compile(id, 1, family), ClassSkillCompiler.WRONG_FAMILY)


func _assert_rejected(out: ClassSkillCompiler.Compiled, reason: StringName) -> void:
	assert_false(out.accepted)
	assert_eq(out.reason, reason)
	assert_null(out.action)
	assert_eq(out.rows.size(), 0)


func test_every_call_returns_fresh_values() -> void:
	var first := _compile(&"warrior_rending_slash")
	first.action.statuses[0].magnitude_bps = 1
	first.action.area_shape.range_units = 1.0
	var second := _compile(&"warrior_rending_slash")
	assert_eq(second.action.statuses[0].magnitude_bps, 1500)
	assert_eq(second.action.area_shape.range_units, 70.0)
	_compile(&"warrior_iron_skin").rows[0].value = 1
	assert_eq(_compile(&"warrior_iron_skin").rows[0].value, 400)


func test_the_compiler_names_no_class_skill_or_family() -> void:
	var source := FileAccess.get_file_as_string("res://game/application/skills/class_skill_compiler.gd")
	assert_false(source.is_empty())
	for class_id: StringName in V101SkillCatalog.class_ids():
		assert_false(source.contains('&"%s' % class_id), String(class_id))
		for node: SkillNodeDef in V101SkillCatalog.for_class(class_id):
			assert_false(source.contains(String(node.skill_id)), String(node.skill_id))
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		assert_false(source.contains('&"%s"' % family), String(family))


func test_each_damage_skill_lands_its_hits_in_a_real_host() -> void:
	# [ticks after start, damage] against PDEF 2 with a Sword at PATK 132.
	var expected: Dictionary = {
		&"warrior_whirl": [[10, 104], [20, 104], [30, 104]],
		&"warrior_rending_slash": [[14, 209]],
		&"warrior_earthsplitter": [[18, 235]],
		&"warrior_seismic_ring": [[24, 288]],
	}
	for id: StringName in expected:
		var action := _compile(id).action
		_open(action)
		assert_eq(_cast(action), expected[id], String(id))
		assert_eq(host.class_resource_amount(hero), 0, "%s: cost debited once" % id)
		var applied: Array = action.statuses.map(func(status: StatusDef) -> StringName: return status.status_id)
		if id != &"warrior_earthsplitter":  # its 30-tick Stun has lapsed by the end of the cast
			assert_eq(host.actor_statuses(foe).keys(), applied, String(id))


func test_fault_line_leaves_six_slow_pulses_without_refreshing_stun() -> void:
	var action := ClassSkillCompiler.compile(&"warrior", &"warrior_earthsplitter", 1, &"sword",
		{"warrior_earthsplitter": 1, "warrior_fault_line": 1}).action
	_open(action)
	assert_eq(_cast(action).size(), 1)
	var ticks: Array[int] = []
	for step in 165:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.action_def_id == action.action_id:
				ticks.append(event.tick)
	assert_eq(ticks, [48, 78, 108, 138, 168, 198])
	assert_eq(host.actor_statuses(foe).keys(), [StatusDef.SLOW])
	assert_eq(host.class_resource_amount(hero), 0)


func test_tremor_counts_distinct_normals_and_resets_on_swap() -> void:
	for rank in range(1, 6):
		var actor := Combatant.new()
		actor.bind_chain_family(&"hammer")
		actor.conditional_effects.append_array(_compile(&"warrior_tremor", rank).conditions)
		var count: int = [6, 6, 5, 5, 4][rank - 1]
		for i in range(1, count):
			assert_null(actor.normal_stun(i, &"hammer"))
			assert_null(actor.normal_stun(i, &"hammer"))
		var stun := actor.normal_stun(count, &"hammer")
		assert_eq(stun.status_id, StatusDef.STUN)
		assert_eq(stun.duration_ticks, [15, 18, 15, 18, 18][rank - 1])
		assert_null(actor.normal_stun(count, &"hammer"))
		assert_null(actor.normal_stun(count + 1, &"hammer"))
		actor.bind_chain_family(&"sword")
		for i in range(1, count):
			assert_null(actor.normal_stun(count + 1 + i, &"sword"))
