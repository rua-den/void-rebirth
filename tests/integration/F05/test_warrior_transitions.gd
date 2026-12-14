extends GutTest
## F05-T02 transition fixtures, one per oracle row (D15-e/c/a/d, D11-b, D02). Expected values are
## derived by hand: Warrior speed 150 (2.5/tick), range 40, radius 14, attack 18, interval 40;
## grunt radius 12 (reach 52), hp 40, defense 0 (3 hits); patrol 220, leash 280, home 10.

var _rig: F05Rig


func after_each() -> void:
	if _rig != null:
		_rig.finish()


func test_no_target_returns_toward_center_and_stops_at_home_radius_without_attacking() -> void:
	_rig = F05Rig.make(Vector2(100, 0))
	_rig.run(36)  # (100 - 10) / 2.5 = 36 ticks
	assert_almost_eq(_rig.me().actor.position.x, 10.0, 0.0001)
	_rig.run(30)
	assert_almost_eq(_rig.me().actor.position.x, 10.0, 0.0001, "idle inside the home radius")
	assert_true(_rig.me().target.is_none())
	assert_eq(_rig.events_of(SimEvent.ATTACK_HIT).size(), 0)
	assert_eq(_rig.unexpected_rejections().size(), 0)


func test_target_exactly_at_leash_is_selected_and_pursuit_stops_at_patrol_bound() -> void:
	_rig = F05Rig.make()
	var enemy: ActorRef = _rig.add_enemy(&"grunt", Vector2(280, 0))  # |pos| == 220 + 60
	_rig.run(1)
	assert_true(_rig.me().target.equals(enemy), "selected exactly at the leash boundary")
	_rig.run(120)
	assert_almost_eq(_rig.me().actor.position.x, 220.0, 0.0001, "clamped to the patrol disc")
	assert_eq(_rig.events_of(SimEvent.ATTACK_HIT).size(), 0, "distance 60 > reach 52: leash and patrol stay distinct")
	assert_eq(_rig.unexpected_rejections().size(), 0)


func test_target_just_outside_leash_is_ignored() -> void:
	_rig = F05Rig.make()
	_rig.add_enemy(&"grunt", Vector2(280.5, 0))
	_rig.run(40)
	assert_true(_rig.me().target.is_none())
	assert_eq(_rig.me().actor.position, Vector2.ZERO)


func test_target_just_outside_reach_from_the_patrol_bound_is_never_attacked() -> void:
	_rig = F05Rig.make()
	_rig.add_enemy(&"grunt", Vector2(272.5, 0))  # inside the leash, distance 52.5 from the bound
	_rig.run(200)
	assert_eq(_rig.events_of(SimEvent.ATTACK_HIT).size(), 0)
	assert_almost_eq(_rig.me().actor.position.x, 220.0, 0.0001)


func test_target_exactly_at_reach_from_the_patrol_bound_is_attacked() -> void:
	_rig = F05Rig.make()
	var enemy: ActorRef = _rig.add_enemy(&"grunt", Vector2(272, 0))  # distance 52 == reach, inclusive
	var max_x: float = 0.0
	for index: int in 200:
		_rig.run(1)
		max_x = maxf(max_x, _rig.me().actor.position.x)
	assert_eq(_rig.hit_ticks_by(_rig.warrior).size(), 3)
	assert_null(_rig.snap(enemy), "killed and removed")
	assert_almost_eq(max_x, 220.0, 0.0001, "attacked from the patrol bound, never beyond it")


func test_target_removed_between_intent_and_resolution_gives_no_extra_hit_then_retargets() -> void:
	_rig = F05Rig.make()
	var near: ActorRef = _rig.add_enemy(&"grunt", Vector2(40, 0))  # already in reach: attack on tick 0
	var far: ActorRef = _rig.add_enemy(&"grunt", Vector2(-100, 0))
	var remover := F05RemoverSource.new()
	remover.victim = near
	remover.remove_actor_for_test = _rig.host.remove_actor
	remover.at_tick = 0
	_rig.host.add_source(remover)
	_rig.run(1)
	assert_eq(_rig.events_of(SimEvent.ATTACK_HIT).size(), 0, "no hit on the vanished target")
	var codes: Array[StringName] = []
	for rejection: IntentRejection in _rig.rejections:
		codes.append(rejection.code)
	assert_true(codes.has(IntentRejection.TARGET_MISSING), "F03 rejects the stale resolution")
	assert_eq(_rig.me().cooldown_ticks, 0, "failed validation keeps the cooldown (D15-c)")
	_rig.run(1)
	assert_true(_rig.me().target.equals(far), "next phase 1 retargets")


