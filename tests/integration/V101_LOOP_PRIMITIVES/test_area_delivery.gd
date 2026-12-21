extends GutTest
## P1-WP03b: real host delivery of frozen N1 telegraphs and N6 zones.

func _area_def(with_zone: bool = false) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_area"
	def.origin_family_id = &"fixture"
	def.cooldown_group = &"fixture_area"
	def.delivery_kind = ActionDef.INSTANT
	def.range_units = 100.0
	def.windup_ticks = 30
	def.recovery_ticks = 1
	def.coefficient_bps = 10000
	def.area_shape = ImpactShape.circle(Vector2.ZERO, 20.0)
	def.area_max_targets = 2
	if with_zone:
		def.area_zone_duration_ticks = 180
		def.area_zone_pulse_interval_ticks = 30
		def.area_zone_coefficient_bps = 1500
	return def

func _spawn(host: SimulationHost, team: Combatant.Team, position: Vector2, def: ActionDef, hp: int = 300, attack_speed: int = 10000) -> ActorRef:
	var base := StatBlock.create(hp, 100, 0)
	base.attack_speed = attack_speed
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 100.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = [def]
	spawn.normal_action_id = def.action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor

func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 1, &"fixture", true))
	return host

func _advance(host: SimulationHost, target_tick: int) -> void:
	while host.tick() < target_tick:
		host.step()

func test_area_warning_is_frozen_and_damage_uses_shared_delivery_batch() -> void:
	var host := _host()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, _area_def())
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), _area_def(), 300)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	var started := host.step().events[0]
	assert_eq(started.type, SimEvent.ACTION_STARTED)
	assert_eq(started.area_warning_tick, 0)
	assert_eq(started.area_impact_tick, 30)
	assert_eq(started.area_shape.center, Vector2(30, 0), "target center is frozen at accepted start")
	started.area_shape.radius = 1.0
	_advance(host, 30)
	var result := host.step()
	assert_eq(result.events.size(), 1)
	assert_eq(result.events[0].type, SimEvent.ATTACK_HIT)
	assert_eq(result.events[0].tick, 30)
	assert_eq(result.events[0].applied_damage, 100)
	assert_eq(host.actor_state(target).hp(), 200)
	host.stop()

func test_area_caps_order_and_excludes_friendly_with_duplicate_actor_registration() -> void:
	var host := _host()
	var cap_def := _area_def()
	cap_def.area_center_source = true
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, cap_def)
	var near := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), cap_def, 300)
	var tie := _spawn(host, Combatant.Team.ENEMY, Vector2(-10, 0), cap_def, 300)
	var far := _spawn(host, Combatant.Team.ENEMY, Vector2(15, 0), cap_def, 300)
	var friendly := _spawn(host, Combatant.Team.PLAYER, Vector2(5, 0), cap_def, 300)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, near)), &"")
	host.step()
	_advance(host, 30)
	var result := host.step()
	var hits := result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 2)
	assert_eq(hits[0].other_actor.actor_id, near.actor_id)
	assert_eq(hits[1].other_actor.actor_id, tie.actor_id)
	var projected := CombatVisualProjection.resolved_events(result, CombatVisualProjection.actor_positions(host.snapshot()))
	var projected_hits := projected.filter(func(row: Dictionary) -> bool: return row.get("type") == SimEvent.ATTACK_HIT)
	assert_eq(projected_hits[0]["target_position"], host.snapshot().find(near).actor.position)
	assert_eq(projected_hits[1]["target_position"], host.snapshot().find(tie).actor.position)
	assert_eq(host.actor_state(far).hp(), 300)
	assert_eq(host.actor_state(friendly).hp(), 300)
	host.stop()

func test_zone_has_six_pulses_and_no_replay_after_attempt_reset() -> void:
	var host := _host()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, _area_def(true))
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), _area_def(true), 1000)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	host.step()
	var pulse_ticks: Array[int] = []
	for tick in 1 + 30 * 8:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.area_pulse_index > 0:
				pulse_ticks.append(event.tick)
	assert_eq(pulse_ticks, [60, 90, 120, 150, 180, 210])
	assert_eq(host.actor_state(target).hp(), 810, "first hit plus six zone pulses use one HP authority")
	host.stop()

func test_zone_pulses_survive_source_removal_and_keep_captured_team() -> void:
	var host := _host()
	var def := _area_def(true)
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, def)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), def, 1000)
	var friendly := _spawn(host, Combatant.Team.PLAYER, Vector2(10, 2), def, 1000)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	host.step()
	_advance(host, 30)
	assert_true(host.step().events.any(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT))
	assert_true(host.remove_actor(source))
	var pulse_ticks: Array[int] = []
	for tick in 1 + 30 * 8:
		var result := host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT and event.area_pulse_index > 0:
				pulse_ticks.append(event.tick)
	assert_eq(pulse_ticks, [60, 90, 120, 150, 180, 210])
	assert_eq(host.actor_state(target).hp(), 810)
	assert_eq(host.actor_state(friendly).hp(), 1000, "captured player team never damages friendly targets")
	host.stop()

