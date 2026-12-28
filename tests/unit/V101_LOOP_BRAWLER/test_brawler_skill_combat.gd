extends "res://tests/unit/V101_LOOP_BRAWLER/brawler_case.gd"
## W4-03 (V101-D71): the damage oracles, caps and statuses through the real typed host.


func test_the_attack_premise_of_the_damage_oracles() -> void:
	assert_eq(_brawler_stats(31).physical_atk, 131)
	assert_eq(_brawler_stats(50).physical_atk, 169)


func test_rising_dragon_rank_1_with_gloves_hits_163_twice_and_stuns() -> void:
	var def := _compile(&"brawler_rising_dragon").action
	_open(def)
	assert_eq(_cast(def), [[10, 0, 163], [20, 0, 163]])
	assert_eq(host.actor_statuses(foes[0]).keys(), [StatusDef.STUN])


func test_rising_dragon_on_a_boss_deals_full_damage_and_no_stun() -> void:
	var def := _compile(&"brawler_rising_dragon").action
	assert_true(AreaCatalog.is_boss_id(&"hollow_warden"))
	_open(def, 31, [FOE_AT], 2, 5000, &"hollow_warden")
	assert_eq(_cast(def), [[10, 0, 163], [20, 0, 163]])
	assert_eq(host.actor_statuses(foes[0]).keys(), [])


## PDEF 20: the first impact is not yet broken; Armor Break acts from the next tick.
func test_rend_rank_1_breaks_armor_after_the_first_impact() -> void:
	var def := _compile(&"brawler_rend").action
	_open(def, 31, [FOE_AT], 20)
	assert_eq(_cast(def), [[8, 0, 71], [14, 0, 74], [20, 0, 74]])
	assert_eq(host.actor_statuses(foes[0]).keys(), [StatusDef.ARMOR_BREAK])


func test_hundred_fists_rank_1_hits_a_still_target_twelve_times_for_576() -> void:
	var def := _compile(&"brawler_hundred_fists").action
	_open(def, 50)
	var hits := _cast(def)
	var expected: Array = []
	for index: int in 12:
		expected.append([6 * (index + 1), 0, 48])
	assert_eq(hits, expected)
	assert_eq(hits.reduce(func(sum: int, hit: Array) -> int: return sum + hit[2], 0), 576)
	assert_eq(host.class_resource_amount(hero), 0, "the whole pool was the cost, once")


## 130 HP dies on the third 48. The later impacts turn to the next enemy in reach (V101-D79).
func test_hundred_fists_moves_to_another_enemy_when_the_target_dies() -> void:
	var def := _compile(&"brawler_hundred_fists").action
	_open(def, 50, [Vector2(20, 0), Vector2(30, 0), Vector2(0, 30)], 2, 130)
	var hits := _cast(def)
	assert_eq(hits.map(func(hit: Array) -> int: return hit[1]), [0, 0, 0, 1, 1, 1, 2, 2, 2])
	assert_eq(hits.map(func(hit: Array) -> int: return hit[0]), [6, 12, 18, 24, 30, 36, 42, 48, 54])


func test_hundred_fists_hits_nothing_more_when_nobody_else_is_in_reach() -> void:
	var def := _compile(&"brawler_hundred_fists").action
	_open(def, 50, [Vector2(20, 0), Vector2(0, 36), Vector2(-36, 0)], 2, 130)
	assert_eq(_cast(def), [[6, 0, 48], [12, 0, 48], [18, 0, 48]])


func test_target_caps_and_cone_reach() -> void:
	# In the cone by distance; then one beside it and one past every reach.
	var crowd: Array[Vector2] = [Vector2(20, 0), Vector2(25, 0), Vector2(30, 0), Vector2(33, 0),
		Vector2(34, 0), Vector2(0, 20), Vector2(51, 0)]
	for expected: Array in [[&"brawler_rising_dragon", [0]], [&"brawler_hundred_fists", [0]],
			[&"brawler_rend", [0, 1, 2, 3]]]:
		var def := _compile(expected[0]).action
		_open(def, 31, crowd)
		var struck: Dictionary = {}
		for hit: Array in _cast(def):
			struck[hit[1]] = true
		assert_eq(struck.keys(), expected[1], String(expected[0]))
	# Each cone ends at its own reach.
	for expected: Array in [[&"brawler_hundred_fists", 35.0], [&"brawler_rising_dragon", 40.0],
			[&"brawler_rend", 50.0]]:
		var def := _compile(expected[0]).action
		_open(def, 31, [Vector2(expected[1], 0)])
		assert_gt(_cast(def).size(), 0, String(expected[0]))
		_open(def, 31, [Vector2(float(expected[1]) + 0.5, 0)])
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, foes[0], def.action_id)), &"")
		var out := host.step()
		assert_eq(out.events.filter(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTION_STARTED).size(), 0, String(expected[0]))