func test_equal_distance_tie_selects_lowest_actor_id_regardless_of_position_side() -> void:
	_rig = F05Rig.make()
	var low: ActorRef = _rig.add_enemy(&"grunt", Vector2(-100, 0))  # id 2
	_rig.add_enemy(&"grunt", Vector2(100, 0))  # id 3, same distance
	_rig.run(1)
	assert_true(_rig.me().target.equals(low))
	assert_eq(low.actor_id, 2)


func test_target_is_sticky_while_it_stays_eligible() -> void:
	_rig = F05Rig.make()
	var first: ActorRef = _rig.add_enemy(&"grunt", Vector2(150, 0))
	_rig.run(1)
	_rig.add_enemy(&"grunt", Vector2(60, 0))  # closer newcomer
	_rig.run(5)
	assert_true(_rig.me().target.equals(first))


func test_chained_kills_do_not_force_a_center_return() -> void:
	_rig = F05Rig.make()
	var a: ActorRef = _rig.add_enemy(&"grunt", Vector2(80, 0))
	var b: ActorRef = _rig.add_enemy(&"grunt", Vector2(150, 0))
	var c: ActorRef = _rig.add_enemy(&"grunt", Vector2(-100, 0))
	var first_death_tick: int = -1
	var x_after_first_death: float = INF
	for index: int in 400:
		_rig.run(1)
		var deaths: Array[int] = _rig.death_ids()
		if first_death_tick < 0 and deaths.size() == 1:
			first_death_tick = index
		if deaths.size() == 1:
			x_after_first_death = minf(x_after_first_death, _rig.me().actor.position.x)
	assert_gt(first_death_tick, 0)
	assert_eq(_rig.death_ids(), [a.actor_id, b.actor_id, c.actor_id] as Array[int])
	assert_gt(x_after_first_death, 27.9, "kept advancing to the next target instead of heading home")
	assert_eq(_rig.unexpected_rejections().size(), 0, "no rejection other than out-of-reach attack probes")
	assert_lt(_rig.me().actor.position.length(), 10.0 + 0.001, "returns home only when no target remains")


func test_player_death_with_queued_attack_stops_all_further_intents() -> void:
	_rig = F05Rig.make()
	var grunt: ActorRef = _rig.add_enemy(&"grunt", Vector2(30, 0))
	var aggressor := F05AggressorSource.new()
	aggressor.victim = _rig.warrior
	for index: int in 8:  # 8 wardens x (38 - 2) = 288 >= 220 on tick 0
		aggressor.attackers.append(_rig.add_enemy(&"hollow_warden", Vector2(20, 0)))
	_rig.host.add_source(aggressor)
	_rig.run(1)
	assert_null(_rig.me(), "player died in phase 4")
	assert_eq(_rig.hit_ticks_by(_rig.warrior), [0] as Array[int], "its queued attack resolved simultaneously (D11-b)")
	var grunt_hp: int = _rig.snap(grunt).actor.hp
	var batch: IntentBatch = _rig.controller.produce(_rig.host.controller_query(), _rig.host.snapshot())
	assert_eq(batch.moves.size() + batch.attacks.size(), 0)
	_rig.run(100)
	for rejection: IntentRejection in _rig.rejections:
		assert_false(rejection.actor.equals(_rig.warrior), "no intents attributed to the dead player")
	assert_eq(_rig.hit_ticks_by(_rig.warrior).size(), 1)
	assert_eq(_rig.snap(grunt).actor.hp, grunt_hp)


func test_pause_through_adapter_runs_no_controller_steps_and_no_catch_up() -> void:
	_rig = F05Rig.make()
	_rig.add_enemy(&"grunt", Vector2(100, 0))
	var adapter: SimulationClockAdapter = autofree(SimulationClockAdapter.new())
	adapter.bind_host(_rig.host)
	assert_eq(adapter.advance_frame(1.0 / 60.0), 1)
	var before: CombatantSnapshot = _rig.me()
	adapter.set_manual_pause(true)
	assert_eq(adapter.advance_frame(5.0), 0)
	adapter.notify_focus_lost()
	assert_eq(adapter.advance_frame(5.0), 0)
	var paused: CombatantSnapshot = _rig.me()
	assert_eq(paused.actor.position, before.actor.position)
	assert_eq(paused.cooldown_ticks, before.cooldown_ticks)
	assert_eq(_rig.host.tick(), 1)
	adapter.notify_focus_regained()
	adapter.set_manual_pause(false)
	assert_eq(adapter.advance_frame(1.0 / 60.0), 1, "exactly one step: no catch-up for the paused time")
	assert_eq(_rig.host.tick(), 2)


