extends GutTest
## P1-WP02: N7 actor-facing stays deterministic and simulation-owned.

var _host: SimulationHost
var _diag: ValidationResult


func before_each() -> void:
	_host = SimulationHost.new()
	_diag = ValidationResult.new()
	assert_true(_host.start(1, _diag), _diag.summary())


func after_each() -> void:
	_host.stop()


func _add(profile_id: StringName, team: Combatant.Team, position: Vector2) -> ActorRef:
	var ref := _host.register_actor(ActorSpawn.from_fixture(profile_id, team, position), _diag)
	assert_not_null(ref, _diag.summary())
	return ref


func test_heading_is_normalized_and_zero_displacement_preserves_it() -> void:
	assert_eq(ActorFacing.normalized_or(Vector2(3, 4)), Vector2(0.6, 0.8))
	assert_eq(ActorFacing.from_displacement(Vector2.ZERO, Vector2.ZERO, Vector2.LEFT), Vector2.LEFT)
	assert_eq(ActorFacing.turn_toward(Vector2.RIGHT, Vector2.UP), Vector2.UP, "existing actors turn without a cap")
	assert_false(ActorFacing.from_behind(Vector2.ZERO, Vector2.RIGHT, Vector2(1, 0)), "front is not behind")
	assert_true(ActorFacing.from_behind(Vector2.ZERO, Vector2.RIGHT, Vector2(-1, 0)), "rear is behind")
	assert_false(ActorFacing.from_behind(Vector2.ZERO, Vector2.RIGHT, Vector2(0, 1)), "180-degree arc boundary is not behind")
	assert_false(ActorFacing.from_behind(Vector2.ZERO, Vector2.RIGHT, Vector2.ZERO), "coincident source is not behind")


func test_data_only_turn_rate_variants_are_deterministic() -> void:
	var sixty_degrees := deg_to_rad(60.0) / float(CombatConstants.TICK_RATE)
	var combatant := Combatant.new()
	combatant.facing = Vector2.RIGHT
	combatant.update_facing(Vector2.UP, sixty_degrees)
	var one_tick := combatant.facing
	assert_almost_eq(one_tick.angle_to(Vector2.RIGHT), sixty_degrees, 0.000001)
	var one_twenty_degrees := deg_to_rad(120.0) / float(CombatConstants.TICK_RATE)
	combatant.facing = Vector2.RIGHT
	combatant.update_facing(Vector2.UP, one_twenty_degrees)
	var two_ticks := combatant.facing
	assert_almost_eq(two_ticks.angle_to(Vector2.RIGHT), one_twenty_degrees, 0.000001)


func test_host_updates_from_last_accepted_move_and_leaves_idle_unchanged() -> void:
	var player := _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var enemy := _add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	assert_eq(_host.actor_facing(player), Vector2.RIGHT)
	assert_eq(_host.submit_move(MoveIntent.toward_point(1, player, Vector2(-100, 0), 0.0)), &"")
	_host.step()
	assert_eq(_host.actor_facing(player), Vector2.LEFT)
	_host.step()
	assert_eq(_host.actor_facing(player), Vector2.LEFT, "idle does not turn an actor")
	assert_true(enemy != null)


func test_accepted_attack_overwrites_movement_heading() -> void:
	var player := _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var enemy := _add(&"grunt", Combatant.Team.ENEMY, Vector2(49, 0))
	assert_eq(_host.submit_move(MoveIntent.toward_point(1, player, Vector2(-100, 0), 0.0)), &"")
	_host.step()
	assert_eq(_host.actor_facing(player), Vector2.LEFT)
	assert_eq(_host.submit_attack(AttackIntent.create(2, player, enemy)), &"")
	var result := _host.step()
	assert_eq(result.rejections.size(), 0)
	assert_eq(_host.actor_facing(player), Vector2.RIGHT, "accepted attack turns toward its target")


func test_rejected_inputs_do_not_change_heading() -> void:
	var player := _add(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO)
	var enemy := _add(&"grunt", Combatant.Team.ENEMY, Vector2(200, 0))
	assert_eq(_host.submit_move(MoveIntent.toward_point(1, player, Vector2(-100, 0), 0.0)), &"")
	_host.step()
	var before := _host.actor_facing(player)
	assert_eq(_host.submit_attack(AttackIntent.create(2, player, enemy)), &"")
	var result := _host.step()
	assert_eq(result.rejections.size(), 1)
	assert_eq(result.rejections[0].code, IntentRejection.OUT_OF_REACH)
	assert_eq(_host.actor_facing(player), before)


func test_fixed_step_cadence_produces_same_heading() -> void:
	for cadence: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 120.0]:
		var host := SimulationHost.new()
		var diag := ValidationResult.new()
		assert_true(host.start(1, diag), diag.summary())
		var player := host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO), diag)
		assert_not_null(player, diag.summary())
		assert_eq(host.submit_move(MoveIntent.toward_point(1, player, Vector2(-100, 0), 0.0)), &"")
		var adapter: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
		adapter.bind_host(host)
		var frames := 0
		while host.tick() < 4 and frames < 30:
			adapter.advance_frame(cadence)
			frames += 1
		assert_eq(host.tick(), 4)
		assert_eq(host.actor_facing(player), Vector2.LEFT)
		host.stop()


func test_typed_action_start_turns_only_for_accepted_action() -> void:
	_host.stop()
	_diag = ValidationResult.new()
	assert_true(_host.start(2, _diag, 9, &"char_1", true), _diag.summary())
	var player_spawn := _typed_spawn(Combatant.Team.PLAYER, Vector2.ZERO)
	var enemy_spawn := _typed_spawn(Combatant.Team.ENEMY, Vector2(-24, 0))
	var player := _host.register_actor(player_spawn, _diag)
	var enemy := _host.register_actor(enemy_spawn, _diag)
	assert_not_null(player, _diag.summary())
	assert_not_null(enemy, _diag.summary())
	assert_eq(_host.submit_attack(AttackIntent.create(1, player, enemy, &"not_bound")), IntentRejection.INVALID_PAYLOAD)
	assert_eq(_host.actor_facing(player), Vector2.RIGHT)
	assert_eq(_host.submit_attack(AttackIntent.create(2, player, enemy)), &"")
	assert_eq(_host.step().events[0].type, SimEvent.ACTION_STARTED)
	assert_eq(_host.actor_facing(player), Vector2.LEFT)


func _typed_spawn(team: Combatant.Team, position: Vector2) -> ActorSpawn:
	var base := StatBlock.create(300, 132, 32)
	base.move_speed = 120.0
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w1", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.character_id = &"char_1"
	spawn.team = team
	spawn.position = position
	var action := ActionDef.new()
	action.action_id = &"fixture_sword_normal"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 30.0
	action.windup_ticks = 12
	action.recovery_ticks = 18
	action.cooldown_ticks = 30
	action.coefficient_bps = 10000
	action.damage_channel = DamageRequest.PHYSICAL
	action.speed_channel = StatRegistry.ATTACK_SPEED
	action.cancel_windows = [Vector2i(5, 6)]
	action.cancel_successors = [ActionDef.NO_SUCCESSOR]
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	return spawn
