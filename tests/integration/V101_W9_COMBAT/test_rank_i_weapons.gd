extends GutTest

const HERO: StringName = &"char_1"
const FAMILIES: Array[StringName] = [&"saber", &"hammer", &"claws", &"knuckle_dusters", &"crossbow", &"bow", &"dual_blades", &"rod", &"spellbook", &"curved_sword"]


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true))
	return host


func _hero(host: SimulationHost, family: StringName, mastery: int = 0,
		condition: ConditionalSkillEffect = null, skill: ActionDef = null, second: ActionDef = null) -> ActorRef:
	var diag := ValidationResult.new()
	var profile := V101W1BattleContent.base_profile()
	profile.base.physical_atk = 100
	profile.base.magic_atk = 100
	var spawn := ActorSpawn.new()
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = HERO
	spawn.profile = profile
	spawn.level = 30
	spawn.radius = 12.0
	spawn.position = Vector2.ZERO
	spawn.action_definitions = V101W2PlaytestPolicy.actions_for_family(family, diag)
	if spawn.action_definitions.size() != 2:
		fail_test(diag.summary())
		return null
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	if skill != null:
		spawn.action_definitions.append(skill)
	if second != null:
		spawn.action_definitions.append(second)
	var primary := V101W2BaseWeaponContent.resolve_equipped_passive(family, AttributeAllocation.new(), diag)
	spawn.effective_primary = primary.primary_snapshot()
	spawn.w2_mastery = W2MasteryCombatStamp.create(family, mastery)
	if condition != null:
		spawn.conditional_effects.append(condition)
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _foe(host: SimulationHost, position: Vector2, definition: StringName = &"grunt", hp: int = 10000) -> ActorRef:
	var spawn := V101W1BattleContent.enemy_spawn(&"grunt", position, 1)
	spawn.definition_id = definition
	spawn.radius = 12.0
	spawn.profile.base.max_hp = hp
	spawn.profile.base.physical_def = 0
	spawn.profile.base.magic_def = 0
	var diag := ValidationResult.new()
	var ref := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ref


func _step(host: SimulationHost, ticks: int) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	for index: int in ticks:
		var result := host.step()
		assert_true(result.rejections.is_empty(), str(result.rejections))
		events.append_array(result.events)
	return events


func _kind(events: Array[SimEvent], id: StringName) -> Array[SimEvent]:
	return events.filter(func(event: SimEvent) -> bool: return event.type == id)


func test_rank_i_stats_actions_and_weapon_family_gate() -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_owner_kit(diag)
	var rows := {
		&"saber": [[9000, 14, 33, 45.0, 3], [15000, 14, 36, 60.0, 5, 240], &"str"],
		&"hammer": [[16000, 22, 48, 40.0, 0], [17000, 20, 44, 70.0, 6, 300], &"str"],
		&"knuckle_dusters": [[3600, 6, 22, 28.0, 0], [16000, 12, 32, 90.0, 5, 240], &"str"],
		&"crossbow": [[15000, 20, 60, 320.0, 0], [9000, 12, 40, 320.0, 0, 240], &"str"],
		&"bow": [[9500, 14, 40, 360.0, 0], [20000, 24, 48, 360.0, 0, 300], &"agi"],
		&"spellbook": [[6000, 10, 34, 280.0, 0], [0, 18, 36, 280.0, 6, 480], &"int"],
		&"rod": [[9500, 14, 36, 300.0, 0], [14000, 16, 36, 260.0, 0, 270], &"int"],
		&"curved_sword": [[8500, 9, 27, 40.0, 2], [15000, 12, 30, 100.0, 5, 270], &"agi"],
		&"dual_blades": [[3000, 5, 18, 30.0, 0], [4000, 6, 36, 30.0, 0, 270], &"agi"],
		&"claws": [[3500, 6, 30, 32.0, 0], [20000, 14, 34, 120.0, 0, 300], &"agi"],
	}
	for family: StringName in FAMILIES:
		var actions := V101W2PlaytestPolicy.actions_for_family(family, diag)
		assert_eq(actions.size(), 2)
		var normal := actions[0]
		var active := actions[1]
		assert_eq([normal.coefficient_bps, normal.windup_ticks, normal.windup_ticks + normal.recovery_ticks,
			normal.range_units, normal.area_max_targets], rows[family][0])
		assert_eq([active.coefficient_bps, active.windup_ticks, active.windup_ticks + active.recovery_ticks,
			active.range_units, active.area_max_targets, active.cooldown_ticks], rows[family][1])
		var magic: bool = V101ItemTemplate.FAMILY_CLASSES[family] == &"wizard"
		if magic:
			for def: ActionDef in actions:
				assert_eq(def.damage_channel, DamageRequest.MAGIC)
				assert_eq(def.speed_channel, StatRegistry.CAST_SPEED)
		var rules := AttributeScalingRule.family_rules(family)
		assert_eq(rules.size(), 1)
		assert_eq([rules[0].attribute_id, rules[0].stat_id, rules[0].per_point],
			[rows[family][2], StatRegistry.MAGIC_ATK if magic else StatRegistry.PHYSICAL_ATK, 1])
		var profession: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
		var allocation := AttributeAllocation.new()
		assert_not_null(policy.compile_loadout(family, 30, allocation, [], [], rules, diag, null, profession))
		assert_null(policy.compile_loadout(family, 30, allocation, [], [], rules, ValidationResult.new()))
		assert_null(policy.compile_loadout(family, 30, allocation, [], [], rules, ValidationResult.new(), null, &"warrior" if magic else &"wizard"))
	assert_true(diag.is_valid(), diag.summary())
	assert_true(V101W2PlaytestPolicy.actions_for_family(&"unknown_bow", ValidationResult.new()).is_empty())


