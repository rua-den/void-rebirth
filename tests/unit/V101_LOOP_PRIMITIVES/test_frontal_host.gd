extends GutTest
## R02 proof: these assertions use SimulationHost -> ActionDelivery -> ActorCombatState.
## They deliberately do not duplicate the damage formula in the test oracle.

func _action(channel: StringName, projectile := false) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = &"host_front_" + String(channel) + ("_projectile" if projectile else "")
	def.origin_family_id = &"sword"
	def.cooldown_group = def.action_id
	def.range_units = 120.0
	def.windup_ticks = 1
	def.recovery_ticks = 2
	def.cooldown_ticks = 4
	def.damage_channel = channel
	if projectile:
		def.delivery_kind = ActionDef.PROJECTILE
		def.projectile_speed_units_s = 300.0
		def.projectile_collision = ActionDef.FIXED_ENDPOINT
		def.projectile_hit_radius = 5.0
		def.projectile_expiry_ticks = 30
	return def

func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 1, &"host_front", true))
	return host

func _spawn(host: SimulationHost, team: Combatant.Team, position: Vector2, channel: StringName,
		front_bps := 6000, projectile := false) -> ActorRef:
	var stats := StatBlock.create(1000, 132, 32)
	stats.magic_atk = 100
	stats.magic_def = 15
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	stats.move_speed = 120.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"host_front", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"host_front"
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = [_action(channel, projectile)]
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	spawn.frontal_reduction_bps = front_bps
	spawn.frontal_arc_degrees = 120.0
	var diag := ValidationResult.new()
	var ref := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return ref

func _hit(host: SimulationHost, source: ActorRef, victim: ActorRef) -> int:
	assert_eq(host.submit_attack(AttackIntent.create(1, source, victim)), &"")
	var result := host.step()
	for i: int in 20:
		result = host.step()
		for event: SimEvent in result.events:
			if event.type == SimEvent.ATTACK_HIT:
				return event.applied_damage
			if event.type == SimEvent.ACTION_MISSED:
				return -1
	return -1

func test_host_physical_front_and_rear_use_defense_then_reduction() -> void:
	var host := _host()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2(60, 0), DamageRequest.PHYSICAL)
	var front := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), DamageRequest.PHYSICAL)
	assert_eq(_hit(host, source, front), 40)
	host.stop()

	host = _host()
	source = _spawn(host, Combatant.Team.PLAYER, Vector2(0, 0), DamageRequest.PHYSICAL)
	var rear := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), DamageRequest.PHYSICAL)
	assert_eq(_hit(host, source, rear), 100)
	host.stop()

func test_host_magic_front_and_exact_sixty_degree_edges_are_inclusive() -> void:
	for y: float in [sqrt(3.0) * 30.0, -sqrt(3.0) * 30.0]:
		var host := _host()
		var source := _spawn(host, Combatant.Team.PLAYER, Vector2(30, y), DamageRequest.MAGIC)
		var victim := _spawn(host, Combatant.Team.ENEMY, Vector2.ZERO, DamageRequest.MAGIC)
		assert_eq(_hit(host, source, victim), 34)
		host.stop()

func test_host_projectile_keeps_actual_heading_after_source_retirement() -> void:
	var host := _host()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, DamageRequest.MAGIC, 6000, true)
	var victim := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0), DamageRequest.MAGIC, 6000, true)
	# Turn the victim left through the host's accepted movement phase. The shot
	# then approaches from the victim's front even after the shooter is removed.
	assert_eq(host.submit_move(MoveIntent.toward_point(1, victim, Vector2(89, 0), 0.0)), &"")
	host.step()
	assert_eq(host.submit_attack(AttackIntent.create(1, source, victim)), &"")
	host.step()
	for i: int in 3:
		host.step()
	assert_true(host.remove_actor(source))
	var hit := -1
	for i: int in 40:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ATTACK_HIT:
				hit = event.applied_damage
	assert_eq(hit, 34)
	host.stop()

func test_host_executes_hold_range_move_intents_with_leash() -> void:
	var host := _host()
	var actor := _spawn(host, Combatant.Team.ENEMY, Vector2(10, 0), DamageRequest.PHYSICAL, 0)
	var target := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, DamageRequest.PHYSICAL, 0)
	var intent := HoldRange.plan(1, actor, Vector2(10, 0), target, Vector2.ZERO,
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 180.0, 120.0)
	assert_not_null(intent)
	assert_eq(host.submit_move(intent), &"")
	host.step()
	var moved := host.snapshot().find(actor).actor.position
	assert_gt(moved.x, 10.0)
	assert_almost_eq(moved.x, 12.0, 0.001)
	# Let the same host execute the forward hold until the preferred band, then
	# move the actor beyond it and ask the primitive for a bounded retreat.
	for sequence: int in range(2, 76):
		var forward := HoldRange.plan(sequence, actor, host.snapshot().find(actor).actor.position,
			target, Vector2.ZERO, 160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 180.0, 120.0)
		if forward == null:
			break
		assert_eq(host.submit_move(forward), &"")
		host.step()
	for sequence: int in range(76, 106):
		assert_eq(host.submit_move(MoveIntent.toward_point(sequence, actor, Vector2(300, 0), 0.0)), &"")
		host.step()
	var far := host.snapshot().find(actor).actor.position
	var back := HoldRange.plan(106, actor, far, target, Vector2.ZERO,
		160.0, 200.0, Vector2(600, 330), Vector2.ZERO, 180.0, 120.0)
	assert_not_null(back)
	assert_eq(host.submit_move(back), &"")
	host.step()
	assert_lt(host.snapshot().find(actor).actor.position.x, far.x)
	host.stop()

func test_tiny_first_contact_and_guided_segments_keep_detached_heading() -> void:
	var stats := StatBlock.create(100, 100, 0)
	stats.projectile_speed = 10000
	var source := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	for guided: bool in [false, true]:
		var def := _action(DamageRequest.MAGIC, true)
		def.projectile_speed_units_s = 0.03
		def.projectile_collision = ActionDef.SWEPT_SELECTED_TARGET if guided else ActionDef.FIRST_ELIGIBLE_CONTACT
		def.projectile_travel_limit_units = 1.0 if not guided else 0.0
		if guided:
			def.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
		var release := ActionInstance.pending(source, target, def)
		release.source_stats = stats
		release.release_origin = Vector2(1, 0)
		release.release_target = Vector2.ZERO
		release.release_tick = 0
		var flight := ActionFlight.create(release, Combatant.Team.PLAYER)
		if guided:
			flight.step_selected_target(1, Vector2.ZERO)
		var heading := flight.travel_direction_at(1)
		assert_gt(heading.length(), 0.99)
		assert_lt(heading.x, -0.99)
