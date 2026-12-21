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
		def.projectile_collision = ActionDef.FIXED_ENDPOINT
		def.projectile_hit_radius = 8.0
		def.projectile_expiry_ticks = 60
	return def



func _spawn(host: SimulationHost, team: Combatant.Team, pos: Vector2,
		projectile: bool = false, hp: int = 300, radius: float = 0.0,
		projectile_velocity: float = 300.0) -> ActorRef:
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
	if projectile:
		normal.projectile_speed_units_s = projectile_velocity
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
	assert_eq(host.bookkeeping_sizes()["typed_release_sources"], 1)
	assert_eq(host.bookkeeping_sizes()["typed_flights"], 1)
	assert_true(host.remove_actor(a))
	assert_eq(host.bookkeeping_sizes()["typed_release_sources"], 0)
	assert_eq(host.bookkeeping_sizes()["typed_flights"], 1)
	_advance(host, 130)
	assert_eq(host.actor_state(b).hp(), 300)
	var impact := host.step()
	assert_eq(impact.events[0].tick, 130)
	assert_eq(impact.events[0].applied_damage, 85)
	assert_eq(host.actor_state(b).hp(), 215)
	assert_eq(host.bookkeeping_sizes()["typed_flights"], 0)
	assert_true(host.start(2, ValidationResult.new(), 10, &"char_1", true))
	assert_eq(host.bookkeeping_sizes()["typed_release_sources"], 0)
	assert_eq(host.bookkeeping_sizes()["typed_flights"], 0)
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
	assert_eq(host.bookkeeping_sizes()["typed_release_sources"], 0, "Phase-4 retirement clears both dead sources.")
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


func _w1_equipped_rows(family: StringName, diag: ValidationResult) -> Array[TypedStatContribution]:
	var empty_stash: Array[StringName] = []
	var owner := V101ProfileItems.restore(V101W1BattleContent.item_catalog(), {},
		{&"char_1": {"inventory": [], "equipment": {}}}, empty_stash, 1, diag)
	var rows: Array[TypedStatContribution] = []
	if owner == null:
		return rows
	owner = owner.stage_admit(&"char_1", V101W1BattleContent.starter_id(family), &"bronze",
		V101W1BattleContent.starter_main_rolls(family), V101W1BattleContent.starter_affix_rolls(), diag)
	if owner == null:
		return rows
	owner = owner.stage_equip(&"char_1", &"item_1", &"base", &"base", 1, true, diag)
	if owner == null:
		return rows
	assert_eq(owner.weapon_family(&"char_1"), family)
	var context := V101LoadoutContext.new()
	context.character_id = &"char_1"
	context.allocation = AttributeAllocation.new()
	context.family_rules = {&"sword": [], &"wand": []}
	context.family_passives = V101W1BattleContent.family_passives()
	return V101LoadoutTransaction.resolve(owner, context, diag)


func _w1_grunt_request(session: CombatSession) -> SpawnRequest:
	var request := session.make_request(&"w1c0s1", &"grunt")
	request.edge = ArenaDefinition.EDGE_TOP
	request.t = 0.5
	return request


func test_w1_content_sword_and_wand_hit_real_scheduled_grunt_with_shared_host() -> void:
	for family: StringName in [&"sword", &"wand"]:
		var arena := ArenaDefinition.fixture()
		arena.half_extents = Vector2(100.0, 30.0)
		var session := CombatSession.new(arena)
		var diag := ValidationResult.new()
		assert_true(session.start(9, 123, diag, &"char_1", V101W1BattleContent.enemy_spawn), diag.summary())
		var rows := _w1_equipped_rows(family, diag)
		assert_true(diag.is_valid(), diag.summary())
		assert_eq(rows.size(), 3, "Main, affix and exactly one weapon passive.")
		var spec := V101W1BattleContent.player_spawn(&"char_1", family, 1, Vector2.ZERO, rows)
		assert_not_null(spec)
		if spec == null:
			session.dispose()
			continue
		assert_eq(spec.action_definitions.size(), 2)
		assert_eq(spec.action_definitions[1].category, ActionDef.WEAPON_ACTIVE)
		assert_eq(spec.action_definitions[1].origin_family_id, family)
		assert_eq(spec.action_definitions[1].resource_cost, 0)
		var player := session.register_player(spec, null, diag)
		var request := _w1_grunt_request(session)
		assert_eq(session.enqueue_spawns([request])[0].outcome, SpawnResult.Outcome.ACCEPTED)
		var grunt := session.spawner().actor_for(request.spawn_id)
		assert_false(player.is_none(), diag.summary())
		assert_false(grunt.is_none())
		if player.is_none() or grunt.is_none():
			session.dispose()
			continue
		var host := session.host()
		assert_true(host.actor_state(player).uses_typed_stats())
		assert_true(host.actor_state(grunt).uses_typed_stats())
		assert_eq(host.actor_state(player).max_hp(), 224)
		assert_eq(host.actor_state(grunt).hp(), 40)
		assert_eq(session.snapshot().find(grunt).actor.definition_id, &"grunt")
		assert_eq(session.spawner().spawn_id_of(grunt), request.spawn_id)
		assert_eq(host.submit_attack(AttackIntent.create(1, player, grunt)), &"")
		var wand: bool = family == &"wand"
		# Grunt approaches from 30 to its 24-unit contact reach before release.
		# Wand enters its 8-unit hit radius after four ticks, on a five-tick
		# scheduled endpoint path. Sword still hits at release.
		var expected_hit_tick: int = 16 if wand else 12
		var hits: Array[SimEvent] = []
		var releases: Array[SimEvent] = []
		var deaths: Array[SimEvent] = []
		for tick: int in range(expected_hit_tick + 1):
			var step := session.step()
			if tick < expected_hit_tick:
				assert_eq(host.actor_state(grunt).hp(), 40, "No damage before contact or arrival.")
			for event: SimEvent in step.events:
				if event.actor.equals(player) and event.type == SimEvent.ATTACK_HIT:
					hits.append(event)
				if event.actor.equals(player) and event.type == SimEvent.PROJECTILE_RELEASED:
					releases.append(event)
				if event.actor.equals(grunt) and event.type == SimEvent.ACTOR_DIED:
					deaths.append(event)
		assert_eq(hits.size(), 1)
		if hits.size() == 1:
			assert_eq(hits[0].tick, expected_hit_tick)
			assert_eq(hits[0].origin_family_id, family)
			assert_eq(hits[0].amount, 105 if wand else 125)
			assert_eq(hits[0].applied_damage, 40)
		assert_eq(releases.size(), 1 if wand else 0)
		if releases.size() == 1:
			assert_eq(releases[0].tick, 12)
		assert_eq(deaths.size(), 1)
		assert_null(host.actor_state(grunt))
		assert_eq(host.actor_state(player).hp(), 218, "Scheduled Grunt used the same HP authority.")
		session.dispose()