func test_saber_normal_splashes_once_and_skips_every_primary_victim() -> void:
	var host := _host()
	var hero := _hero(host, &"saber", 8)
	var primary := _foe(host, Vector2(24, 0))
	var near := _foe(host, Vector2(28, 2))
	var third := _foe(host, Vector2(30, -8))
	var extra := _foe(host, Vector2(20, 30))
	var distant := _foe(host, Vector2(20, 100))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, primary, &"w9_saber_normal")), &"")
	var hits := _kind(_step(host, 34), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 4)
	if hits.size() == 4:
		assert_true(hits[0].other_actor.equals(primary))
		assert_true(hits[1].other_actor.equals(near))
		assert_true(hits[2].other_actor.equals(third))
		assert_true(hits[3].other_actor.equals(extra))
		assert_true(hits[3].mastery_secondary)
		assert_eq(hits[3].tick, hits[0].tick)
	assert_eq(host.actor_state(distant).hp(), 10000)
	host.stop()


func test_hammer_autocast_hits_radius_and_only_stuns_non_boss() -> void:
	var host := _host()
	var hero := _hero(host, &"hammer")
	var primary := _foe(host, Vector2(70, 0))
	var rear := _foe(host, Vector2(-60, 0))
	var boss := _foe(host, Vector2(0, 50), &"gearwright")
	var outside := _foe(host, Vector2(70.1, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(boss))
	assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
	var events := _step(host, 22)
	assert_eq(_kind(events, SimEvent.ACTION_STARTED).size(), 1)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 3)
	assert_eq(host.actor_statuses(primary).get(StatusDef.STUN, {}).get("expires_tick", -1), 38)
	assert_eq(host.actor_statuses(rear).get(StatusDef.STUN, {}).get("expires_tick", -1), 38)
	assert_false(host.actor_statuses(boss).has(StatusDef.STUN))
	assert_eq(host.actor_state(outside).hp(), 10000)
	host.stop()