func test_area_canceled_windup_suppresses_launch_and_data_only_shape_variant_hits() -> void:
	var host := _host()
	var canceled_def := _area_def()
	canceled_def.cancel_windows = [Vector2i(1, 2)]
	canceled_def.cancel_successors = [ActionDef.NO_SUCCESSOR]
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, canceled_def)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), canceled_def)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	host.step()
	assert_eq(host.cancel_action(source), &"")
	for _tick in 40:
		assert_true(host.step().events.all(func(event: SimEvent) -> bool: return event.type != SimEvent.ATTACK_HIT))
	assert_eq(host.actor_state(target).hp(), 300)
	host.stop()
	var variant_host := _host()
	var variant := _area_def()
	variant.area_shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 40.0, 90.0)
	variant.area_center_source = true
	var caster := _spawn(variant_host, Combatant.Team.PLAYER, Vector2.ZERO, variant)
	var victim := _spawn(variant_host, Combatant.Team.ENEMY, Vector2(30, 0), variant)
	assert_eq(variant_host.submit_attack(AttackIntent.create(1, caster, victim)), &"")
	variant_host.step()
	_advance(variant_host, 30)
	var result := variant_host.step()
	assert_true(result.events.any(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT))
	assert_lt(variant_host.actor_state(victim).hp(), 300)
	variant_host.stop()

func test_area_dodge_and_new_entry_use_frozen_geometry_and_same_tick_batch() -> void:
	var host := _host()
	var def := _area_def()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, def)
	var dodger := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), def)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, dodger)), &"")
	host.step()
	for tick in 29:
		assert_eq(host.submit_move(MoveIntent.toward_point(tick + 1, dodger, Vector2(80, 0), 0.0)), &"")
		host.step()
	var entrant := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), def)
	var result := host.step()
	var hits := result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].other_actor.actor_id, entrant.actor_id)
	assert_eq(host.actor_state(dodger).hp(), 300)
	host.stop()

func test_area_warning_minimum_is_speed_scaled_and_does_not_debit_on_rejection() -> void:
	for windup: int in [29, 30]:
		var host := _host()
		var def := _area_def()
		def.windup_ticks = windup
		def.cooldown_ticks = 60
		var source := _spawn(host, Combatant.Team.ENEMY, Vector2.ZERO, def)
		var target := _spawn(host, Combatant.Team.PLAYER, Vector2(30, 0), def)
		assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
		var started := host.step()
		assert_eq(started.events.size(), 1 if windup == 30 else 0)
		assert_eq(host._scheduler.cooldown_ready_tick(source, def.cooldown_group), 0 if windup == 29 else 60)
		host.stop()
	var fast_host := _host()
	var fast_def := _area_def()
	fast_def.cooldown_ticks = 60
	var fast_source := _spawn(fast_host, Combatant.Team.ENEMY, Vector2.ZERO, fast_def, 300, 20000)
	var fast_target := _spawn(fast_host, Combatant.Team.PLAYER, Vector2(30, 0), fast_def)
	assert_eq(fast_host.submit_attack(AttackIntent.create(1, fast_source, fast_target)), &"")
	assert_eq(fast_host.step().events.size(), 0)
	assert_eq(fast_host._scheduler.cooldown_ready_tick(fast_source, fast_def.cooldown_group), 0)
	fast_host.stop()

func test_boss_warning_boundary_and_pending_zone_reset() -> void:
	for windup: int in [44, 45]:
		var host := _host()
		var def := _area_def()
		def.windup_ticks = windup
		def.area_boss = true
		var source := _spawn(host, Combatant.Team.ENEMY, Vector2.ZERO, def)
		var target := _spawn(host, Combatant.Team.PLAYER, Vector2(30, 0), def)
		assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
		assert_eq(host.step().events.size(), 1 if windup == 45 else 0)
		host.stop()
	var host := _host()
	var def := _area_def(true)
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, def)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), def, 1000)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	host.step()
	_advance(host, 31)
	host.stop()
	assert_true(host.start(2, ValidationResult.new(), 2, &"fixture", true))
	var fresh_source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, def)
	var fresh_target := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), def, 1000)
	_advance(host, 241)
	assert_eq(host.actor_state(fresh_target).hp(), 1000)
	host.stop()

func test_two_same_tick_lethal_area_casts_share_one_damage_batch() -> void:
	var host := _host()
	var def := _area_def()
	var first := _spawn(host, Combatant.Team.PLAYER, Vector2(-10, 0), def)
	var second := _spawn(host, Combatant.Team.PLAYER, Vector2(10, 0), def)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2.ZERO, def, 100)
	assert_eq(host.submit_attack(AttackIntent.create(1, first, target)), &"")
	assert_eq(host.submit_attack(AttackIntent.create(1, second, target)), &"")
	host.step()
	_advance(host, 30)
	var result := host.step()
	assert_eq(result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT).size(), 2)
	assert_eq(result.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTOR_DIED).size(), 1)
	host.stop()
	assert_true(host.start(2, ValidationResult.new(), 2, &"fixture", true))
	assert_eq(host.step().events.size(), 0, "old zones do not cross a host restart")
	host.stop()
