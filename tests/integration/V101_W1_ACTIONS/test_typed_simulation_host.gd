extends GutTest
## Actual existing host, with typed attempt explicitly selected by composition.
## This does not exercise MvpGame's normal launch or production catalog.

func _def(projectile: bool) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"fixture_wand_normal" if projectile else &"fixture_sword_normal"
	def.origin_family_id = &"wand" if projectile else &"sword"
	def.cooldown_group = def.action_id
	def.range_units = 90.0 if projectile else 30.0
	def.windup_ticks = 12
	def.recovery_ticks = 18
	def.cooldown_ticks = 30
	def.cancel_windows = [Vector2i(5, 6), Vector2i(15, 16)]
	def.cancel_successors = [ActionDef.NO_SUCCESSOR]
	if projectile:
		def.delivery_kind = ActionDef.PROJECTILE
		def.damage_channel = DamageRequest.MAGIC
		def.speed_channel = StatRegistry.CAST_SPEED
		def.projectile_speed_units_s = 300.0
		def.projectile_hit_radius = 8.0
		def.projectile_expiry_ticks = 60
	return def



func _spawn(host: SimulationHost, team: Combatant.Team, pos: Vector2,
		projectile: bool = false, hp: int = 300) -> ActorRef:
	var base := StatBlock.create(hp, 132, 32)
	base.magic_atk = 100
	base.magic_def = 15
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 120.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = pos
	var normal := _def(projectile)
	var third := normal.duplicate_def()
	third.action_id = &"fixture_third_variant"
	third.windup_ticks = 3
	third.coefficient_bps = 15000
	spawn.action_definitions = [normal, third]
	spawn.normal_action_id = normal.action_id
	var diag := ValidationResult.new()
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 9, &"char_1", true))
	return host


func _advance(host: SimulationHost, end_exclusive: int) -> void:
	while host.tick() < end_exclusive:
		host.step()


func test_sword_and_data_only_action_use_one_host_and_hp_authority() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0))
	_advance(host, 100)
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b, &"not_bound")), IntentRejection.INVALID_PAYLOAD)
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b)), &"")
	assert_eq(host.step().events[0].type, SimEvent.ACTION_STARTED)
	_advance(host, 112)
	assert_eq(host.actor_state(b).hp(), 300)
	var result := host.step()
	assert_eq(result.events.size(), 1)
	assert_eq(result.events[0].type, SimEvent.ATTACK_HIT)
	assert_eq(result.events[0].tick, 112)
	assert_eq(result.events[0].applied_damage, 100)
	assert_eq(host.actor_state(b).hp(), 200)
	assert_eq(host.submit_attack(AttackIntent.create(2, a, b, &"fixture_third_variant")), &"")
	_advance(host, 134)
	assert_eq(host.actor_state(b).hp(), 34)
	host.stop()


func test_wand_flight_survives_caster_removal_and_retry_drops_attempt() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0))
	_advance(host, 100)
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b)), &"")
	_advance(host, 112)
	assert_eq(host.step().events[0].type, SimEvent.PROJECTILE_RELEASED)
	assert_true(host.remove_actor(a))
	_advance(host, 130)
	assert_eq(host.actor_state(b).hp(), 300)
	var impact := host.step()
	assert_eq(impact.events[0].tick, 130)
	assert_eq(impact.events[0].applied_damage, 85)
	assert_eq(host.actor_state(b).hp(), 215)
	assert_true(host.start(2, ValidationResult.new(), 10, &"char_1", true))
	assert_eq(host.submit_attack(AttackIntent.create(2, a, b)), IntentRejection.GENERATION_MISMATCH)
	assert_eq(host.step().events.size(), 0)
	host.stop()


func test_start_uses_pre_movement_and_release_uses_post_movement_positions() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0))
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b)), &"")
	_advance(host, 12)
	assert_eq(host.submit_move(MoveIntent.toward_point(1, b, Vector2(100, 0), 0.0)), &"")
	var result := host.step()
	assert_eq(host.actor_state(b).hp(), 300)
	assert_eq(result.events.size(), 1)
	assert_eq(result.events[0].type, SimEvent.ACTION_MISSED)
	assert_eq(result.events[0].miss_reason, IntentRejection.OUT_OF_REACH)
	host.stop()


func test_same_tick_mutual_kills_are_resolved_once_in_host() -> void:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, false, 100)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), false, 100)
	assert_eq(host.submit_attack(AttackIntent.create(1, b, a)), &"")
	assert_eq(host.submit_attack(AttackIntent.create(1, a, b)), &"")
	_advance(host, 12)
	var result := host.step()
	assert_eq(result.events.size(), 4)
	assert_eq(result.events[0].type, SimEvent.ATTACK_HIT)
	assert_eq(result.events[1].type, SimEvent.ATTACK_HIT)
	assert_eq(result.events[2].type, SimEvent.ACTOR_DIED)
	assert_eq(result.events[3].type, SimEvent.ACTOR_DIED)
	assert_eq(host.step().events.size(), 0)
	host.stop()


func _trace(fps: int, scale: int) -> Array[String]:
	var host := _host()
	var a := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true)
	var b := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0))
	var lines: Array[String] = []
	host.stepped.connect(func(result: StepResult) -> void:
		for event: SimEvent in result.events:
			lines.append("%d/%s/%d/%d/%d" % [event.tick, event.type, event.action_sequence, event.amount, event.applied_damage])
		if result.tick == 99:
			host.submit_attack(AttackIntent.create(1, a, b)))
	var clock := SimulationClockAdapter.new()
	clock.bind_host(host)
	clock.set_time_scale(scale)
	for frame: int in 1000:
		if host.tick() >= 160:
			break
		clock.advance_frame(1.0 / float(fps))
	assert_true(host.tick() >= 160)
	assert_eq(host.actor_state(b).hp(), 215)
	clock.free()
	host.stop()
	return lines


func test_seedless_fixed_fixture_trace_equal_across_frame_rates_and_driver_scales() -> void:
	var baseline := _trace(60, 1)
	assert_eq(baseline.size(), 3)
	for fps: int in [30, 60, 120]:
		for scale: int in [1, 2, 4]:
			assert_eq(_trace(fps, scale), baseline, "%d FPS / %dx" % [fps, scale])