func test_claws_lunges_for_ten_ticks_then_hits_only_selected_target() -> void:
	var host := _host()
	var hero := _hero(host, &"claws", 8)
	var target := _foe(host, Vector2(120, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
	var bystander := _foe(host, Vector2(48, 0))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 10)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
	assert_almost_eq(host.actor_snapshot(hero).actor.position.x, 96.0, 0.001)
	events.append_array(_step(host, 5))
	var hits := _kind(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 1)
	if hits.size() == 1:
		assert_true(hits[0].other_actor.equals(target))
		assert_eq(hits[0].tick, 14)
		assert_eq(hits[0].end_tick, 34)
	assert_eq(host.actor_state(bystander).hp(), 10000)
	assert_eq(host.request_equipped_weapon_active(hero), IntentRejection.ON_COOLDOWN)
	host.stop()


func test_claws_normal_has_three_contacts_but_one_splash() -> void:
	var host := _host()
	var hero := _hero(host, &"claws", 8)
	var target := _foe(host, Vector2(32, 0))
	var neighbor := _foe(host, Vector2(32, 20))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_claws_normal")), &"")
	var hits := _kind(_step(host, 31), SimEvent.ATTACK_HIT)
	var primary_ticks: Array[int] = []
	var splashes: Array[SimEvent] = []
	for hit: SimEvent in hits:
		if hit.mastery_secondary:
			splashes.append(hit)
		else:
			assert_true(hit.other_actor.equals(target))
			primary_ticks.append(hit.tick)
	assert_eq(primary_ticks, [6, 12, 18] as Array[int])
	assert_eq(splashes.size(), 1)
	if splashes.size() == 1:
		assert_true(splashes[0].other_actor.equals(neighbor))
	host.stop()


func test_knuckle_dusters_jabs_and_attack_speed_contribution() -> void:
	var diag := ValidationResult.new()
	var passive := V101W2BaseWeaponContent.equipped_passive(&"knuckle_dusters", diag)
	var rows := passive.combat_rows(diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.size(), 1)
	assert_eq([rows[0].source_id, rows[0].stat_id, rows[0].modifier_kind, rows[0].value],
		[&"w9_knuckle_dusters_passive", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 500])
	var host := _host()
	var hero := _hero(host, &"knuckle_dusters", 8)
	var target := _foe(host, Vector2(28, 0))
	var neighbor := _foe(host, Vector2(28, 12))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_knuckle_dusters_normal")), &"")
	var hits := _kind(_step(host, 23), SimEvent.ATTACK_HIT)
	var ticks: Array[int] = []
	var splashes := 0
	for hit: SimEvent in hits:
		if hit.mastery_secondary:
			assert_true(hit.other_actor.equals(neighbor))
			splashes += 1
		else:
			assert_true(hit.other_actor.equals(target))
			ticks.append(hit.tick)
	assert_eq(ticks, [6, 12] as Array[int])
	assert_eq(splashes, 1)
	host.stop()


func test_shockwave_punch_uses_a_forward_line_and_caps_at_five_targets() -> void:
	var host := _host()
	var hero := _hero(host, &"knuckle_dusters")
	var primary := _foe(host, Vector2(25, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(primary))
	var edge := _foe(host, Vector2(32, -12))
	var side := _foe(host, Vector2(32, 12.1))
	var rear := _foe(host, Vector2(-25, 0))
	for x: int in [40, 50, 60, 70]:
		_foe(host, Vector2(x, 0))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var hits := _kind(_step(host, 14), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 5)
	for hit: SimEvent in hits:
		assert_eq(hit.tick, 12)
		assert_eq(hit.end_tick, 32)
	assert_lt(host.actor_state(edge).hp(), 10000)
	assert_eq(host.actor_state(side).hp(), 10000)
	assert_eq(host.actor_state(rear).hp(), 10000)
	host.stop()


func test_crossbow_three_bolts_freeze_heading_and_bonus_checks_each_interceptor() -> void:
	var effect := V101W2BaseWeaponContent.contact_passive(&"crossbow")
	assert_true(effect.validate().is_valid())
	assert_eq(effect.source_id, &"w9_crossbow_passive")
	assert_null(V101W2BaseWeaponContent.contact_passive(&"slingshot"))
	var active := V101W2BaseWeaponContent.active_action(&"crossbow", ValidationResult.new())
	assert_true(active.freeze_projectile_heading)
	assert_true(active.first_eligible_contact())
	assert_eq([active.projectile_travel_limit_units, active.projectile_speed_units_s,
		active.projectile_hit_radius, active.projectile_expiry_ticks], [320.0, 600.0, 4.0, 65])
	for group: StringName in [&"grunt", &"brute", &"turret", &"gearwright"]:
		var host := _host()
		var hero := _hero(host, &"crossbow")
		_empty_focus(host, hero)
		var intended := _foe(host, Vector2(320, 0))
		assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(intended))
		var blocker := _foe(host, Vector2(60, 0), group)
		assert_eq(host.request_equipped_weapon_active(hero), &"")
		var events := _step(host, 41)
		var releases := _kind(events, SimEvent.PROJECTILE_RELEASED)
		assert_eq(releases.map(func(e: SimEvent) -> int: return e.tick), [12, 18, 24])
		var hits := _kind(events, SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 3)
		var atk := host.actor_state(hero).final_stats().physical_atk
		var damage := DamageFormula.pre_defense(atk, 9000 if group == &"grunt" else 9900)
		for hit: SimEvent in hits:
			assert_true(hit.other_actor.equals(blocker))
			assert_eq(hit.applied_damage, damage, String(group))
		assert_eq(host.actor_state(intended).hp(), 10000)
		assert_eq(host.class_resource_amount(hero), 600)
		host.stop()


func _empty_focus(host: SimulationHost, hero: ActorRef) -> void:
	var row := V101ClassCatalog.resource_row(&"archer")
	row[&"initial_x100"] = 0
	row[&"regen_x100"] = 0
	var rule := ClassResourceRule.from_row(row)
	assert_true(host.register_class_actions(hero, &"rank_1", [], rule.resource_id, rule.capacity_x100,
		0, 0, rule.regen_interval_ticks, rule))


func test_piercing_arrow_orders_distinct_victims_and_grants_one_focus_credit() -> void:
	var host := _host()
	var hero := _hero(host, &"bow")
	_empty_focus(host, hero)
	var aim := _foe(host, Vector2(350, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(aim))
	var far := _foe(host, Vector2(180, 0))
	var first := _foe(host, Vector2(60, 0))
	var tied := _foe(host, Vector2(60, 0))
	var off_axis := _foe(host, Vector2(40, 16))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 110)
	var hits := _kind(events, SimEvent.ATTACK_HIT)
	assert_eq(_kind(events, SimEvent.PROJECTILE_RELEASED).size(), 1)
	assert_eq(_kind(events, SimEvent.ACTION_MISSED).size(), 0)
	assert_eq(hits.size(), 3)
	if hits.size() == 3:
		assert_eq(hits[0].tick, hits[1].tick)
		assert_gt(hits[2].tick, hits[0].tick)
		for index: int in 3:
			assert_true(hits[index].other_actor.equals([first, tied, far][index]))
			assert_eq(hits[index].projectile_continues, index < 2)
			assert_eq(hits[index].impact_index, -1, "A single release has no multi-shot ordinal.")
	assert_eq(host.class_resource_amount(hero), 200)
	assert_eq(host.actor_state(aim).hp(), 10000)
	assert_eq(host.actor_state(off_axis).hp(), 10000)
	host.stop()


func test_bow_contact_limit_validates_and_partial_hits_never_emit_a_second_miss() -> void:
	var diag := ValidationResult.new()
	var normal := V101W2BaseWeaponContent.normal_action(&"bow", diag)
	var active := V101W2BaseWeaponContent.active_action(&"bow", diag)
	assert_eq([normal.projectile_contact_limit, active.duplicate_def().projectile_contact_limit], [1, 3])
	assert_eq([active.projectile_speed_units_s, active.projectile_hit_radius, active.projectile_expiry_ticks], [520.0, 3.0, 84])
	normal.projectile_contact_limit = 3
	assert_false(normal.validate().is_valid())
	for limit: int in [0, 4]:
		active.projectile_contact_limit = limit
		assert_false(active.validate().is_valid())
	var rows := V101W2BaseWeaponContent.equipped_passive(&"bow", diag).combat_rows(diag)
	assert_true(diag.is_valid(), diag.summary())
	assert_eq(rows.size(), 2)
	assert_eq([rows[0].stat_id, rows[0].modifier_kind, rows[0].value], [StatRegistry.PROJECTILE_SPEED, StatRegistry.FLAT, 500])
	assert_eq([rows[1].stat_id, rows[1].modifier_kind, rows[1].value], [StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 300])
	var host := _host()
	var hero := _hero(host, &"bow")
	var aim := _foe(host, Vector2(60, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(aim))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 110)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 1)
	assert_eq(_kind(events, SimEvent.ACTION_MISSED).size(), 0)
	host.stop()


func _rear_bonus() -> ConditionalSkillEffect:
	var effect := ConditionalSkillEffect.new()
	effect.source_id = &"fixture_rear"
	effect.kind = ConditionalSkillEffect.Kind.TARGET_REAR
	effect.value_bps = 1000
	return effect


func test_direct_rear_bonus_is_a_strict_contact_condition() -> void:
	var invalid := _rear_bonus()
	invalid.threshold_bps = 1000
	assert_false(invalid.validate().is_valid())
	for side: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		var host := _host()
		var hero := _hero(host, &"hammer", 0, _rear_bonus())
		var foe := _foe(host, side * 30.0)
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, foe, &"w9_hammer_normal")), &"")
		var hits := _kind(_step(host, 23), SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 1)
		assert_eq(host.actor_facing(foe), Vector2.RIGHT)
		var atk := host.actor_state(hero).final_stats().physical_atk
		assert_eq(hits[0].applied_damage, DamageFormula.pre_defense(atk, 17600 if side == Vector2.RIGHT else 16000))
		host.stop()