func test_w1_session_rejects_legacy_builder_payload_then_restarts_stock_without_typed_binding() -> void:
	var session := CombatSession.new()
	var rejected: Array[SpawnResult] = []
	session.spawner().failed.connect(func(result: SpawnResult) -> void: rejected.append(result))
	var legacy_builder := func(id: StringName, pos: Vector2, level: int) -> ActorSpawn:
		return ActorSpawn.from_fixture(id, Combatant.Team.ENEMY, pos, level)
	var diag := ValidationResult.new()
	assert_true(session.start(9, 123, diag, &"char_1", legacy_builder), diag.summary())
	var request := _w1_grunt_request(session)
	session.enqueue_spawns([request])
	assert_eq(rejected.size(), 1)
	if rejected.size() == 1:
		assert_eq(rejected[0].reason, SpawnResult.REASON_HOST_REJECTED)
		assert_true(rejected[0].diagnostics.has_code(IntentRejection.INVALID_PAYLOAD))
	assert_true(session.spawner().actor_for(request.spawn_id).is_none())
	assert_eq(session.spawner().accounting().failed_total, 1)

	var misplaced_builder := func(id: StringName, pos: Vector2, level: int) -> ActorSpawn:
		return V101W1BattleContent.enemy_spawn(id, pos + Vector2.ONE, level)
	assert_true(session.start(10, 124, diag, &"char_1", misplaced_builder), diag.summary())
	request = _w1_grunt_request(session)
	session.enqueue_spawns([request])
	assert_eq(rejected.size(), 2)
	if rejected.size() == 2:
		assert_eq(rejected[1].reason, SpawnResult.REASON_HOST_REJECTED)
		assert_true(rejected[1].diagnostics.has_code(IntentRejection.INVALID_PAYLOAD))
	assert_true(session.spawner().actor_for(request.spawn_id).is_none())
	assert_eq(session.spawner().accounting().placed_total, 0)

	assert_true(session.start(11, 125, diag, &"player_warrior"), diag.summary())
	var legacy_player := session.register_player(
		ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO), null, diag)
	assert_false(legacy_player.is_none(), diag.summary())
	request = _w1_grunt_request(session)
	session.enqueue_spawns([request])
	var grunt := session.spawner().actor_for(request.spawn_id)
	assert_false(grunt.is_none())
	if not grunt.is_none():
		assert_false(session.host().actor_state(grunt).uses_typed_stats())
	assert_eq(session.spawner().accounting().placed_total, 1)
	assert_eq(session.spawner().accounting().failed_total, 0)
	session.dispose()


func test_w1_existing_enemy_profiles_keep_stock_shape_reach_cadence_and_typed_stats() -> void:
	for id: StringName in [&"grunt", &"swarmer", &"brute", &"hollow_warden"]:
		var spawn := V101W1BattleContent.enemy_spawn(id, Vector2(25.0, 9.0), 1)
		assert_not_null(spawn)
		if spawn == null:
			continue
		var stock := FixtureStatTables.profile(id)
		assert_eq(spawn.definition_id, id)
		assert_eq(spawn.radius, FixtureCombatTables.radius(id))
		assert_eq(spawn.profile.base.max_hp, stock.base.max_hp)
		assert_eq(spawn.profile.base.physical_atk, stock.base.physical_atk)
		assert_eq(spawn.profile.base.move_speed, FixtureCombatTables.move_speed(id))
		assert_eq(spawn.action_definitions[0].range_units, FixtureCombatTables.attack_range(id))
		assert_eq(spawn.action_definitions[0].cooldown_ticks, FixtureCombatTables.attack_interval_ticks(id))
		assert_true(spawn.action_definitions[0].validate().is_valid())
		var diag := ValidationResult.new()
		assert_not_null(StatCalculator.calculate_v101(spawn.profile, 1, spawn.typed_contributions, diag), diag.summary())
	assert_null(V101W1BattleContent.enemy_spawn(&"mage", Vector2.ZERO, 1))


func test_w1_delivery_history_is_bounded_across_real_host_actor_retirement() -> void:
	var host := _host()
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0), false, 30000)
	var peak: int = 0
	var after_retire: int = 0
	var hits: int = 0
	for index: int in 200:
		var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
		var queued := host.submit_attack(AttackIntent.create(1, source, target))
		assert_eq(queued, &"")
		_advance(host, host.tick() + 12)
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ATTACK_HIT:
				hits += 1
		peak = maxi(peak, int(host.bookkeeping_sizes()["typed_release_sources"]))
		assert_true(host.remove_actor(source))
		after_retire = maxi(after_retire, int(host.bookkeeping_sizes()["typed_release_sources"]))
	assert_eq(hits, 200, "Prove there were real releases; this is not an empty loop.")
	assert_eq(host.actor_state(target).hp(), 10000)
	assert_eq(peak, 1, "One live source delivered at most one retained sequence.")
	assert_eq(after_retire, 0, "Historical retired sources must not accumulate.")
	host.stop()


