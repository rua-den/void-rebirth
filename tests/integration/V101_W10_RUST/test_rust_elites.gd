extends GutTest

const RUST := &"area_06"
const EARLIER := &"area_05"

var host: SimulationHost


func after_each() -> void:
	if host != null:
		host.stop()
		host = null


func _spawn(archetype_id: StringName = &"grunt", area_id: StringName = RUST) -> ActorSpawn:
	return EnemyArchetypeContent.spawn(area_id, archetype_id, Vector2.ZERO, 1)


func _request(archetype_id: StringName = &"grunt", area_id: StringName = RUST) -> SpawnRequest:
	var request := SpawnRequest.create(1, &"w5c0s0", archetype_id)
	request.area_id = area_id
	return request


func _start_host() -> ValidationResult:
	host = SimulationHost.new()
	var diagnostics := ValidationResult.new()
	assert_true(host.start(1, diagnostics, 1, &"char_1", true), diagnostics.summary())
	return diagnostics


func _register(spawn: ActorSpawn) -> ActorRef:
	var diagnostics := ValidationResult.new()
	var ref := host.register_actor(spawn, diagnostics)
	assert_not_null(ref, diagnostics.summary())
	return ref


func test_both_forced_variants_resolve_through_shared_stats_and_keep_warning_floors() -> void:
	var diagnostics := _start_host()
	var ordinary := _spawn(&"charger")
	var refs: Array[ActorRef] = [_register(ordinary)]
	var variants: Array[StringName] = [EliteAffixes.RUST_SKIRMISHER, EliteAffixes.FORGE_BREAKER]
	for variant: StringName in variants:
		var elites := ElitePromotion.new()
		elites.begin(11, 1)
		elites.chance_bps = StatRegistry.BPS
		elites.rust_mobile_affix_pool = [variant]
		var spawn := _spawn(&"charger")
		elites.promote(spawn, _request(&"charger").duplicate_request(), 0)
		assert_eq(spawn.elite_affix, variant)
		assert_ne(EliteAffixes.display_name(variant), "")
		assert_eq(spawn.action_definitions.size(), ordinary.action_definitions.size())
		for index: int in ordinary.action_definitions.size():
			assert_eq(spawn.action_definitions[index].windup_ticks, ordinary.action_definitions[index].windup_ticks)
		refs.append(_register(spawn))
	for ref: ActorRef in refs:
		assert_eq(host.queue_stat_change_v101(ref, 1,
			EnemyArchetypeContent.phase_rows(RUST, &"charger", 5, diagnostics)), &"")
	assert_eq(host.step().rejections.size(), 0)
	var base := host.actor_state(refs[0]).final_stats()
	var skirmisher := host.actor_state(refs[1]).final_stats()
	var breaker := host.actor_state(refs[2]).final_stats()
	assert_eq(skirmisher.max_hp, base.max_hp * 3)
	assert_eq(breaker.max_hp, base.max_hp * 3)
	assert_eq([skirmisher.physical_def, skirmisher.magic_def], [base.physical_def - 10, base.magic_def - 10])
	assert_eq([breaker.physical_def, breaker.magic_def], [base.physical_def, base.magic_def])
	assert_eq(skirmisher.move_speed, base.move_speed + roundi(base.move_speed * 0.35))
	assert_eq(breaker.move_speed, base.move_speed + roundi(base.move_speed * -0.25))
	assert_eq(skirmisher.physical_atk, floori(base.physical_atk * 1.3))
	assert_eq(breaker.physical_atk, floori(base.physical_atk * 1.5))
	assert_eq(host.actor_snapshot(refs[1]).attack_interval_ticks, ordinary.attack_interval_ticks)
	assert_eq(host.actor_snapshot(refs[2]).attack_interval_ticks, floori(ordinary.attack_interval_ticks * 1.2))