func test_dual_blades_flurry_stacks_rear_terms_once_per_landed_stab() -> void:
	var host := _host()
	var hero := _hero(host, &"dual_blades", 0, _rear_bonus())
	var target := _foe(host, Vector2(30, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var hits := _kind(_step(host, 37), SimEvent.ATTACK_HIT)
	assert_eq(hits.map(func(e: SimEvent) -> int: return e.tick), [6, 10, 14, 18, 22, 26])
	var atk := host.actor_state(hero).final_stats().physical_atk
	for hit: SimEvent in hits:
		assert_eq(hit.applied_damage, DamageFormula.pre_defense(atk, 4600))
	host.stop()


func test_dual_blades_stop_at_target_loss_without_retargeting() -> void:
	var host := _host()
	var hero := _hero(host, &"dual_blades")
	var target := _foe(host, Vector2(-30, 0))
	var spare := _foe(host, Vector2(-29, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_dual_blades_normal")), &"")
	var hits := _kind(_step(host, 6), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].applied_damage, DamageFormula.pre_defense(host.actor_state(hero).final_stats().physical_atk, 3000))
	assert_true(host.remove_actor(target))
	assert_true(_kind(_step(host, 14), SimEvent.ATTACK_HIT).is_empty())
	assert_eq(host.actor_state(spare).hp(), 10000)
	host.stop()


func test_piercing_first_positive_contact_after_earlier_trap_kill_grants_focus_once() -> void:
	var host := _host()
	var trap := ClassSkillCompiler.compile(&"archer", &"archer_trap", 1, &"bow").action
	var hero := _hero(host, &"bow", 0, null, trap)
	var row := V101ClassCatalog.resource_row(&"archer")
	row[&"initial_x100"] = trap.resource_cost
	row[&"regen_x100"] = 0
	row[&"gain_kill_x100"] = 100 # Distinguish the kill receipt from the unmodified +200 hit rule.
	var rule := ClassResourceRule.from_row(row)
	assert_true(host.register_class_actions(hero, &"rank_1", [trap.action_id], rule.resource_id,
		rule.capacity_x100, trap.resource_cost, 0, rule.regen_interval_ticks, rule))
	var trap_damage := DamageFormula.pre_defense(host.actor_state(hero).final_stats().physical_atk, trap.coefficient_bps)
	var blocker := _foe(host, Vector2(60, 0), &"grunt", trap_damage + 1)
	var second := _foe(host, Vector2(205, 0))
	var third := _foe(host, Vector2(305, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, blocker, trap.action_id)), &"")
	_step(host, 42)
	assert_eq(host.class_resource_amount(hero), 0)
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(blocker))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var first := _kind(_step(host, 31), SimEvent.ATTACK_HIT)
	assert_eq(first.size(), 2)
	if first.size() == 2:
		assert_eq(first[0].tick, 72)
		assert_eq(first[1].tick, 72)
		assert_eq(first[0].action_def_id, trap.action_id)
		assert_true(first[0].killed)
		assert_eq(first[1].action_def_id, &"w9_bow_active")
		assert_eq(first[1].applied_damage, 0)
	assert_eq(host.class_resource_amount(hero), 100)
	var later := _kind(_step(host, 42), SimEvent.ATTACK_HIT)
	assert_eq(later.size(), 2)
	if later.size() == 2:
		assert_true(later[0].other_actor.equals(second))
		assert_true(later[1].other_actor.equals(third))
		assert_gt(later[1].tick, later[0].tick)
	assert_eq(host.class_resource_amount(hero), 300, "One kill receipt and exactly one Focus hit grant.")
	host.stop()


func test_curved_sword_normal_cone_and_equipped_group() -> void:
	var diag := ValidationResult.new()
	var allocation := AttributeAllocation.new()
	assert_true(allocation.grant_levels(1, 5, AttributeAllocation.BASE))
	assert_true(allocation.allocate(&"agi", 20))
	var bound := V101W2BaseWeaponContent.resolve_equipped_passive(&"curved_sword", allocation, diag, &"assassin")
	assert_eq(bound.primary_snapshot().value_q(&"agi"), 22 * StatRegistry.BPS)
	var stats := StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), 30, bound.combat_rows(), diag)
	assert_eq(stats.move_speed, 124.0)
	assert_true(diag.is_valid(), diag.summary())
	var host := _host()
	var hero := _hero(host, &"curved_sword")
	var target := _foe(host, Vector2(20, 0))
	var boundary := _foe(host, Vector2(20, 20))
	var outside := _foe(host, Vector2(10, 11))
	var extra := _foe(host, Vector2(40, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_curved_sword_normal")), &"")
	var hits := _kind(_step(host, 10), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 2)
	assert_lt(host.actor_state(boundary).hp(), 10000)
	assert_eq(host.actor_state(outside).hp(), 10000)
	assert_eq(host.actor_state(extra).hp(), 10000)
	host.stop()


func test_spinning_dash_traverses_clipped_line_before_one_capped_impact() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true, Vector2(92, 100)))
	var hero := _hero(host, &"curved_sword")
	var target := _foe(host, Vector2(20, 0))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
	var edge := _foe(host, Vector2(25, 15))
	var outside := _foe(host, Vector2(25, 15.1))
	var beyond := _foe(host, Vector2(81, 25))
	for x: int in [35, 40, 45]:
		_foe(host, Vector2(x, 0))
	var extra := _foe(host, Vector2(50, 0))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 7)
	assert_eq(_kind(events, SimEvent.ACTION_STARTED)[0].area_shape.range_units, 80.0)
	assert_eq(host.actor_snapshot(hero).actor.position, Vector2(40, 0))
	events.append_array(_step(host, 24))
	assert_eq(host.actor_snapshot(hero).actor.position, Vector2(80, 0))
	var hits := _kind(events, SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 5)
	var seen := {}
	for hit: SimEvent in hits:
		assert_eq(hit.tick, 12)
		assert_eq(hit.end_tick, 30)
		assert_false(seen.has(hit.other_actor.actor_id))
		seen[hit.other_actor.actor_id] = true
	assert_lt(host.actor_state(edge).hp(), 10000)
	for missed: ActorRef in [outside, beyond, extra]:
		assert_eq(host.actor_state(missed).hp(), 10000)
	assert_eq(host.request_equipped_weapon_active(hero), IntentRejection.ON_COOLDOWN)
	host.stop()


