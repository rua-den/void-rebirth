extends GutTest
## P1-WP08: elite numbers and affixes are shared stat rows and action data, kept across the
## wave-scaling stat replacement.

const WAVE := 5


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag, 1, &"char_1", true), diag.summary())
	return host


func _register(host: SimulationHost, spawn: ActorSpawn) -> ActorRef:
	var diag := ValidationResult.new()
	var ref := host.register_actor(spawn, diag)
	assert_not_null(ref, diag.summary())
	return ref


## Registers one elite and applies the director's wave rows; returns [plain, elite] stats.
func _pair(area_id: StringName, archetype: StringName, affix: StringName) -> Array:
	var host := _host()
	var plain := _register(host, EnemyArchetypeContent.spawn(area_id, archetype, Vector2.ZERO, 1))
	var spawn := EnemyArchetypeContent.spawn(area_id, archetype, Vector2.ZERO, 1)
	ElitePromotion.apply(spawn, affix)
	var elite := _register(host, spawn)
	var diag := ValidationResult.new()
	var spawned: Array = [host.actor_state(plain).final_stats(), host.actor_state(elite).final_stats()]
	for ref: ActorRef in [plain, elite]:
		assert_eq(host.queue_stat_change_v101(ref, 1,
			EnemyArchetypeContent.phase_rows(area_id, archetype, WAVE, diag)), &"")
	assert_eq(host.step().rejections.size(), 0)
	assert_eq(host.actor_snapshot(elite).elite_affix, affix)
	assert_eq(host.actor_snapshot(plain).elite_affix, &"")
	var state := host.actor_state(elite)
	assert_eq(state.hp(), state.max_hp(), "A full elite stays full through wave scaling.")
	return [spawned, [host.actor_state(plain).final_stats(), state.final_stats()],
		host.actor_snapshot(elite), spawn]


func _check_base(plain: StatBlock, elite: StatBlock) -> void:
	assert_eq(elite.max_hp, plain.max_hp * 3)
	assert_eq(elite.physical_atk, plain.physical_atk * 13000 / 10000)
	assert_eq(elite.magic_atk, plain.magic_atk * 13000 / 10000)


func test_every_eligible_archetype_gets_triple_hp_and_attack_after_area_and_wave_scaling() -> void:
	for area_id: StringName in EnemyArchetypeContent.AREA_IDS:
		for archetype: StringName in AreaCatalog.shared().find(area_id).roster:
			for affix: StringName in EliteAffixes.AFFIX_IDS:
				var result := _pair(area_id, archetype, affix)
				for stats: Array in [result[0], result[1]]:
					_check_base(stats[0], stats[1])


func test_hasted_moves_40_percent_faster_and_attacks_on_70_percent_of_the_ticks() -> void:
	for archetype: StringName in [&"grunt", &"swarmer", &"brute", &"spitter", &"shieldbearer"]:
		var row := EnemyArchetypeContent.base_row(archetype)
		var result := _pair(&"area_03", archetype, EliteAffixes.HASTED)
		var snapshot: CombatantSnapshot = result[2]
		var spawn: ActorSpawn = result[3]
		var ticks := int(row["interval_ticks"]) * 7 / 10
		assert_almost_eq(snapshot.actor.move_speed_units_per_second, float(row["move_speed"]) * 1.4, 0.5)
		assert_eq(snapshot.attack_interval_ticks, ticks)
		var action: ActionDef = spawn.action_definitions[0]
		assert_eq(action.cooldown_ticks, ticks)
		assert_eq(action.windup_ticks, int(row["windup_ticks"]), "The telegraph is not shortened.")
		assert_eq(action.windup_ticks + action.recovery_ticks, ticks)
		assert_true(action.validate().is_valid(), action.validate().summary())
		assert_eq(result[1][1].physical_def, result[1][0].physical_def)


func test_armored_adds_eight_plus_the_area_def_to_both_channels() -> void:
	for area_id: StringName in EnemyArchetypeContent.AREA_IDS:
		var bonus := 8 + AreaCatalog.shared().find(area_id).def_add
		var result := _pair(area_id, &"brute", EliteAffixes.ARMORED)
		var stats: Array = result[1]
		assert_eq(stats[1].physical_def, stats[0].physical_def + bonus)
		assert_eq(stats[1].magic_def, stats[0].magic_def + bonus)
		assert_eq(result[2].attack_interval_ticks, int(EnemyArchetypeContent.base_row(&"brute")["interval_ticks"]))


func test_the_draw_is_uniform_over_all_four_affixes() -> void:
	assert_eq(EliteAffixes.AFFIX_IDS, [EliteAffixes.HASTED, EliteAffixes.ARMORED,
		EliteAffixes.VAMPIRIC, EliteAffixes.VOLATILE] as Array[StringName])
	var elites := ElitePromotion.new()
	elites.begin(7, 1)
	elites.chance_bps = StatRegistry.BPS
	var tally := {}
	for index: int in 4000:
		var affix := elites.draw(0)
		tally[affix] = tally.get(affix, 0) + 1
	assert_eq(tally.size(), 4)
	for affix: StringName in EliteAffixes.AFFIX_IDS:
		assert_between(tally.get(affix, 0), 880, 1120, String(affix))


func test_only_the_owning_affix_carries_lifesteal_or_a_death_impact() -> void:
	for affix: StringName in EliteAffixes.AFFIX_IDS:
		var spawn := EnemyArchetypeContent.spawn(&"area_02", &"spitter", Vector2.ZERO, 1)
		ElitePromotion.apply(spawn, affix)
		assert_eq(spawn.lifesteal_bps, 3000 if affix == EliteAffixes.VAMPIRIC else 0, String(affix))
		assert_eq(spawn.death_action != null, affix == EliteAffixes.VOLATILE, String(affix))
		if spawn.death_action != null:
			var action := spawn.death_action
			assert_true(action.validate().is_valid(), action.validate().summary())
			assert_eq([action.windup_ticks, action.coefficient_bps, action.area_shape.radius],
				[45, 15000, 60.0])
			assert_eq(action.damage_channel, spawn.action_definitions[0].damage_channel)
	var plain := EnemyArchetypeContent.spawn(&"area_02", &"spitter", Vector2.ZERO, 1)
	assert_eq([plain.lifesteal_bps, plain.death_action], [0, null])


func test_players_cannot_carry_persistent_rows() -> void:
	var host := _host()
	var spawn := EnemyArchetypeContent.spawn(&"area_02", &"grunt", Vector2.ZERO, 1)
	ElitePromotion.apply(spawn, EliteAffixes.ARMORED)
	spawn.team = Combatant.Team.PLAYER
	var diag := ValidationResult.new()
	assert_null(host.register_actor(spawn, diag))
	assert_false(diag.is_valid())


func test_elite_reward_table_is_a_certain_bronze_or_silver_drop() -> void:
	var group := V101W2EquipmentRewards.ELITE
	assert_eq(V101W2EquipmentRewards.drop_chance_bps(group), StatRegistry.BPS)
	var tally := {}
	for ticket: int in range(1, 61):
		var quality := V101W2EquipmentRewards.quality_for_ticket(group, ticket)
		tally[quality] = tally.get(quality, 0) + 1
	assert_eq(tally, {&"bronze": 30, &"silver": 30})
	assert_eq(V101W2EquipmentRewards.quality_for_ticket(group, 61), &"")