func test_w1_host_uses_exact_half_open_cancel_windows_before_and_after_contact() -> void:
	for legal_tick: int in [105, 115]:
		var host := _host()
		var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
		var target := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0))
		_advance(host, 100)
		assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
		assert_eq(host.step().events[0].type, SimEvent.ACTION_STARTED)
		_advance(host, legal_tick - 1)
		assert_eq(host.cancel_action(source), ActionScheduler.CANCEL_DENIED)
		_advance(host, legal_tick)
		assert_eq(host.cancel_action(source), &"")
		var step := host.step()
		assert_eq(step.events.size(), 1)
		if not step.events.is_empty():
			assert_eq(step.events[0].type, SimEvent.ACTION_CANCELLED)
			assert_eq(step.events[0].tick, legal_tick)
			assert_eq(step.events[0].release_tick, 112)
		var rows := CombatVisualProjection.resolved_events(step)
		assert_eq(rows.size(), 1)
		if not rows.is_empty():
			assert_eq(rows[0].phase, &"cancel")
			assert_eq(rows[0].start_tick, 100)
			assert_eq(rows[0].release_tick, 112)
			assert_eq(rows[0].end_tick, 130)
			assert_false(rows[0].has("trajectory"))
		_advance(host, 131)
		assert_eq(host.actor_state(target).hp(), 300 if legal_tick < 112 else 200)
		host.stop()


func test_w1_host_does_not_invent_window_when_speed_quantization_collapses_it() -> void:
	var host := _host()
	var source := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO)
	var target := _spawn(host, Combatant.Team.ENEMY, Vector2(30, 0))
	var speed := TypedStatContribution.create(&"fixture", StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 10000)
	var change := host.actor_state(source).change_stat_inputs_v101(1, [speed])
	assert_true(change.accepted, change.diagnostics.summary())
	_advance(host, 100)
	assert_eq(host.submit_attack(AttackIntent.create(1, source, target)), &"")
	assert_eq(host.step().events[0].release_tick, 106)
	for tick: int in [103, 108]:
		_advance(host, tick)
		assert_eq(host.cancel_action(source), ActionScheduler.CANCEL_DENIED)
	_advance(host, 117)
	assert_eq(host.actor_state(target).hp(), 200)
	host.stop()


func _wand_projection_trace(observe: bool, projectile_velocity: float = 300.0) -> Dictionary:
	var host := _host()
	var player := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, true, 300, 0.0, projectile_velocity)
	var enemy := _spawn(host, Combatant.Team.ENEMY, Vector2(90, 0), false, 20)
	var rows: Array[Dictionary] = []
	var trace: Array[Array] = []
	_advance(host, 100)
	if observe:
		var projection := CombatVisualProjection.new()
		projection.prime(host.snapshot())
		host.stepped.connect(func(step: StepResult) -> void:
			rows.append_array(projection.prepare(step, false, host.snapshot())))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, enemy)), &"")
	for tick: int in range(100, 134):
		var step := host.step()
		for event: SimEvent in step.events:
			trace.append([event.type, event.tick, event.event_id, event.action_sequence,
				event.amount, event.applied_damage, event.killed])
	var enemy_state := host.actor_state(enemy)
	var hp := 0 if enemy_state == null else enemy_state.hp()
	host.stop()
	return {"rows": rows, "trace": trace, "hp": hp}


func test_w1_admitted_wand_projects_read_only_windup_flight_impact_and_death() -> void:
	var run := _wand_projection_trace(true)
	var rows: Array[Dictionary] = run.rows
	assert_eq(rows.map(func(row: Dictionary) -> StringName: return row.type),
		[SimEvent.ACTION_STARTED, SimEvent.PROJECTILE_RELEASED, SimEvent.ATTACK_HIT, SimEvent.ACTOR_DIED])
	if rows.size() != 4:
		return
	var started := rows[0]
	var released := rows[1]
	var hit := rows[2]
	var death := rows[3]
	assert_eq(started.phase, &"start")
	assert_eq(started.action_instance_id, 1)
	assert_eq(started.action_def_id, &"fixture_wand_normal")
	assert_eq(started.origin_family_id, &"wand")
	assert_eq([started.start_tick, started.release_tick, started.end_tick], [100, 112, 130])
	assert_eq(released["tick"], 112)
	assert_eq(released["action_instance_id"], started["action_instance_id"])
	assert_eq(released["trajectory"], {"origin": Vector2.ZERO, "endpoint": Vector2(90, 0),
		"arrival_tick": 130, "expiry_tick": 172})
	var trajectory: Dictionary = released["trajectory"]
	assert_true(trajectory.is_read_only())
	assert_true(released.is_read_only())
	assert_eq(hit.tick, trajectory.arrival_tick)
	assert_eq(hit.action_instance_id, started.action_instance_id)
	assert_eq(hit.delivery_kind, ActionDef.PROJECTILE)
	assert_eq(hit.formula_damage, 85)
	assert_eq(hit.applied_damage, 20)
	assert_eq(hit.impact_index, 0)
	assert_true(hit.killed)
	assert_eq(death.tick, hit.tick)
	assert_eq(death.actor_id, hit.target_id)
	assert_eq(death.actor_position_source, &"last_known_snapshot")
	assert_false(death.has("formula_damage"))
	assert_false(hit.has("trajectory"))
	assert_eq(run.hp, 0)


func test_w1_rejected_flight_has_a_miss_but_no_phantom_release_or_damage() -> void:
	var run := _wand_projection_trace(true, 0.000000001)
	var rows: Array[Dictionary] = run.rows
	assert_eq(rows.map(func(row: Dictionary) -> StringName: return row.type), [SimEvent.ACTION_STARTED, SimEvent.ACTION_MISSED])
	if rows.size() == 2:
		assert_eq(rows[1].tick, 112)
		assert_eq(rows[1].action_instance_id, rows[0].action_instance_id)
		assert_eq(rows[1].miss_reason, ActionDelivery.INVALID_RELEASE)
		assert_false(rows[1].has("trajectory"))
		assert_false(rows[1].has("applied_damage"))
	assert_eq(run.hp, 20)
	assert_eq(run.trace.size(), 2, "The host itself only emitted START and MISS.")