func test_traversal_requires_one_locked_line_and_is_data_driven() -> void:
	var variant := V101W2BaseWeaponContent.active_action(&"knuckle_dusters", ValidationResult.new())
	variant.traverse_line = true
	assert_true(variant.duplicate_def().validate().is_valid())
	variant.area_locks_movement = false
	assert_false(variant.validate().is_valid())
	variant.area_locks_movement = true
	variant.area_shape = ImpactShape.circle(Vector2.ZERO, 90.0)
	assert_false(variant.validate().is_valid())

func test_spinning_dash_lands_before_overlapping_bodies_in_either_order() -> void:
	for xs: Array in [[81, 69], [69, 81]]:
		var host := SimulationHost.new()
		assert_true(host.start(1, ValidationResult.new(), 23, HERO, true, Vector2(92, 100)))
		var hero := _hero(host, &"curved_sword")
		var target := _foe(host, Vector2(20, 0))
		for x: int in xs:
			_foe(host, Vector2(x, 0))
		assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
		assert_eq(host.request_equipped_weapon_active(hero), &"")
		var events := _step(host, 15)
		assert_eq(_kind(events, SimEvent.ACTION_STARTED)[0].area_shape.range_units, 45.0)
		assert_eq(host.actor_snapshot(hero).actor.position, Vector2(45, 0))
		assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 1)
		host.stop()


func test_newly_occupied_landing_also_shortens_damage_line() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true, Vector2(92, 100)))
	var hero := _hero(host, &"curved_sword")
	var target := _foe(host, Vector2(20, 0))
	var mover := _foe(host, Vector2(72, 60))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 6)
	host._find(mover).position = Vector2(72, 0)
	events.append_array(_step(host, 10))
	assert_eq(host.actor_snapshot(hero).actor.position, Vector2(48, 0))
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 1)
	assert_eq(host.actor_state(mover).hp(), 10000)
	host.stop()


func test_fully_obstructed_dash_returns_to_origin_without_damage() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true, Vector2(92, 100)))
	var hero := _hero(host, &"curved_sword")
	var target := _foe(host, Vector2(24, 0))
	var mover := _foe(host, Vector2(60, 60))
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var events := _step(host, 6)
	host._find(mover).position = Vector2(60, 0)
	events.append_array(_step(host, 10))
	assert_eq(host.actor_snapshot(hero).actor.position, Vector2.ZERO)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
	assert_eq(host.actor_state(target).hp(), 10000)
	host.stop()


func test_rod_guided_contact_splashes_three_then_mastery_excludes_all_four() -> void:
	for rank: int in [0, 8]:
		var host := _host()
		var hero := _hero(host, &"rod", rank)
		var target := _foe(host, Vector2(100, 0))
		var peers: Array[ActorRef] = []
		for y: int in [10, -10, 20, 30]:
			peers.append(_foe(host, Vector2(100, y)))
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_rod_normal")), &"")
		var events := _step(host, 50)
		assert_eq(_kind(events, SimEvent.PROJECTILE_RELEASED).size(), 1)
		var hits := _kind(events, SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 5 if rank == 8 else 4)
		assert_eq(host.actor_state(target).hp(), 9905)
		for index: int in 3:
			assert_eq(host.actor_state(peers[index]).hp(), 9953)
		if rank == 8:
			assert_lt(host.actor_state(peers[3]).hp(), 10000)
		else:
			assert_eq(host.actor_state(peers[3]).hp(), 10000)
		host.stop()


func test_chain_uses_contact_position_and_never_returns_to_visited_bodies() -> void:
	var host := _host()
	var hero := _hero(host, &"rod")
	var target := _foe(host, Vector2(260, 0))
	var expected := [target, _foe(host, Vector2(350, 0)), _foe(host, Vector2(440, 0)), _foe(host, Vector2(530, 0))]
	var tied := _foe(host, Vector2(260, 90))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_rod_active")), &"")
	var hits := _kind(_step(host, 37), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 4)
	for index: int in hits.size():
		assert_eq(hits[index].tick, 16 + 4 * index)
		assert_true(hits[index].other_actor.equals(expected[index]))
		assert_eq(hits[index].applied_damage, [140, 112, 89, 71][index])
	assert_eq(host.actor_state(tied).hp(), 10000)
	host.stop()


func test_chain_ends_on_empty_hop_and_rejects_partial_plans() -> void:
	var host := _host()
	var hero := _hero(host, &"rod")
	var target := _foe(host, Vector2(150, 0))
	_foe(host, Vector2(240.1, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_rod_active")), &"")
	var events := _step(host, 37)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 1)
	assert_eq(_kind(events, SimEvent.ACTION_MISSED).size(), 1)
	host.stop()
	var active := V101W2BaseWeaponContent.active_action(&"rod", ValidationResult.new())
	active.chain_coefficients.pop_back()
	assert_false(active.validate().is_valid())
	var normal := V101W2BaseWeaponContent.normal_action(&"rod", ValidationResult.new())
	normal.splash_limit = 0
	assert_false(normal.validate().is_valid())


func test_explosive_bolt_only_breaks_the_first_victims_armor() -> void:
	var host := _host()
	var bolt := ClassSkillCompiler.compile(&"archer", &"archer_heavy_bolt", 5, &"crossbow",
		{"archer_explosive_bolt": 1}).action
	assert_eq(bolt.splash_coefficient_bps * 2, bolt.coefficient_bps)
	var hero := _hero(host, &"crossbow", 0, null, bolt)
	var row := V101ClassCatalog.resource_row(&"archer")
	row[&"initial_x100"] = bolt.resource_cost
	row[&"regen_x100"] = 0
	var rule := ClassResourceRule.from_row(row)
	assert_true(host.register_class_actions(hero, &"rank_1", [bolt.action_id], rule.resource_id,
		rule.capacity_x100, bolt.resource_cost, 0, rule.regen_interval_ticks, rule))
	var target := _foe(host, Vector2(100, 0))
	var peers: Array[ActorRef] = []
	for y: int in [10, 20, 30, 40, 60, -60, 61]:
		peers.append(_foe(host, Vector2(100, y)))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, bolt.action_id)), &"")
	var events := _step(host, 40)
	assert_eq(_kind(events, SimEvent.PROJECTILE_RELEASED).size(), 0)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 6)
	assert_true(host.actor_statuses(target).has(StatusDef.ARMOR_BREAK))
	var attack := host.actor_state(hero).final_stats().physical_atk
	for i: int in peers.size():
		assert_false(host.actor_statuses(peers[i]).has(StatusDef.ARMOR_BREAK))
		var damage := DamageFormula.pre_defense(attack, bolt.splash_coefficient_bps) if i < 5 else 0
		assert_eq(host.actor_state(peers[i]).hp(), 10000 - damage)
	host.stop()


