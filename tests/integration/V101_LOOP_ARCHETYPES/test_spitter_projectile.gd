extends GutTest
## P1-WP04: Spitter = hold_range data + shared straight first-contact projectile.

const Rig := preload("res://tests/integration/V101_LOOP_ARCHETYPES/support_rig.gd")


func _spitter(rig: Rig, position: Vector2) -> ActorRef:
	var ref := rig.add(EnemyArchetypeContent.spawn(&"area_02", &"spitter", position, 1))
	assert_not_null(ref, rig.diag.summary())
	return ref


func _setup(spitter_at: Vector2, player_at := Vector2.ZERO) -> Array:
	var rig := Rig.new(player_at)
	var enemy := _spitter(rig, spitter_at)
	rig.control()
	return [rig, enemy]


func test_holds_band_then_magic_projectile_deals_matk_after_windup() -> void:
	var setup := _setup(Vector2(400, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(400)
	var distance := rig.position_of(enemy).distance_to(rig.position_of(rig.player))
	assert_between(distance, 160.0, 200.001)
	var started := rig.first(SimEvent.ACTION_STARTED, enemy)
	var released := rig.first(SimEvent.PROJECTILE_RELEASED, enemy)
	var hit := rig.first(SimEvent.ATTACK_HIT, enemy)
	assert_not_null(hit)
	assert_eq(released.tick - started.tick, 30)
	# 200 units minus radii (6 + 14) at 4 units per tick.
	assert_between(hit.tick - released.tick, 44, 46)
	assert_eq(hit.applied_damage, 16, "100% MATK against zero MDEF")
	assert_almost_eq(released.trajectory["origin"].distance_to(released.trajectory["endpoint"]), 260.0, 0.01)


func test_sidestep_misses_and_flight_ends_at_max_travel() -> void:
	var setup := _setup(Vector2(200, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(31)
	var released := rig.first(SimEvent.PROJECTILE_RELEASED, enemy)
	assert_not_null(released)
	for i: int in 70:
		rig.move_player(Vector2(0, 300))
		rig.step()
	var miss := rig.first(SimEvent.ACTION_MISSED, enemy)
	assert_not_null(miss)
	assert_eq(miss.miss_reason, ActionDelivery.FIRST_CONTACT_MISS)
	assert_eq(miss.tick - released.tick, 65, "260 units at 240 u/s")


func test_first_eligible_contact_takes_the_nearer_body() -> void:
	var rig := Rig.new(Vector2.ZERO)
	var enemy := _spitter(rig, Vector2(200, 0))
	rig.control()
	rig.step()
	var blocker := rig.add_player(Vector2(100, 0))
	rig.run(70)
	var hit := rig.first(SimEvent.ATTACK_HIT, enemy)
	assert_not_null(hit)
	assert_true(hit.other_actor.equals(blocker))


func test_inside_120_retreats_sixty_ticks_then_fires_anyway() -> void:
	var setup := _setup(Vector2(100, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(60)
	assert_null(rig.first(SimEvent.ACTION_STARTED, enemy), "no fire while retreating")
	assert_almost_eq(rig.position_of(enemy).x, 155.0, 0.01, "60 ticks at 55 u/s")
	rig.step()
	assert_eq(rig.first(SimEvent.ACTION_STARTED, enemy).tick, 60)
	rig.run(100)
	assert_almost_eq(rig.position_of(enemy).x, 155.0, 0.01, "stands after the limit")


func test_retreat_ends_once_band_is_restored() -> void:
	var setup := _setup(Vector2(119, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(60)
	var started := rig.first(SimEvent.ACTION_STARTED, enemy)
	assert_not_null(started)
	assert_between(started.tick, 44, 46, "41 units at 55 u/s")


func test_retreat_trigger_is_strictly_inside_120() -> void:
	var setup := _setup(Vector2(120, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.step()
	assert_eq(rig.first(SimEvent.ACTION_STARTED, enemy).tick, 0)
	assert_gt(rig.position_of(enemy).x, 120.0, "still returns toward the 160-200 band")


func test_arena_corner_stays_inside_and_still_fires() -> void:
	var setup := _setup(Vector2(600, 330), Vector2(570, 310))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	for i: int in 200:
		rig.step()
		var at := rig.position_of(enemy)
		assert_true(absf(at.x) <= 600.001 and absf(at.y) <= 330.001, str(at))
	var started := rig.first(SimEvent.ACTION_STARTED, enemy)
	assert_not_null(started)
	assert_true(started.tick <= 60, "retreat limit bounds the delay")


func test_repeated_runs_are_identical() -> void:
	var traces: Array[String] = []
	for attempt: int in 2:
		var rig := Rig.new(Vector2.ZERO)
		for position: Vector2 in [Vector2(90, 20), Vector2(-400, 10), Vector2(600, -330)]:
			_spitter(rig, position)
		rig.add(EnemyArchetypeContent.spawn(&"area_03", &"shieldbearer", Vector2(0, 250), 1))
		rig.control()
		for i: int in 600:
			rig.move_player(Vector2.from_angle(float(i / 60)) * 200.0)
			rig.step()
		traces.append(rig.trace())
		rig.host.stop()
	assert_eq(traces[0], traces[1])
	assert_true(traces[0].contains("attack_hit"))