func test_w1_projection_is_an_observer_and_does_not_change_impact_trace_or_hp() -> void:
	var bare := _wand_projection_trace(false)
	var observed := _wand_projection_trace(true)
	assert_eq(bare.trace, observed.trace)
	assert_eq(bare.hp, observed.hp)
	assert_eq(observed.trace.size(), 4)
	assert_eq(observed.rows.size(), 4)
	assert_true(bare.rows.is_empty())


func test_w1_typed_projection_filters_forged_scope_and_missing_release_metadata() -> void:
	var step := StepResult.new()
	step.tick = 112
	step.generation = 1
	step.attempt_id = 9
	step.character_id = &"char_1"
	var actor := ActorRef.create(1, 1)
	var target := ActorRef.create(1, 2)
	step.events = [
		SimEvent.create(SimEvent.ACTION_STARTED, 1, 112, actor, target, 0, 9, &"char_1"),
		SimEvent.create(SimEvent.ACTION_STARTED, 2, 111, actor, target, 0, 9, &"char_1"),
		SimEvent.create(SimEvent.ACTION_STARTED, 3, 112, actor, target, 0, 10, &"char_1"),
		SimEvent.create(SimEvent.ACTION_STARTED, 4, 112, actor, target, 0, 9, &"char_2"),
		SimEvent.create(SimEvent.ACTION_STARTED, 5, 112, actor, ActorRef.create(2, 2), 0, 9, &"char_1"),
		SimEvent.create(SimEvent.ACTION_STARTED, 6, 112, ActorRef.create(2, 1), target, 0, 9, &"char_1"),
		SimEvent.create(SimEvent.PROJECTILE_RELEASED, 7, 112, actor, target, 0, 9, &"char_1"),
		SimEvent.create(SimEvent.PROJECTILE_RELEASED, 8, 112, actor, target, 0, 9, &"char_1"),
	]
	for event: SimEvent in step.events:
		event.typed = true
		event.action_sequence = 1
		event.start_tick = 112
		event.release_tick = 124
		event.end_tick = 142
	for index: int in [6, 7]:
		step.events[index].delivery_kind = ActionDef.PROJECTILE
		step.events[index].release_tick = 112
	step.events[7].trajectory = {"origin": Vector2.ZERO, "endpoint": Vector2.INF,
		"arrival_tick": 130, "expiry_tick": 172}
	var rows := CombatVisualProjection.resolved_events(step)
	assert_eq(rows.size(), 1)
	if rows.size() == 1:
		assert_eq(rows[0].event_id, 1)
		assert_eq(rows[0].attempt_id, 9)
		assert_eq(rows[0].generation, 1)
		assert_eq(rows[0].character_id, &"char_1")
		assert_false(rows[0].has("actor_position"), "Unknown position is not guessed.")


func _w1_stationary_actor(host: SimulationHost, family: StringName, fast_cast: bool = false) -> ActorRef:
	var rows: Array[TypedStatContribution] = []
	if fast_cast:
		rows.append(TypedStatContribution.create(&"fixture_fast_cast", StatRegistry.CAST_SPEED, StatRegistry.FLAT, 10000))
	var diag := ValidationResult.new()
	var player := host.register_actor(V101W1BattleContent.player_spawn(&"char_1", family, 1,
		Vector2.ZERO, rows), diag)
	assert_not_null(player, diag.summary())
	return player


func _w1_flight_receiver(host: SimulationHost, x: float = 90.0, y: float = 0.0) -> ActorRef:
	# Stationary typed receiver with explicit fixture stats; no enemy controller.
	var spawn := V101W1BattleContent.enemy_spawn(&"brute", Vector2(x, y), 1)
	spawn.profile.base.max_hp = 300
	spawn.profile.base.magic_def = 40
	var diag := ValidationResult.new()
	var target := host.register_actor(spawn, diag)
	assert_not_null(target, diag.summary())
	return target