func test_spellbook_guides_two_independent_releases_with_same_target_fallback() -> void:
	for alone: bool in [false, true]:
		var host := _host()
		var hero := _hero(host, &"spellbook")
		var first := _foe(host, Vector2(200, 0))
		var second := first if alone else _foe(host, Vector2(0, 220))
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, first, &"w9_spellbook_normal")), &"")
		var events := _step(host, 22)
		var shots := _kind(events, SimEvent.PROJECTILE_RELEASED)
		assert_eq(shots.size(), 2)
		if shots.size() == 2:
			assert_eq([shots[0].tick, shots[1].tick], [10, 20])
			assert_true(shots[1].other_actor.equals(second))
			assert_eq(shots[1].trajectory.expiry_tick, 133)
		assert_eq(host.snapshot(true).guided_projectiles.size(), 2)
		events.append_array(_step(host, 60))
		assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 2)
		assert_eq(host.actor_state(first).hp(), 9880 if alone else 9940)
		assert_eq(host.actor_state(second).hp(), 9880 if alone else 9940)
		host.stop()


func test_sigil_places_without_contact_then_pulses_exactly_eight_times() -> void:
	var host := _host()
	var hero := _hero(host, &"spellbook")
	var target := _foe(host, Vector2(280, 0))
	for y: int in [10, 20, 30, 40, 60]:
		_foe(host, Vector2(280, y))
	var extra := _foe(host, Vector2(280, -60))
	var outside := _foe(host, Vector2(219, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_spellbook_active")), &"")
	var events := _step(host, 48)
	assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
	var start := _kind(events, SimEvent.ACTION_STARTED)[0]
	assert_eq(start.area_shape.center, Vector2(280, 0))
	assert_eq(start.area_impact_tick, 18)
	var hits := _kind(_step(host, 245), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 48)
	for index: int in hits.size():
		assert_eq(hits[index].tick, 48 + floori(index / 6.0) * 30)
		assert_eq(hits[index].applied_damage, 35)
	assert_eq(host.actor_state(target).hp(), 9720)
	assert_eq(host.actor_state(extra).hp(), 10000)
	assert_eq(host.actor_state(outside).hp(), 10000)
	host.stop()
	var invalid := V101W2BaseWeaponContent.active_action(&"spellbook", ValidationResult.new())
	invalid.area_zone_coefficient_bps = 0
	assert_false(invalid.validate().is_valid())


func test_spellbook_mana_flow_combines_before_floor_and_rebind_preserves_balance_and_clock() -> void:
	var paired := V101W2PlaytestPolicy.BoundLoadout.new()
	paired.class_id = &"wizard"
	paired.family = &"spellbook"
	assert_eq(paired.resource_rule().regen_x100, 440)
	paired.timed_regen_bps = 2000
	var book := paired.resource_rule()
	assert_eq(book.regen_x100, 520)
	assert_eq(book.gain_kill_x100, 1000)
	var state := ClassActionState.create(&"rank_1", [], book.resource_id, book.capacity_x100,
		0, book.regen_x100, book.regen_interval_ticks)
	for tick: int in 31:
		state.advance_tick(tick)
	assert_eq(state.amount(), 520)
	paired.family = &"wand"
	state.replace_regen(paired.resource_rule())
	assert_eq(state.amount(), 520)
	for tick: int in range(31, 61):
		state.advance_tick(tick)
	assert_eq(state.amount(), 1000)


func _cast_buff(host: SimulationHost, job: StringName, family: StringName, id: StringName,
		upgrade: StringName) -> ActorRef:
	var plain := ClassSkillCompiler.compile(job, id, 5, family).action
	assert_eq(plain.statuses[0].haste_effect, &"")
	var skill := ClassSkillCompiler.compile(job, id, 5, family, {String(upgrade): 1}).action
	var hero := _hero(host, family, 0, null, skill)
	var row := V101ClassCatalog.resource_row(job)
	row[&"initial_x100"] = skill.resource_cost
	row[&"regen_x100"] = 0
	var rule := ClassResourceRule.from_row(row)
	assert_true(host.register_class_actions(hero, &"rank_1", [id], rule.resource_id,
		rule.capacity_x100, skill.resource_cost, 0, rule.regen_interval_ticks, rule))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, hero, id)), &"")
	_step(host, 20)
	return hero


func test_apex_frenzy_only_forks_once_inside_the_cone_and_in_reach() -> void:
	var host := _host()
	var hero := _cast_buff(host, &"brawler", &"claws", &"brawler_feral_frenzy", &"brawler_apex_frenzy")
	var target := _foe(host, Vector2(24, 0))
	var other := _foe(host, Vector2(26, 9))
	var outside := _foe(host, Vector2(14, -13))
	var distant := _foe(host, Vector2(120, 0))
	var spare := _foe(host, Vector2(30, 8))
	assert_eq(host.submit_attack(AttackIntent.create(2, hero, target, &"w9_claws_normal")), &"")
	var hits := _kind(_step(host, 40), SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 6)
	if hits.size() == 6:
		for i: int in [0, 2, 4]:
			assert_true(hits[i + 1].frenzy_fork and hits[i + 1].mastery_secondary)
			assert_true(hits[i + 1].other_actor.equals(other))
			assert_eq(hits[i].applied_damage, hits[i + 1].applied_damage)
	for untouched: ActorRef in [outside, distant, spare]:
		assert_eq(host.actor_state(untouched).hp(), 10000)
	host.stop()


