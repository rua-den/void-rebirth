extends GutTest
## F06 acceptance rows against SimulationHost with hand-registered actors (no F04/F05):
## targets/range/cooldown, center tolerance, retarget, death, stop/restart, ordering.
## Mage fixture: range 300, interval 75, attack 34; grunt radius 12, hp 40, defense 0.

const GRUNT_REACH: float = 312.0  # mage range 300 + grunt radius 12 (D15-d)

var h: F06Harness


func before_each() -> void:
	h = F06Harness.new()


func after_each() -> void:
	h.host.stop()


func _fresh(generation: int = 1) -> void:
	h.host.stop()
	h = F06Harness.new(generation)


func test_no_target_idles_at_center() -> void:
	var mage: ActorRef = h.add_mage()
	h.step(120)
	assert_eq(h.pos(mage), Vector2.ZERO)
	assert_eq(h.log.size(), 0)
	assert_eq(h.rejections.size(), 0)


func test_outside_reach_never_attacks_or_pursues() -> void:
	var mage: ActorRef = h.add_mage()
	var out: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(GRUNT_REACH + 0.01, 0))
	h.step(200)
	assert_eq(h.hit_ticks(mage).size(), 0)
	assert_eq(h.hp(out), 40)
	assert_eq(h.pos(mage), Vector2.ZERO, "no pursuit and no kiting")
	assert_eq(h.rejections.size(), 0, "no intent is emitted for an out-of-reach target")


func test_reach_boundary_inclusive_then_cooldown_cadence() -> void:
	var mage: ActorRef = h.add_mage()
	var target: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(GRUNT_REACH, 0))
	h.step(1)
	assert_eq(h.hit_ticks(mage), [0] as Array[int], "exactly at reach: first tick attack")
	assert_eq(h.hp(target), 6, "34 damage = max(1, 34 - 0)")
	h.step(74)
	assert_eq(h.hit_ticks(mage), [0] as Array[int], "cooldown 75 blocks ticks 1..74")
	h.step(1)
	assert_eq(h.hit_ticks(mage), [0, 75] as Array[int])
	assert_eq(h.hp(target), -1, "dead target removed")
	assert_eq(h.rejections.size(), 0, "no cooldown/reach rejections: controller never submits them")


func test_target_leaving_reach_by_removal_stops_attacks() -> void:
	var mage: ActorRef = h.add_mage()
	var target: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	h.step(1)
	assert_true(h.host.remove_actor(target))
	h.step(200)
	assert_eq(h.hit_ticks(mage), [0] as Array[int])
	assert_eq(h.rejections.size(), 0)


func test_retarget_nearest_after_death_without_moving() -> void:
	var mage: ActorRef = h.add_mage()
	var far: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(200, 0))  # id 2
	var near: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))  # id 3
	h.step(300)
	assert_eq(h.hit_ticks(mage), [0, 75, 150, 225] as Array[int])
	var targets: Array[int] = []
	for line: String in h.log:
		var parts: PackedStringArray = line.split(":")
		if parts[1] == "attack_hit":
			targets.append(int(parts[2].split(">")[1]))
	assert_eq(targets, [near.actor_id, near.actor_id, far.actor_id, far.actor_id] as Array[int])
	assert_eq(h.pos(mage), Vector2.ZERO)
	assert_eq(h.rejections.size(), 0)


func test_equal_distance_tie_goes_to_lowest_actor_id() -> void:
	var mage: ActorRef = h.add_mage()
	var first: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	h.add(&"grunt", Combatant.Team.ENEMY, Vector2(-100, 0))
	h.step(1)
	assert_eq(h.hp(first), 6)
	assert_eq(h.hit_ticks(mage), [0] as Array[int])


func test_within_tolerance_does_not_move_boundary_exact() -> void:
	var mage: ActorRef = h.add_mage(Vector2(30, 0))
	h.step(30)
	assert_eq(h.pos(mage), Vector2(30, 0), "|pos| == tolerance is within tolerance")
	_fresh(2)
	mage = h.add_mage(Vector2(0, -12))
	h.step(30)
	assert_eq(h.pos(mage), Vector2(0, -12), "inside tolerance: no drift to center")


func test_outside_tolerance_recovers_to_boundary_and_stops() -> void:
	var mage: ActorRef = h.add_mage(Vector2(100, 0))
	h.step(1)
	assert_almost_eq(h.pos(mage).x, 98.0, 0.0001, "120 units/s = 2 per tick")
	h.step(34)
	assert_almost_eq(h.pos(mage).x, 30.0, 0.01, "arrives at the tolerance boundary")
	var settled: Vector2 = h.pos(mage)
	h.step(60)
	assert_eq(h.pos(mage), settled, "stays once within tolerance")
	assert_eq(h.rejections.size(), 0, "sequences strictly increase; no duplicate rejections")