func test_owner_single_hit_actives_round_once_before_defense_and_keep_exact_ready_ticks() -> void:
	# Submit the bound weapon action directly to the existing host: no new UI/auto route.
	for spec: Array in [[&"sword", 18000, 180, 24, 12], [&"wand", 18500, 150, 25, 16]]:
		var family: StringName = spec[0]
		var wand := family == &"wand"
		var attack_stat := StatRegistry.MAGIC_ATK if wand else StatRegistry.PHYSICAL_ATK
		var defense_stat := StatRegistry.MAGIC_DEF if wand else StatRegistry.PHYSICAL_DEF
		var ready_tick: int = spec[2]
		var contact_tick: int = spec[4]
		for available_hp: int in [300, 5]:
			var host := _host()
			var diag := ValidationResult.new()
			var spawn := V101W1BattleContent.player_spawn(&"char_1", family, 1, Vector2.ZERO, [])
			spawn.profile.base.physical_atk = 991 if wand else 19
			spawn.profile.base.magic_atk = 19 if wand else 991
			var enemy := V101W1BattleContent.enemy_spawn(&"brute", Vector2(24, 0), 1)
			enemy.profile.base.max_hp = available_hp
			enemy.profile.base.physical_def = 700 if wand else 2
			enemy.profile.base.magic_def = 2 if wand else 700
			var source := host.register_actor(spawn, diag)
			var target := host.register_actor(enemy, diag)
			assert_true(diag.is_valid(), diag.summary())
			var normal: ActionDef = spawn.action_definitions[0]
			var active: ActionDef = spawn.action_definitions[1]
			assert_eq([normal.coefficient_bps, normal.cooldown_ticks], [10000, 30])
			assert_eq([active.coefficient_bps, active.cooldown_ticks], [spec[1], ready_tick])
			assert_eq(active.damage_channel, DamageRequest.MAGIC if wand else DamageRequest.PHYSICAL)
			assert_eq(active.category, ActionDef.WEAPON_ACTIVE)
			assert_ne(active.cooldown_group, normal.cooldown_group)
			assert_eq(host.submit_attack(AttackIntent.create(1, source, target, active.action_id)), &"")
			var started := host.step().events[0]
			assert_eq([started.tick, started.release_tick, started.end_tick], [0, 12, 30])
			# The resolver must use the frozen 19 in the correct attack channel but current DEF
			# 10 on the actual receiver, not old DEF 2 or opposite-channel DEF 700.
			assert_eq(host.queue_stat_change_v101(source, 1,
				[TypedStatContribution.create(&"fixture_late_atk", attack_stat, StatRegistry.FLAT, 980)]), &"")
			assert_eq(host.queue_stat_change_v101(target, 1,
				[TypedStatContribution.create(&"fixture_late_def", defense_stat, StatRegistry.FLAT, 8)]), &"")
			var hits: Array[SimEvent] = []
			var launches: Array[SimEvent] = []
			var deaths: Array[SimEvent] = []
			while host.tick() <= 30:
				for event: SimEvent in host.step().events:
					match event.type:
						SimEvent.ATTACK_HIT: hits.append(event)
						SimEvent.PROJECTILE_RELEASED: launches.append(event)
						SimEvent.ACTOR_DIED: deaths.append(event)
			assert_eq(hits.size(), 1)
			if not hits.is_empty():
				var hit := hits[0]
				assert_eq([hit.tick, hit.action_sequence, hit.origin_family_id, hit.amount, hit.applied_damage],
					[contact_tick, started.action_sequence, family, spec[3], mini(available_hp, int(spec[3]))])
				assert_true(hit.other_actor.equals(target))
			assert_eq(launches.size(), 1 if wand else 0)
			if not launches.is_empty():
				assert_eq([launches[0].tick, launches[0].action_sequence, launches[0].trajectory.guidance],
					[12, started.action_sequence, ActionDef.TRACK_LOCKED_TARGET])
			if available_hp == 5:
				assert_eq(deaths.size(), 1)
				if not deaths.is_empty():
					assert_true(deaths[0].actor.equals(target))
				host.stop()
				continue
			assert_true(deaths.is_empty())
			assert_eq(host.actor_state(target).hp(), available_hp - int(spec[3]))
			assert_eq(host.queue_stat_change_v101(source, 1, []), &"")
			assert_eq(host.submit_attack(AttackIntent.create(2, source, target)), &"")
			var independent := host.step().events
			assert_eq(independent.size(), 1)
			if not independent.is_empty():
				assert_eq([independent[0].type, independent[0].action_def_id, independent[0].tick],
					[SimEvent.ACTION_STARTED, normal.action_id, 31])
			_advance(host, 31 + contact_tick)
			var normal_hit := host.step().events.filter(func(event: SimEvent) -> bool:
				return event.type == SimEvent.ATTACK_HIT)
			assert_eq(normal_hit.size(), 1)
			if not normal_hit.is_empty():
				assert_eq([normal_hit[0].action_def_id, normal_hit[0].applied_damage], [normal.action_id, 9])
			_advance(host, ready_tick - 1)
			assert_eq(host.submit_attack(AttackIntent.create(3, source, target, active.action_id)), &"")
			var early := host.step()
			assert_true(early.events.is_empty())
			assert_true(early.rejections.any(func(row: IntentRejection) -> bool:
				return row.diagnostics.has_code(IntentRejection.ON_COOLDOWN)))
			assert_eq(host.submit_attack(AttackIntent.create(4, source, target, active.action_id)), &"")
			var ready := host.step().events
			assert_eq(ready.size(), 1)
			if not ready.is_empty():
				assert_eq([ready[0].type, ready[0].action_def_id, ready[0].tick],
					[SimEvent.ACTION_STARTED, active.action_id, ready_tick])
			host.stop()


func test_w1_authored_wand_normal_and_active_share_inclusive_reach_without_retiming_delivery() -> void:
	for active: bool in [false, true]:
		var action_id := &"w1_wand_active" if active else &"w1_wand_normal"
		for c: Array in [[Vector2(300, 0), 72, 71], [Vector2(180, 240), 72, 71],
				[Vector2(300.0005, 0), 73, 71], [Vector2(300.002, 0), -1, -1]]:
			var host := _host()
			var player := _w1_stationary_actor(host, &"wand")
			var endpoint: Vector2 = c[0]
			var arrival: int = c[1]
			var target := _w1_flight_receiver(host, endpoint.x, endpoint.y)
			assert_eq(host.snapshot().find(player).attack_range, 300.0)
			assert_eq(host.submit_attack(AttackIntent.create(1, player, target, action_id if active else &"")), &"")
			var first := host.step()
			if arrival < 0:
				assert_true(first.events.is_empty())
				assert_true(first.rejections.any(func(rejection: IntentRejection) -> bool:
					return rejection.code == IntentRejection.OUT_OF_REACH or rejection.diagnostics.has_code(IntentRejection.OUT_OF_REACH)))
				_advance(host, 75)
				assert_eq(host.actor_state(target).hp(), 300)
				assert_eq(host.bookkeeping_sizes().typed_flights, 0)
			else:
				assert_eq(first.events.size(), 1)
				if first.events.size() == 1:
					assert_eq(first.events[0].type, SimEvent.ACTION_STARTED)
					assert_eq(first.events[0].action_def_id, action_id)
					assert_eq(first.events[0].release_tick, 12)
					assert_eq(first.events[0].end_tick, 30)
				_advance(host, 12)
				var released := host.step()
				assert_eq(released.events.size(), 1)
				if released.events.size() == 1:
					var flight := released.events[0]
					assert_eq(flight.type, SimEvent.PROJECTILE_RELEASED)
					assert_eq(flight.trajectory["arrival_tick"], arrival)
					assert_eq(flight.trajectory["expiry_tick"], 73)
					assert_eq(flight.trajectory["guidance"], ActionDef.TRACK_LOCKED_TARGET)
					assert_eq(flight.trajectory["endpoint"], endpoint)
					var contact: int = c[2]
					_advance(host, contact)
					assert_eq(host.actor_state(target).hp(), 300, "No damage before the first contact tick.")
					var impact := host.step()
					assert_eq(impact.events.size(), 1)
					if impact.events.size() == 1:
						assert_eq(impact.events[0].type, SimEvent.ATTACK_HIT)
						assert_eq(impact.events[0].origin_family_id, &"wand")
						assert_eq(impact.events[0].action_sequence, flight.action_sequence)
						assert_eq(impact.events[0].swept_target_center, endpoint)
					_advance(host, arrival + 1)
					assert_eq(host.bookkeeping_sizes().typed_flights, 0)
					assert_lt(host.actor_state(target).hp(), 300)
			host.stop()


