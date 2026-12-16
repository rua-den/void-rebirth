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
		projectile: bool = false, hp: int = 300, radius: float = 0.0) -> ActorRef:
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
	spawn.radius = radius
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

## PR2-F05. The exact review scenario: a far target with radius 10 must not
## become sticky; the closer target receives the same four hits as radius zero.
func test_f05_mage_retargets_unreachable_far_enemy_with_nonzero_radius() -> void:
	for radius: float in [0.0, 10.0]:
		var host := _host()
		var player := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true, 1000)
		var far := _spawn(host, Combatant.Team.ENEMY, Vector2(95, 0), false, 1000, radius)
		host.add_source(MageController.create(player, Vector2.ZERO))
		host.step()
		var near := _spawn(host, Combatant.Team.ENEMY, Vector2(60, 0), false, 1000, 10.0)
		var hits := 0
		var rejected := 0
		for i: int in 120:
			var result := host.step()
			for event: SimEvent in result.events:
				if event.type == SimEvent.ATTACK_HIT and event.other_actor.equals(near):
					hits += 1
			for rejection: IntentRejection in result.rejections:
				if rejection.code == IntentRejection.OUT_OF_REACH or rejection.diagnostics.has_code(IntentRejection.OUT_OF_REACH):
					rejected += 1
		assert_eq(hits, 4, "radius %s" % radius)
		assert_eq(rejected, 0, "radius %s" % radius)
		assert_eq(host.actor_state(far).hp(), 1000)
		assert_eq(host.actor_state(near).hp(), 660)
		host.stop()


func test_f05_typed_selection_start_and_release_agree_at_reach_boundaries() -> void:
	for projectile: bool in [false, true]:
		var reach: float = _def(projectile).range_units
		for offset: float in [-0.25, 0.0, 0.25]:
			var host := _host()
			var player := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, projectile)
			var enemy := _spawn(host, Combatant.Team.ENEMY, Vector2(reach + offset, 0), false, 300, 10.0)
			var eligible := offset <= 0.0
			var chosen := host.acquire_target(player, TargetPolicy.reach())
			assert_eq(chosen.equals(enemy), eligible)
			assert_eq(host.submit_attack(AttackIntent.create(1, player, enemy)), &"")
			var started := host.step()
			var start_count := 0
			for event: SimEvent in started.events:
				if event.type == SimEvent.ACTION_STARTED:
					start_count += 1
			assert_eq(start_count, 1 if eligible else 0)
			_advance(host, 32)
			var expected_hp := 300 - (85 if projectile else 100) if eligible else 300
			assert_eq(host.actor_state(enemy).hp(), expected_hp)
			host.stop()


func test_f05_typed_approach_stops_at_center_reach_not_target_radius() -> void:
	var host := _host()
	var player := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var enemy := _spawn(host, Combatant.Team.ENEMY, Vector2(35, 0), false, 300, 10.0)
	for sequence: int in range(1, 5):
		assert_eq(host.submit_move(MoveIntent.toward_target(sequence, player, enemy)), &"")
		host.step()
	var position: Vector2 = host.snapshot().find(player).actor.position
	assert_almost_eq(position.x, 5.0, 0.001)
	assert_true(host.acquire_target(player, TargetPolicy.reach()).equals(enemy))
	assert_eq(host.submit_attack(AttackIntent.create(5, player, enemy)), &"")
	_advance(host, 20)
	assert_eq(host.actor_state(enemy).hp(), 200)
	host.stop()


func test_f05_legacy_target_query_keeps_radius_inclusive_semantics() -> void:
	var candidates: Array[TargetCandidate] = [
		TargetCandidate.create(ActorRef.create(1, 1), Vector2(95, 0), 10.0),
	]
	assert_eq(TargetSelector.eligible_within_reach(Vector2.ZERO, 90.0, candidates).size(), 1)
	assert_eq(TargetSelector.eligible_within_reach(Vector2.ZERO, 90.0, candidates, true).size(), 0)