## D47 and D71: Gloves normals from an empty pool; the first hit gives nothing, each later
## one 800, so 3000 is reached on the fifth hit.
func test_gloves_normals_fill_3000_chi_on_the_fifth_hit() -> void:
	var diag := ValidationResult.new()
	var normal := V101W2BaseWeaponContent.normal_action(&"gloves", diag)
	assert_true(diag.is_valid(), diag.summary())
	after_each()
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	var skill := _compile(&"brawler_rising_dragon").action
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, V101ClassCatalog.profile(&"brawler"), 31,
		[normal, skill], &"fixture")
	var base := StatBlock.create(5000, 1, 0)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	var foe := _spawn(Combatant.Team.ENEMY, FOE_AT, ClassStatProfile.create(&"fixture", &"w4", base,
		StatBlock.new()), 1, [_normal(&"claw", &"claw")], &"fixture")
	var rule := ClassResourceRule.from_row(V101ClassCatalog.resource_row(&"brawler"))
	var ids: Array[StringName] = [skill.action_id]
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, ids, rule.resource_id,
		rule.capacity_x100, rule.initial_x100, rule.regen_x100, rule.regen_interval_ticks, rule))
	var after_hit: Array = []
	var sequence := 0
	for step: int in 200:
		sequence += 1
		host.submit_attack(AttackIntent.create(sequence, hero, foe, normal.action_id))
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ATTACK_HIT and event.actor.equals(hero):
				after_hit.append(host.class_resource_amount(hero))
		if after_hit.size() == 5:
			break
	assert_eq(after_hit.size(), 5)
	assert_lt(after_hit[0], 800, "regeneration only")
	assert_lt(after_hit[3], 3000)
	assert_gte(after_hit[4], 3000)


func test_rush_closes_distance_and_stuns_only_on_contact() -> void:
	var action := _compile(&"brawler_iron_rush").action
	_open(action, 31, [Vector2(98, 0)])
	assert_eq(_cast(action), [[14, 0, 233]])
	assert_eq(host.actor_statuses(foes[0]).keys(), [StatusDef.STUN])
	var variant := V101SkillCombatCatalog.definition(action.action_id)
	variant["contact_range"] = 101.0
	var node := V101SkillCatalog.find(action.action_id)
	assert_false(ClassSkillCompiler.compile_definition(node, variant, &"brawler", 1, &"gloves").accepted)
	variant["contact_range"] = 20.0
	assert_true(ClassSkillCompiler.compile_definition(node, variant, &"brawler", 1, &"gloves").accepted)


func test_meteor_fist_breaks_armor_after_initial_damage_at_the_target() -> void:
	var action := _compile(&"brawler_meteor_fist").action
	_open(action, 50, [Vector2(50, 0), Vector2(120, 0), Vector2(150, 0)], 20)
	assert_eq(_cast(action), [[22, 0, 487], [22, 1, 487]])
	assert_eq(host.actor_statuses(foes[1]).keys(), [StatusDef.ARMOR_BREAK])
	assert_true(host.actor_statuses(foes[2]).is_empty())


func test_chain_counts_one_landed_action_and_resets_on_family_change() -> void:
	var body := Combatant.new()
	body.bind_chain_family(&"gloves")
	body.note_normal_contact(1, 1, &"gloves")
	body.note_normal_contact(7, 1, &"gloves")
	assert_eq(body.chain_stacks(7), 0)
	body.note_normal_contact(61, 2, &"gloves")
	assert_eq(body.chain_stacks(61), 1)
	assert_eq(body.chain_stacks(121), 1)
	assert_eq(body.chain_stacks(122), 0)
	for i in 8:
		body.note_normal_contact(122 + i, 3 + i, &"gloves")
	assert_eq(body.chain_stacks(129), 5)
	body.bind_chain_family(&"claws")
	assert_eq(body.chain_stacks(129), 0)


func test_recovery_requires_survival_and_preserves_lock_on_swap() -> void:
	var effect := _compile(&"brawler_second_wind", 5).conditions[0]
	_open(_compile(&"brawler_rend").action)
	var body := Combatant.new()
	body.state = host.actor_state(foes[0])
	body.state._hp = 1750
	assert_eq(body.recover_after_damage(10, effect), 0)
	body.state._hp = 1749
	assert_eq(body.recover_after_damage(10, effect), 1400)
	body.bind_chain_family(&"claws")
	body.state._hp = 1
	assert_eq(body.recover_after_damage(1809, effect), 0)
	assert_eq(body.recover_after_damage(1810, effect), 1400)
	body.state._hp = 0
	assert_eq(body.recover_after_damage(3610, effect), 0)


func test_recovery_event_is_the_clamped_delta_and_two_normals_start_the_chain() -> void:
	_open(_compile(&"brawler_rend").action)
	var player := host._find(hero)
	player.conditional_effects.append_array(_compile(&"brawler_second_wind").conditions)
	player.conditional_effects.append_array(_compile(&"brawler_momentum").conditions)
	player.state._hp = 10
	assert_eq(host.submit_attack(AttackIntent.create(1, foes[0], hero, &"claw")), &"")
	var heals: Array[int] = []
	for tick in 5:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ALLY_HEALED:
				assert_true(event.actor.equals(hero))
				heals.append(event.amount)
	assert_eq(heals, [floori(player.state.max_hp() * 0.15)])
	for tick in [6, 10]:
		assert_eq(host.submit_attack(AttackIntent.create(tick, hero, foes[0], &"strike")), &"")
		for offset in 4:
			host.step()
	assert_eq(player.chain_stacks(14), 1)


func test_iron_avalanche_echo_uses_sixty_percent_at_the_original_point() -> void:
	var action := ClassSkillCompiler.compile(&"brawler", &"brawler_meteor_fist", 1, &"gloves",
		{"brawler_meteor_fist": 1, "brawler_iron_avalanche": 1}).action
	_open(action, 50, [FOE_AT], 0)
	assert_eq(_cast(action), [[22, 0, 507], [42, 0, 304]])
	assert_eq(action.coefficient_bps, 30000)
	assert_eq(action.statuses.size(), 1)
	assert_eq(host.class_resource_amount(hero), 0)