func test_w1_wand_154_unit_flight_preserves_an_older_impact_on_the_next_release_tick() -> void:
	var host := _host()
	var player := _w1_stationary_actor(host, &"wand")
	var target := _w1_flight_receiver(host, 154.0)
	assert_eq(host.submit_attack(AttackIntent.create(1, player, target)), &"")
	var start := host.step()
	assert_eq(start.events.size(), 1)
	var first_sequence: int = start.events[0].action_sequence if not start.events.is_empty() else -1
	_advance(host, 12)
	var first_release := host.step()
	assert_eq(first_release.events.size(), 1)
	if not first_release.events.is_empty():
		assert_eq(first_release.events[0].type, SimEvent.PROJECTILE_RELEASED)
		assert_eq(first_release.events[0].trajectory.get("arrival_tick"), 43)
		assert_eq(first_release.events[0].action_sequence, first_sequence)
	_advance(host, 30)
	assert_eq(host.submit_attack(AttackIntent.create(2, player, target)), &"")
	var next := host.step()
	assert_eq(next.events.size(), 1)
	if not next.events.is_empty():
		assert_eq(next.events[0].type, SimEvent.ACTION_STARTED)
		assert_eq(next.events[0].release_tick, 42)
	var second_sequence: int = next.events[0].action_sequence if not next.events.is_empty() else -1
	assert_gt(second_sequence, first_sequence)
	_advance(host, 42)
	assert_eq(host.actor_state(target).hp(), 300)
	assert_eq(host.bookkeeping_sizes().typed_flights, 1)
	var collision := host.step()
	assert_eq(collision.events.size(), 2, "Earlier impact and new admission both resolve at the same logical tick.")
	var hits := collision.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ATTACK_HIT)
	var releases := collision.events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.PROJECTILE_RELEASED)
	assert_eq(hits.size(), 1)
	assert_eq(releases.size(), 1)
	if not hits.is_empty():
		assert_eq(hits[0].action_sequence, first_sequence)
		assert_eq(hits[0].origin_family_id, &"wand")
	if not releases.is_empty():
		assert_eq(releases[0].action_sequence, second_sequence)
		assert_eq(releases[0].trajectory.get("arrival_tick"), 73)
	assert_eq(host.actor_state(target).hp(), 260)
	assert_eq(host.bookkeeping_sizes().typed_flights, 1, "Only the newest flight remains after the earlier impact.")
	_advance(host, 72)
	assert_eq(host.actor_state(target).hp(), 260, "No duplicate or early impact.")
	var last := host.step()
	assert_eq(last.events.size(), 1)
	if not last.events.is_empty():
		assert_eq(last.events[0].type, SimEvent.ATTACK_HIT)
		assert_eq(last.events[0].action_sequence, second_sequence)
		assert_eq(last.events[0].origin_family_id, &"wand")
	assert_eq(host.actor_state(target).hp(), 220)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	assert_true(host.step().events.is_empty())
	host.stop()


func test_w1_wand_300_unit_flights_keep_one_hit_per_cooldown_and_sequence() -> void:
	var host := _host()
	var player := _w1_stationary_actor(host, &"wand")
	var target := _w1_flight_receiver(host, 300.0)
	var releases: Array[Array] = []
	var hits: Array[Array] = []
	for tick: int in range(134):
		if tick in [0, 30, 60]:
			assert_eq(host.submit_attack(AttackIntent.create(1 + tick, player, target)), &"")
		var step := host.step()
		for event: SimEvent in step.events:
			if event.type == SimEvent.PROJECTILE_RELEASED:
				releases.append([tick, event.action_sequence, event.trajectory["arrival_tick"]])
			elif event.type == SimEvent.ATTACK_HIT:
				hits.append([tick, event.action_sequence, event.origin_family_id, event.applied_damage])
			elif event.type == SimEvent.ACTION_MISSED:
				assert_true(false, "Unexpected full-range miss: %s." % String(event.miss_reason))
		if tick == 70:
			assert_eq(host.actor_state(target).hp(), 300)
			assert_eq(host.bookkeeping_sizes().typed_flights, 2)
		if tick == 71:
			assert_eq(host.actor_state(target).hp(), 260)
			assert_eq(host.bookkeeping_sizes().typed_flights, 1)
		if tick == 72:
			assert_eq(host.actor_state(target).hp(), 260)
			assert_eq(host.bookkeeping_sizes().typed_flights, 2)
	assert_eq(releases, [[12, 1, 72], [42, 2, 102], [72, 3, 132]])
	assert_eq(hits, [[71, 1, &"wand", 40], [101, 2, &"wand", 40], [131, 3, &"wand", 40]])
	assert_eq(host.actor_state(target).hp(), 180)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	host.stop()