func test_endless_rampage_counts_kills_and_caps_the_original_window() -> void:
	var host := _host()
	var hero := _cast_buff(host, &"warrior", &"saber", &"warrior_rampage", &"warrior_endless_rampage")
	var original := int(host.actor_statuses(hero)[StatusDef.HASTE].expires_tick)
	for i: int in 5:
		var victim := _foe(host, Vector2(24, 0), &"grunt", 1)
		assert_eq(host.submit_attack(AttackIntent.create(i + 2, hero, victim, &"w9_saber_normal")), &"")
		var hits := _kind(_step(host, 60), SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), 1)
		if hits.size() == 1:
			assert_eq(hits[0].rampage_extensions, i + 1 if i < 4 else 0)
		assert_eq(host.actor_statuses(hero)[StatusDef.HASTE].expires_tick, original + mini(i + 1, 4) * 60)
	_step(host, original + 241 - 320)
	assert_true(host.actor_statuses(hero).has(StatusDef.HASTE))
	_step(host, 1)
	assert_false(host.actor_statuses(hero).has(StatusDef.HASTE))
	host.stop()


const STEP := &"assassin_shadowstep"
const MARK := &"assassin_mark_for_death"
const DANCE := &"assassin_blade_dance"


func _assassin(host: SimulationHost, first: StringName, other: StringName = &"", upgraded := false) -> ActorRef:
	var learned := {"assassin_death_mark": 1, "assassin_endless_dance": 1} if upgraded else {}
	var skill := ClassSkillCompiler.compile(&"assassin", first, 1, &"dagger", learned)
	var second := ClassSkillCompiler.compile(&"assassin", other, 1, &"dagger", learned) if other != &"" else null
	assert_true(skill.accepted, String(skill.reason))
	var actor := _hero(host, &"dagger", 0, null, skill.action, second.action if second != null else null)
	var ids: Array[StringName] = [first]
	if second != null:
		ids.append(other)
	assert_true(host.register_class_actions(actor, &"rank_1", ids, &"energy", 10000, 10000, 0, 30))
	return actor


func test_shadowstep_charges_one_normal_and_blocked_endpoint_costs_energy() -> void:
	for blocked: bool in [true, false]:
		var host := _host()
		var hero := _assassin(host, STEP)
		var target := _foe(host, Vector2(120, 0))
		if blocked:
			_foe(host, Vector2(96, 0))
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, STEP)), &"")
		var events := _step(host, 15)
		assert_eq(host.class_resource_amount(hero), 7000)
		assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
		var row := host.actor_snapshot(hero)
		assert_eq(row.charge_until, -1 if blocked else 128)
		assert_eq(row.actor.position, Vector2.ZERO if blocked else Vector2(96, 0))
		if not blocked:
			for expected: int in [140, 80]:
				assert_eq(host.submit_attack(AttackIntent.create(host.snapshot().tick, hero, target, &"w2_dagger_normal")), &"")
				var hits := _kind(_step(host, 25), SimEvent.ATTACK_HIT)
				assert_eq(hits.size(), 1)
				if not hits.is_empty():
					assert_eq(hits[0].applied_damage, expected)
		host.stop()


func test_status_only_mark_and_credited_kill_shorten_both_lanes_once() -> void:
	for upgraded: bool in [false, true]:
		var host := _host()
		var hero := _assassin(host, MARK, STEP, upgraded)
		var target := _foe(host, Vector2(120, 0), &"grunt", 40)
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, MARK)), &"")
		var events := _step(host, 17)
		assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
		assert_eq(host.actor_state(target).hp(), 40)
		assert_eq(host.actor_statuses(target)[StatusDef.ARMOR_BREAK].magnitude_bps, 2000)
		assert_eq(host.submit_attack(AttackIntent.create(2, hero, target, STEP)), &"")
		_step(host, 15)
		assert_eq(host.submit_attack(AttackIntent.create(host.snapshot().tick, hero, target, &"w2_dagger_normal")), &"")
		_step(host, 9)
		var slots := host.class_action_status(hero)
		assert_eq(slots[0].cooldown_remaining, 339 if upgraded else 679)
		assert_eq(slots[1].cooldown_remaining, 198 if upgraded else 396)
		host.stop()


func test_dance_visits_nearest_distinct_targets_and_ends_when_isolated() -> void:
	for count: int in [1, 3, 5]:
		var host := _host()
		var hero := _assassin(host, DANCE, &"", count == 5)
		var victims: Array[ActorRef] = []
		for i: int in count:
			victims.append(_foe(host, Vector2(60 + 60 * i, 0)))
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, victims[0], DANCE)), &"")
		var hits := _kind(_step(host, 72), SimEvent.ATTACK_HIT)
		assert_eq(hits.size(), count)
		for i: int in hits.size():
			assert_true(hits[i].other_actor.equals(victims[i]))
			assert_eq(hits[i].tick, 10 + 12 * i)
			assert_eq(hits[i].end_tick, 70 if count == 5 else 46)
			assert_eq(hits[i].applied_damage, 160)
		host.stop()


func test_blink_and_traversal_respect_the_player_leash() -> void:
	for id: StringName in [STEP, DANCE]:
		var host := _host()
		var hero := _assassin(host, id)
		host._find(hero).position = Vector2(220, 0)
		var victim := _foe(host, Vector2(270 if id == STEP else 310, 0))
		host._find(victim).facing = Vector2.LEFT
		assert_eq(host.submit_attack(AttackIntent.create(1, hero, victim, id)), &"")
		var events := _step(host, 50)
		assert_eq(host.actor_snapshot(hero).actor.position, Vector2(220, 0))
		assert_eq(host.actor_snapshot(hero).charge_until, -1)
		assert_eq(_kind(events, SimEvent.ATTACK_HIT).size(), 0)
		host.stop()