func test_stale_controller_emits_nothing_after_restart_and_new_one_works() -> void:
	_rig = F05Rig.make()
	_rig.add_enemy(&"grunt", Vector2(100, 0))
	var old_controller: WarriorController = _rig.controller
	var diag := ValidationResult.new()
	assert_true(_rig.host.start(2, diag), diag.summary())
	var new_warrior: ActorRef = _rig.host.register_actor(
		ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO), diag
	)
	_rig.host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0)), diag)
	var stale: IntentBatch = old_controller.produce(_rig.host.controller_query(), _rig.host.snapshot())
	assert_eq(stale.moves.size() + stale.attacks.size(), 0, "bound to generation 1")
	_rig.host.add_source(old_controller)
	_rig.host.step()
	assert_eq(_rig.host.snapshot().find(new_warrior).actor.position, Vector2.ZERO, "stale source never moves the new actor")
	_rig.host.add_source(WarriorController.create(new_warrior, Vector2.ZERO))
	_rig.host.step()
	assert_gt(_rig.host.snapshot().find(new_warrior).actor.position.x, 0.0)


func test_controller_is_order_independent_and_does_not_advance_combat() -> void:
	var order_a: Array = _two_warrior_run(false)
	var order_b: Array = _two_warrior_run(true)
	assert_eq(order_a, order_b)
	_rig = F05Rig.make(Vector2(100, 0))
	_rig.add_enemy(&"grunt", Vector2(150, 0))
	var tick_before: int = _rig.host.tick()
	var hp_before: int = _rig.me().actor.hp
	_rig.controller.produce(_rig.host.controller_query(), _rig.host.snapshot())
	assert_eq(_rig.host.tick(), tick_before)
	assert_eq(_rig.me().actor.hp, hp_before)
	assert_eq(_rig.me().actor.position, Vector2(100, 0))


func _two_warrior_run(reverse: bool) -> Array:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	host.start(1, diag)
	var w1: ActorRef = host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2(-50, 0)), diag)
	var w2: ActorRef = host.register_actor(ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2(50, 0)), diag)
	for x: float in [-120.0, 0.0, 130.0]:
		host.register_actor(ActorSpawn.from_fixture(&"grunt", Combatant.Team.ENEMY, Vector2(x, 20)), diag)
	var sources: Array[WarriorController] = [WarriorController.create(w1), WarriorController.create(w2)]
	if reverse:
		sources.reverse()
	for source: WarriorController in sources:
		host.add_source(source)
	var trace: Array = []
	for index: int in 300:
		host.step()
	for entry: CombatantSnapshot in host.snapshot().actors:
		trace.append([entry.actor.actor.actor_id, entry.actor.position, entry.actor.hp, entry.cooldown_ticks])
	host.stop()
	return trace


func test_enemy_walking_into_reach_of_a_closing_warrior_is_hit_on_the_first_legal_tick() -> void:
	_rig = F05Rig.make()
	var enemy: ActorRef = _rig.add_enemy(&"grunt", Vector2(129, 0))
	_add_walker(enemy)
	_rig.run(40)
	# After tick t's movement distance = 129 - 3.5 * (t + 1); <= 52 first at t = 21 (exactly 52).
	assert_eq(_rig.hit_ticks_by(_rig.warrior)[0], 21, "F03 sees post-movement positions of both actors")
	assert_eq(_rig.unexpected_rejections().size(), 0)


func test_enemy_walking_into_reach_of_a_warrior_clamped_at_the_bound_is_hit_on_the_first_legal_tick() -> void:
	_rig = F05Rig.make(Vector2(220, 0))
	var enemy: ActorRef = _rig.add_enemy(&"grunt", Vector2(279, 0))  # inside the leash
	_add_walker(enemy)
	_rig.run(20)
	# Warrior stays at 220; enemy closes 1/tick: distance 59 - (t + 1) <= 52 first at t = 6.
	assert_eq(_rig.hit_ticks_by(_rig.warrior)[0], 6)
	assert_almost_eq(_rig.me().actor.position.x, 220.0, 0.0001)
	assert_eq(_rig.unexpected_rejections().size(), 0)


func _add_walker(enemy: ActorRef) -> void:
	var walker := F05WalkerSource.new()
	walker.walker = enemy
	walker.destination_actor = _rig.warrior
	_rig.host.add_source(walker)