func _rebind_methods_present(host: SimulationHost) -> bool:
	var found: bool = host.has_method(&"can_prepare_weapon_rebind") and host.has_method(&"prepare_weapon_rebind") \
		and host.has_method(&"commit_weapon_rebind")
	assert_true(found, "Only the actual actor-bound phase-0 capability can prepare and consume a rebind.")
	return found


func test_w1_authorized_phase_zero_rebind_preserves_detached_wand_impact() -> void:
	var host := _host()
	if not _rebind_methods_present(host):
		host.stop()
		return
	var player := _w1_stationary_actor(host, &"wand")
	var other_player := _w1_stationary_actor(host, &"wand")
	var distant := _w1_flight_receiver(host, 95.0)
	var near := _spawn(host, Combatant.Team.ENEMY, Vector2(24, 0))
	var rows: Array[TypedStatContribution] = []
	var sword := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, rows)
	var wrong_lane: Array[ActionDef] = [sword.action_definitions[0].duplicate_def(), sword.action_definitions[1].duplicate_def()]
	wrong_lane[1].cooldown_group = &"fixture_invalid_lane"

	assert_false(bool(host.call(&"can_prepare_weapon_rebind", player)))
	assert_null(host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id))
	assert_eq(host.submit_attack(AttackIntent.create(1, player, distant)), &"")
	var start := host.step().events[0]
	assert_eq([start.tick, start.release_tick, start.end_tick], [0, 12, 30])
	assert_eq(start.action_def_id, &"w1_wand_normal")
	_advance(host, 12)
	var released := host.step().events[0]
	assert_eq(released.type, SimEvent.PROJECTILE_RELEASED)
	assert_eq(released.tick, 12)
	assert_eq(released.trajectory.arrival_tick, 31)

	assert_eq(host.queue_boundary_action(player, 1, func() -> void:
		assert_false(bool(host.call(&"can_prepare_weapon_rebind", player)))
		assert_null(host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id))
	), &"")
	host.step()
	_advance(host, 30)
	assert_eq(host.actor_state(distant).hp(), 300)
	assert_eq(host.bookkeeping_sizes().typed_flights, 1)
	assert_eq(host.submit_attack(AttackIntent.create(2, player, distant, &"w1_wand_active")), &"")
	var witness := {"token": null, "commit": false, "publications": 0}
	host.boundary_action_completed.connect(func(id: int, _value: Variant) -> void:
		if id == 2:
			witness.publications += 1
			assert_false(bool(host.call(&"can_prepare_weapon_rebind", player)))
			assert_false(bool(host.call(&"commit_weapon_rebind", player, witness.token)))
	)
	assert_eq(host.queue_boundary_action(player, 2, func() -> void:
		assert_true(bool(host.call(&"can_prepare_weapon_rebind", player)))
		assert_false(bool(host.call(&"can_prepare_weapon_rebind", other_player)))
		assert_null(host.call(&"prepare_weapon_rebind", other_player, sword.action_definitions, sword.normal_action_id))
		assert_null(host.call(&"prepare_weapon_rebind", player, wrong_lane, sword.normal_action_id))
		assert_false(bool(host.call(&"commit_weapon_rebind", player, RefCounted.new())))
		witness.token = host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id)
		assert_not_null(witness.token)
		assert_false(bool(host.call(&"can_prepare_weapon_rebind", player)))
		var prepared_id := sword.normal_action_id
		sword.action_definitions[0].range_units = 0.0
		sword.action_definitions[0].action_id = &"mutated_after_prepare"
		assert_false(bool(host.call(&"commit_weapon_rebind", other_player, witness.token)))
		assert_false(bool(host.call(&"commit_weapon_rebind", ActorRef.create(2, player.actor_id), witness.token)))
		witness.commit = host.call(&"commit_weapon_rebind", player, witness.token)
		if witness.commit:
			# Change only the test actor's current stats via their existing authority.
			# The pending delivery must not adopt these inputs after release.
			var new_rows: Array[TypedStatContribution] = [
				TypedStatContribution.create(&"fixture_new_magic", StatRegistry.MAGIC_ATK, StatRegistry.FLAT, -40),
				TypedStatContribution.create(&"fixture_new_physical", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 10),
			]
			assert_true(host.actor_state(player).change_stat_inputs_v101(1, new_rows).accepted)
		assert_false(bool(host.call(&"commit_weapon_rebind", player, witness.token)))
		assert_null(host.call(&"prepare_weapon_rebind", player, sword.action_definitions, prepared_id))
	), &"")
	var step := host.step()
	assert_true(witness.commit)
	assert_eq(witness.publications, 1)
	assert_eq(host.snapshot().find(player).attack_range, 30.0)
	assert_eq(host.snapshot().find(other_player).attack_range, 300.0)
	assert_eq(host.actor_state(player).hp(), 220)
	assert_eq(host.actor_state(player).final_stats().magic_atk, 40)
	assert_eq([host.generation(), host.attempt_id(), step.tick], [1, 9, 30])
	assert_eq(step.events.size(), 1, "Obsolete queued Wand active did not start or spend.")
	if step.events.size() == 1:
		var hit := step.events[0]
		assert_eq(hit.type, SimEvent.ATTACK_HIT)
		assert_eq(hit.action_sequence, start.action_sequence)
		assert_eq(hit.origin_family_id, &"wand")
		assert_eq(hit.action_def_id, &"w1_wand_normal")
		assert_eq(hit.applied_damage, 40)
	assert_eq(host.actor_state(distant).hp(), 260)
	assert_eq(host.bookkeeping_sizes().typed_flights, 0)
	assert_eq(host.submit_attack(AttackIntent.create(3, player, near, &"w1_wand_normal")), IntentRejection.INVALID_PAYLOAD)
	assert_eq(host.submit_attack(AttackIntent.create(3, player, near)), &"")
	assert_eq(host.queue_boundary_action(player, 3, func() -> void:
		assert_false(bool(host.call(&"commit_weapon_rebind", player, witness.token)))
	), &"")
	var sword_start := host.step().events[0]
	assert_eq([sword_start.tick, sword_start.release_tick, sword_start.end_tick], [31, 43, 61])
	assert_eq(sword_start.action_def_id, &"w1_sword_normal")
	_advance(host, 43)
	assert_eq(host.step().events[0].applied_damage, 78)
	assert_eq(host.actor_state(distant).hp(), 260, "Old projectile resolved only once.")
	host.stop()


