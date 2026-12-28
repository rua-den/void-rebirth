extends "res://tests/unit/V101_LOOP_BRAWLER/brawler_case.gd"
## W4-03 (V101-D71): the three Brawler rows, every rank, synergy and compiled shapes.

const SKILLS: Array[StringName] = [&"brawler_rising_dragon", &"brawler_hundred_fists", &"brawler_rend"]
const HUNDRED_TICKS: Array = [6, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72]


func test_only_the_live_brawler_skills_have_a_definition() -> void:
	var live := SKILLS.duplicate()
	live.append_array([&"brawler_momentum", &"brawler_second_wind", &"brawler_iron_rush", &"brawler_meteor_fist", &"brawler_feral_frenzy", &"brawler_predator"])
	for node: SkillNodeDef in V101SkillCatalog.for_class(&"brawler"):
		assert_eq(ClassSkillCompiler.has_live_definition(node.skill_id), live.has(node.skill_id),
			String(node.skill_id))


func test_rows_match_the_decision() -> void:
	# [coefficients, impacts, end, max targets, cone reach, statuses as [id, magnitude, duration]]
	var table: Dictionary = {
		&"brawler_rising_dragon": [[11000, 12000, 13000, 14000, 15000], [10, 20], 34, 1, 40.0,
			[[StatusDef.STUN, 0, 18]]],
		&"brawler_hundred_fists": [[2600, 2860, 3120, 3380, 3640], HUNDRED_TICKS, 84, 1, 35.0, []],
		&"brawler_rend": [[7000, 7666, 8333, 9000, 9666], [8, 14, 20], 32, 4, 50.0,
			[[StatusDef.ARMOR_BREAK, 1500, 240]]],
	}
	for id: StringName in table:
		var row := V101SkillCombatCatalog.definition(id)
		var statuses: Array = row["statuses"].map(func(status: Dictionary) -> Array:
			return [status["id"], status["magnitude_bps"], status["duration_ticks"]])
		assert_eq([row["coefficient_bps"], row["impacts"], row["end_tick"], row["max_targets"],
			row["shape"]["range_units"], statuses], table[id], String(id))
		assert_eq([row["shape"]["kind"], row["shape"]["angle_degrees"]],
			[ImpactShape.Kind.CONE, 90.0], String(id))
		assert_eq([row["delivery"], row["speed_channel"], row["channel"], row["center_source"]],
			[ActionDef.INSTANT, StatRegistry.ATTACK_SPEED, DamageRequest.PHYSICAL, true], String(id))


func test_every_rank_with_and_without_synergy() -> void:
	# family -> skill -> the five compiled coefficients. Synergy is 115% with the branch family.
	var expected: Dictionary = {
		&"gloves": {
			&"brawler_rising_dragon": [12650, 13800, 14950, 16100, 17250],
			&"brawler_hundred_fists": [2990, 3289, 3588, 3887, 4186],
			&"brawler_rend": [7000, 7666, 8333, 9000, 9666]},
		&"claws": {
			&"brawler_rising_dragon": [11000, 12000, 13000, 14000, 15000],
			&"brawler_hundred_fists": [2600, 2860, 3120, 3380, 3640],
			&"brawler_rend": [8050, 8815, 9582, 10350, 11115]},
		&"knuckle_dusters": {
			&"brawler_rising_dragon": [11000, 12000, 13000, 14000, 15000],
			&"brawler_hundred_fists": [2600, 2860, 3120, 3380, 3640],
			&"brawler_rend": [7000, 7666, 8333, 9000, 9666]},
	}
	for family: StringName in expected:
		for id: StringName in expected[family]:
			var node := V101SkillCatalog.find(id)
			for rank: int in range(1, 6):
				var label := "%s R%d %s" % [id, rank, family]
				var out := _compile(id, rank, family)
				assert_true(out.accepted, label + " " + out.reason)
				var def := out.action
				assert_eq(def.coefficient_bps, expected[family][id][rank - 1], label)
				assert_eq([def.action_id, def.category, def.origin_family_id, def.resource_id,
					def.resource_cost, def.cooldown_ticks],
					[id, ActionDef.CLASS_ACTIVE, family, &"chi", node.resource_cost, node.cooldown_ticks], label)
				assert_eq(def.range_units, def.area_reach_units(), label)


func test_timing_costs_and_cooldowns() -> void:
	# [windup, recovery, impact offsets, cap, reach, cost, cooldown]
	var expected: Dictionary = {
		&"brawler_rising_dragon": [10, 24, [10, 20], 1, 40.0, 3000, 480],
		&"brawler_hundred_fists": [6, 78, HUNDRED_TICKS, 1, 35.0, 5000, 720],
		&"brawler_rend": [8, 24, [8, 14, 20], 4, 50.0, 3000, 480],
	}
	for id: StringName in expected:
		var def := _compile(id).action
		assert_eq([def.windup_ticks, def.recovery_ticks, Array(def.impact_offsets), def.area_max_targets,
			def.range_units, def.resource_cost, def.cooldown_ticks], expected[id], String(id))
		assert_almost_eq(def.area_shape.half_angle_radians, PI / 4.0, 0.0001)