func test_slightly_outside_tolerance_recovers_without_overshoot() -> void:
	var mage: ActorRef = h.add_mage(Vector2(30.5, 0))
	h.step(1)
	assert_almost_eq(h.pos(mage).x, 30.0, 0.01)
	h.step(10)
	assert_almost_eq(h.pos(mage).x, 30.0, 0.01)


func test_recovery_and_attack_in_same_tick() -> void:
	var mage: ActorRef = h.add_mage(Vector2(100, 0))
	h.add(&"grunt", Combatant.Team.ENEMY, Vector2(400, 0))  # 300 away: in reach at tick 0
	h.step(100)
	assert_eq(h.hit_ticks(mage), [0] as Array[int], "attacked while recovering; later out of reach")
	assert_almost_eq(h.pos(mage).x, 30.0, 0.01)
	assert_eq(h.rejections.size(), 0)


func test_player_death_stops_all_intents() -> void:
	var mage: ActorRef = h.add_mage()
	for _i: int in 10:  # 10 brutes: 10 * (20 - 1) = 190 >= 180 HP on tick 0
		var brute: ActorRef = h.add(&"brute", Combatant.Team.ENEMY, Vector2(20, 0))
		h.host.add_source(F06Harness.EnemyAttackAll.new(brute))
	h.step(1)
	assert_eq(h.hp(mage), -1, "mage dead and removed on tick 0")
	assert_true(h.log.has("0:actor_died:%d>0:0" % mage.actor_id))
	h.step(200)
	assert_eq(h.rejection_codes_for(mage).size(), 0, "dead player issues no intents (no rejections either)")
	assert_eq(h.hit_ticks(mage), [0] as Array[int], "no attack after death")


func test_pause_and_stop_restart_are_safe() -> void:
	var mage: ActorRef = h.add_mage()
	h.add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	h.step(1)
	var paused: SimulationSnapshot = h.host.snapshot()
	var hp_paused: int = paused.actors[1].actor.hp
	assert_eq(hp_paused, 6)
	assert_eq(h.host.snapshot().tick, paused.tick, "no steps while paused: nothing advances")
	assert_eq(h.host.snapshot().actors[1].actor.hp, hp_paused)
	var old_controller: MageController = MageController.create(mage, Vector2.ZERO)
	h.host.stop()
	assert_false(h.host.step().ran, "stopped host runs nothing; no intents")
	var diag := ValidationResult.new()
	assert_true(h.host.start(2, diag))
	var gen2: ActorRef = h.add(&"mage", Combatant.Team.PLAYER, Vector2.ZERO)
	h.host.add_source(MageController.create(gen2, Vector2.ZERO))
	var target: ActorRef = h.add(&"grunt", Combatant.Team.ENEMY, Vector2(100, 0))
	var stale: IntentBatch = old_controller.produce(h.host.controller_query(), h.host.snapshot())
	assert_eq(stale.moves.size() + stale.attacks.size(), 0, "generation-1 controller emits nothing in generation 2")
	h.log.clear()
	h.rejections.clear()
	h.step(1)
	assert_eq(h.hit_ticks(gen2), [0] as Array[int], "restarted run attacks from tick 0")
	assert_eq(h.hp(target), 6)
	assert_eq(h.rejections.size(), 0)


func _scenario_log(mage_first: bool) -> Array[String]:
	_fresh(5 if mage_first else 6)
	var mage: ActorRef = h.add(&"mage", Combatant.Team.PLAYER, Vector2(40, 10))
	var enemies: Array[ActorRef] = []
	for position: Vector2 in [Vector2(60, 0), Vector2(0, 55), Vector2(-50, 20), Vector2(250, 100)]:
		enemies.append(h.add(&"grunt", Combatant.Team.ENEMY, position))
	var controller: MageController = MageController.create(mage, Vector2.ZERO)
	if mage_first:
		h.host.add_source(controller)
	for enemy: ActorRef in enemies:
		h.host.add_source(F06Harness.EnemyAttackAll.new(enemy))
	if not mage_first:
		h.host.add_source(controller)
	h.step(400)
	assert_eq(h.rejections.size(), 0)
	var out: Array[String] = h.log.duplicate()
	out.append("pos:%s" % [h.pos(mage)] if h.hp(mage) >= 0 else "pos:dead")
	return out


func test_controller_order_independent() -> void:
	var a: Array[String] = _scenario_log(true)
	var b: Array[String] = _scenario_log(false)
	assert_gt(a.size(), 4, "scenario produced combat")
	assert_eq(a, b)


func test_never_moves_beyond_tolerance_across_long_run() -> void:
	var mage: ActorRef = h.add_mage()
	h.add(&"swarmer", Combatant.Team.ENEMY, Vector2(300, 0))
	for _i: int in 600:
		h.step(1)
		if h.hp(mage) < 0:
			break
		assert_lte(h.pos(mage).length(), 30.0 + CombatConstants.EPS)