func test_w1_weapon_rebind_preserves_per_category_ready_ticks_with_shorter_cast_recovery() -> void:
	var rows: Array[TypedStatContribution] = []
	var wand := V101W1BattleContent.player_spawn(&"char_1", &"wand", 1, Vector2.ZERO, rows)
	var sword := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, rows)
	assert_eq(wand.action_definitions[0].cooldown_group, sword.action_definitions[0].cooldown_group)
	assert_eq(wand.action_definitions[1].cooldown_group, sword.action_definitions[1].cooldown_group)
	assert_ne(sword.action_definitions[0].cooldown_group, sword.action_definitions[1].cooldown_group)
	assert_eq([wand.action_definitions[0].cooldown_ticks, sword.action_definitions[0].cooldown_ticks,
		wand.action_definitions[1].cooldown_ticks, sword.action_definitions[1].cooldown_ticks], [30, 30, 150, 180])
	for category: int in range(2):
		var host := _host()
		if not _rebind_methods_present(host):
			host.stop()
			return
		var player := _w1_stationary_actor(host, &"wand", true)
		var far := _w1_flight_receiver(host)
		var near := _spawn(host, Combatant.Team.ENEMY, Vector2(24, 0))
		var old_def := wand.action_definitions[category]
		var same_lane := sword.action_definitions[category]
		var other_lane := sword.action_definitions[1 - category]
		assert_eq(host.submit_attack(AttackIntent.create(1, player, far, old_def.action_id)), &"")
		var started := host.step().events[0]
		assert_eq([started.release_tick, started.end_tick], [6, 15])
		_advance(host, 15)
		assert_eq(host.queue_boundary_action(player, 1, func() -> void:
			var token: RefCounted = host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id)
			assert_true(bool(host.call(&"commit_weapon_rebind", player, token)))
			assert_eq(host.submit_attack(AttackIntent.create(2, player, near, same_lane.action_id)), &"")
		), &"")
		var blocked := host.step()
		assert_eq(blocked.events.size(), 0, "The same category retains its existing cooldown at recovery end.")
		assert_eq(blocked.rejections.size(), 1)
		if blocked.rejections.size() == 1:
			assert_true(blocked.rejections[0].diagnostics.has_code(IntentRejection.ON_COOLDOWN))
		assert_eq(host.submit_attack(AttackIntent.create(3, player, near, other_lane.action_id)), &"")
		var independent := host.step().events[0]
		assert_eq(independent.action_def_id, other_lane.action_id)
		_advance(host, 23)
		var hit := host.step().events[0]
		assert_eq([hit.action_sequence, hit.origin_family_id, hit.applied_damage],
			[started.action_sequence, &"wand", 40 if category == 0 else 108])
		# The opposite action recovers at 46. Wand's previous active deadline
		# survives rebind: deny at 149, admit Sword at 150 (not Sword's 180).
		if category == 1:
			_advance(host, 149)
			assert_eq(host.submit_attack(AttackIntent.create(4, player, near, same_lane.action_id)), &"")
			var before := host.step()
			assert_eq(before.events.size(), 0)
			assert_true(before.rejections.any(func(row: IntentRejection) -> bool:
				return row.diagnostics.has_code(IntentRejection.ON_COOLDOWN)))
			assert_eq(host.submit_attack(AttackIntent.create(5, player, near, same_lane.action_id)), &"")
			var after := host.step().events
			assert_eq(after.size(), 1)
			if not after.is_empty():
				assert_eq([after[0].action_def_id, after[0].tick], [same_lane.action_id, 150])
		host.stop()


func test_w1_weapon_rebind_rejects_stock_enemy_and_unused_boundary_token() -> void:
	var host := _host()
	if not _rebind_methods_present(host):
		host.stop()
		return
	var rows: Array[TypedStatContribution] = []
	var sword := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, rows)
	var player := _w1_stationary_actor(host, &"wand")
	var enemy := _w1_flight_receiver(host)
	var witness := {"unused": null}
	assert_eq(host.queue_boundary_action(enemy, 1, func() -> void:
		assert_false(bool(host.call(&"can_prepare_weapon_rebind", enemy)))
		assert_null(host.call(&"prepare_weapon_rebind", enemy, sword.action_definitions, sword.normal_action_id))
	), &"")
	assert_eq(host.queue_boundary_action(player, 2, func() -> void:
		witness.unused = host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id)
		assert_not_null(witness.unused)
		assert_null(host.call(&"prepare_weapon_rebind", player, sword.action_definitions, sword.normal_action_id))
	), &"")
	assert_eq(host.queue_boundary_action(player, 3, func() -> void:
		assert_false(bool(host.call(&"commit_weapon_rebind", player, witness.unused)))
	), &"")
	host.step()
	assert_eq(host.snapshot().find(player).attack_range, 300.0)
	assert_true(host.start(2, ValidationResult.new(), 10, &"char_1"))
	var stock := host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER,
		Vector2.ZERO, 1), ValidationResult.new())
	assert_eq(host.queue_boundary_action(stock, 4, func() -> void:
		assert_false(bool(host.call(&"can_prepare_weapon_rebind", stock)))
		assert_false(bool(host.call(&"commit_weapon_rebind", stock, witness.unused)))
		assert_null(host.call(&"prepare_weapon_rebind", stock, sword.action_definitions, sword.normal_action_id))
	), &"")
	host.step()
	host.stop()