func test_tactics_melee_can_pursue_a_rift_beyond_the_patrol_disc() -> void:
	var host := _host()
	var hero := _hero(host, &"claws")
	var target := _foe(host, Vector2(120, 288), &"encounter_rift")
	var plan := AutoCastPhase.Tactics.new({"auto": true, "preference": "balanced", "custom_rules": []})
	var controller := WarriorController.create(hero, Vector2.ZERO, null, ValidationResult.new(), true)
	controller.tactics = plan
	host.add_source(controller)
	assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true, plan))
	_step(host, 300)
	assert_gt(plan.decision_tick, 0)
	assert_gt(host.actor_snapshot(hero).actor.position.length(), 220.0)
	assert_lt(host.actor_state(target).hp(), 10000)
	host.stop()


func test_each_family_lands_normal_and_weapon_active() -> void:
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		for active: bool in [false, true]:
			var host := _host()
			var hero := _hero(host, family)
			var target := _foe(host, Vector2(22, 0))
			var label := "%s %s" % [family, "active" if active else "normal"]
			assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(target), label)
			if active:
				assert_eq(host.request_equipped_weapon_active(hero), &"", label)
			else:
				var normal := V101W2BaseWeaponContent.normal_action(family, ValidationResult.new())
				assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, normal.action_id)), &"", label)
			_step(host, 80)
			assert_lt(host.actor_state(target).hp(), 10000, label)
			host.stop()


func test_saber_checks_each_targets_hp_on_contact() -> void:
	var host := _host()
	var hero := _hero(host, &"saber")
	var target := _foe(host, Vector2(22, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, hero, target, &"w9_saber_normal")), &"")
	_step(host, 34)
	assert_eq(host.actor_state(target).hp(), 10000 - 99)
	var fresh := _foe(host, Vector2(28, 2))
	host.acquire_target(hero, TargetPolicy.any())
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	_step(host, 36)
	assert_eq(host.actor_state(target).hp(), 10000 - 99 - 150)
	assert_eq(host.actor_state(fresh).hp(), 10000 - 165)
	host.stop()


func test_claws_heal_only_applied_damage_per_hit() -> void:
	for hp: int in [10000, 60]:
		var host := _host()
		var hero := _hero(host, &"claws")
		var target := _foe(host, Vector2(22, 0), &"grunt", hp)
		var state := host.actor_state(hero)
		var wound := DamageRequest.create_v101(target, hero, StatBlock.create(1, 40, 0),
			DamageRequest.PHYSICAL, StatRegistry.BPS)
		assert_gt(state.apply_damage(wound).applied, 4)
		var before := state.hp()
		host.acquire_target(hero, TargetPolicy.any())
		assert_eq(host.request_equipped_weapon_active(hero), &"")
		_step(host, 15)
		assert_eq(state.hp() - before, 4 if hp == 10000 else 1)
		host.stop()


func test_equipped_stat_passives_reach_live_rank_i_actor() -> void:
	var diag := ValidationResult.new()
	var policy := V101W2PlaytestPolicy.create_owner_kit(diag)
	var ledger := AttributeAllocation.new()
	assert_true(ledger.grant_levels(1, 30, AttributeAllocation.BASE))
	for id: StringName in AttributeAllocation.IDS:
		assert_true(ledger.allocate(id, 30))
	var bonuses := {
		&"sword": ["physical_atk", 5], &"wand": ["magic_atk", 5],
		&"slingshot": ["attack_speed", 500], &"knuckle_dusters": ["attack_speed", 500],
		&"rod": ["cast_speed", 500], &"bow": ["projectile_speed", 500],
		&"hammer": ["physical_def", 0], &"curved_sword": ["move_speed", 0],
		&"gloves": ["physical_atk", 0], &"dagger": ["physical_atk", 0],
	}
	for family: StringName in bonuses:
		var profession: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
		var kit := policy.compile_loadout(family, 30, ledger, [], [], [], diag, null, profession)
		assert_true(diag.is_valid(), diag.summary())
		var reference := StatCalculator.calculate_v101(policy.stat_profile(profession), 30, [], diag)
		var host := _host()
		var actor := host.register_actor(kit.player_spawn(HERO, 30, Vector2.ZERO), diag)
		assert_true(diag.is_valid(), diag.summary())
		var actual := host.actor_state(actor).final_stats()
		var key: String = bonuses[family][0]
		if family == &"hammer":
			assert_eq(actual.physical_def, floori(reference.physical_def * 1.08))
		elif family == &"curved_sword":
			assert_gt(actual.move_speed, reference.move_speed)
		else:
			assert_eq(actual.get(key) - reference.get(key), bonuses[family][1], String(family))
		if family == &"bow":
			assert_eq(actual.physical_atk, floori(reference.physical_atk * 1.03))
		if family == &"gloves":
			assert_eq(kit.primary.value_q(&"vit"), 30 * 10500)
			assert_eq(kit.primary.value_q(&"str"), 30 * 10300)
		if family in [&"dagger", &"curved_sword"]:
			assert_eq(kit.primary.value_q(&"agi"), 30 * 11000)
		host.stop()


func test_all_class_actions_with_all_legal_weapons() -> void:
	var count := 0
	# Full resource isolates weapon eligibility from Rage and Chi generation.
	for family: StringName in V101ItemTemplate.FAMILY_CLASSES:
		var profession: StringName = V101ItemTemplate.FAMILY_CLASSES[family]
		for node: SkillNodeDef in V101SkillCatalog.for_class(profession):
			if node.kind != SkillNodeDef.ACTIVE:
				continue
			var id := node.skill_id
			var compiled := ClassSkillCompiler.compile(profession, id, 1, family)
			assert_true(compiled.accepted, String(id))
			var host := _host()
			var hero := _hero(host, family, 0, null, compiled.action)
			_foe(host, Vector2(22, 0))
			_foe(host, Vector2(60, 0))
			host.acquire_target(hero, TargetPolicy.any())
			assert_true(host.register_class_actions(hero, &"rank_1", [id], compiled.action.resource_id, 10000, 10000, 0, 30))
			assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
			var starts := _kind(_step(host, 12), SimEvent.ACTION_STARTED)
			var started := starts.any(func(ev: SimEvent) -> bool: return ev.action_def_id == id)
			assert_true(started, "%s %s" % [family, id])
			if started:
				count += 1
			host.stop()
	assert_eq(count, 90)