func test_forge_breaker_takes_full_slow_and_recovers_its_authored_move_speed() -> void:
	_start_host()
	var player_spawn := ActorSpawn.new()
	var stats := StatBlock.create(1000, 1, 0)
	stats.attack_speed = StatRegistry.BPS
	stats.cast_speed = StatRegistry.BPS
	stats.projectile_speed = StatRegistry.BPS
	player_spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	player_spawn.definition_id = &"rig"
	player_spawn.character_id = &"char_1"
	player_spawn.team = Combatant.Team.PLAYER
	var action := ActionDef.new()
	action.action_id = &"slow_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 100.0
	action.statuses = [StatusDef.create(StatusDef.SLOW, 3000, 3)]
	player_spawn.action_definitions = [action]
	player_spawn.normal_action_id = action.action_id
	var player := _register(player_spawn)
	var breaker := _spawn(&"charger")
	breaker.position = Vector2(30, 0)
	ElitePromotion.apply(breaker, EliteAffixes.FORGE_BREAKER)
	var foe := _register(breaker)
	var speed := host.actor_state(foe).final_stats().move_speed
	assert_eq(host.submit_attack(AttackIntent.create(1, player, foe)), &"")
	host.step()
	for index: int in 4:
		var before := host.actor_snapshot(foe).actor.position
		assert_eq(host.submit_move(MoveIntent.toward_point(index + 1, foe, Vector2(130, 0), 0.0)), &"")
		host.step()
		var after := host.actor_snapshot(foe).actor.position
		var expected := speed / 60.0 * (0.7 if index < 3 else 1.0)
		assert_almost_eq(before.distance_to(after), expected, 0.001)


func test_default_rust_promotion_replays_natural_seed_without_moving_the_stream() -> void:
	var rust := ElitePromotion.new()
	var earlier := ElitePromotion.new()
	rust.begin(11, 1)
	earlier.begin(11, 1)
	var seen := {}
	var pools_agree := true
	var streams_agree := true
	for index: int in 1600:
		var cap := EliteAffixes.MAX_ALIVE if index % 3 == 0 else 0
		var rust_spawn := _spawn()
		var earlier_spawn := _spawn(&"grunt", EARLIER)
		rust.promote(rust_spawn, _request(), cap)
		earlier.promote(earlier_spawn, _request(&"grunt", EARLIER), cap)
		var earlier_index := EliteAffixes.AFFIX_IDS.find(earlier_spawn.elite_affix)
		var expected := &"" if earlier_index < 0 else EliteAffixes.RUST_MOBILE_AFFIX_IDS[earlier_index]
		pools_agree = pools_agree and rust_spawn.elite_affix == expected
		streams_agree = streams_agree and rust.stream_state() == earlier.stream_state()
		seen[rust_spawn.elite_affix] = true
	assert_true(pools_agree, "The cap and chance use the same decisions with only the Rust mobile affix slots changed.")
	assert_true(streams_agree, "Earlier areas and Rust advance the elite stream by the same amount.")
	assert_has(seen, EliteAffixes.RUST_SKIRMISHER)
	assert_has(seen, EliteAffixes.FORGE_BREAKER)


func test_stationary_rust_turrets_and_scripted_exclusions_keep_their_ordinary_rules() -> void:
	var elites := ElitePromotion.new()
	elites.begin(11, 1)
	elites.chance_bps = StatRegistry.BPS
	elites.affix_pool = [EliteAffixes.ARMORED]
	elites.rust_mobile_affix_pool = [EliteAffixes.FORGE_BREAKER]
	var stationary := _spawn(&"turret")
	elites.promote(stationary, _request(&"turret"), 0)
	assert_eq(stationary.elite_affix, EliteAffixes.ARMORED)
	var state := elites.stream_state()
	var request := _request(&"charger")
	request.rewardless = true
	var charger := _spawn(&"charger")
	elites.promote(charger, request, 0)
	var boss := AreaBossContent.spawn(&"gearwright", Vector2.ZERO, 1)
	elites.promote(boss, _request(&"gearwright"), 0)
	assert_eq([charger.elite_affix, boss.elite_affix], [&"", &""])
	assert_eq(elites.stream_state(), state)
