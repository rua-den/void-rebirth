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


func _start_ticks(rig: Rig, source: ActorRef) -> Array[int]:
	var ticks: Array[int] = []
	for event: SimEvent in rig.events:
		if event.type == SimEvent.ACTION_STARTED and event.actor.equals(source):
			ticks.append(event.tick)
	return ticks


func test_inside_120_retreats_sixty_ticks_fires_then_resumes_band() -> void:
	var setup := _setup(Vector2(100, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(60)
	assert_null(rig.first(SimEvent.ACTION_STARTED, enemy), "no fire while retreating")
	assert_almost_eq(rig.position_of(enemy).x, 155.0, 0.01, "60 ticks at 55 u/s")
	rig.step()
	assert_eq(rig.first(SimEvent.ACTION_STARTED, enemy).tick, 60)
	rig.run(30)
	assert_eq(rig.first(SimEvent.PROJECTILE_RELEASED, enemy).tick, 90)
	assert_almost_eq(rig.position_of(enemy).x, 155.0, 0.01, "stands through the forced shot")
	rig.run(30)
	assert_between(rig.position_of(enemy).x, 160.0, 161.0, "band movement resumes")


func test_closing_again_starts_a_new_episode() -> void:
	var setup := _setup(Vector2(100, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	rig.run(155)
	var entered := -1
	for i: int in 120:
		if entered < 0 and rig.position_of(enemy).distance_to(rig.position_of(rig.player)) < 120.0:
			entered = rig.host.tick()
		rig.move_player(rig.position_of(enemy) - Vector2(100, 0))
		rig.step()
	assert_gt(entered, 180)
	var starts := _start_ticks(rig, enemy)
	assert_eq(starts.size(), 3, "shots at 60, 150 (in band) and after the new episode")
	assert_eq(starts[2], entered + 60, "held for a new 60-tick episode although cooled down earlier")


func test_chased_spitter_never_stops_firing() -> void:
	var setup := _setup(Vector2(100, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	for i: int in 900:
		rig.move_player(rig.position_of(enemy) - Vector2(50, 0))
		rig.step()
	var starts := _start_ticks(rig, enemy)
	assert_gt(starts.size(), 5)
	for index: int in range(1, starts.size()):
		assert_between(starts[index] - starts[index - 1], 90, 152)


func test_leaving_range_during_windup_misses() -> void:
	var setup := _setup(Vector2(190, 0))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	for i: int in 31:
		rig.move_player(Vector2(-300, 0))
		rig.step()
	assert_eq(rig.first(SimEvent.ACTION_STARTED, enemy).tick, 0)
	assert_null(rig.first(SimEvent.PROJECTILE_RELEASED, enemy))
	var miss := rig.first(SimEvent.ACTION_MISSED, enemy)
	assert_not_null(miss)
	assert_eq([miss.tick, miss.miss_reason], [30, IntentRejection.OUT_OF_REACH])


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


func test_cornered_spitter_stays_inside_and_keeps_firing() -> void:
	var setup := _setup(Vector2(600, 330), Vector2(570, 310))
	var rig: Rig = setup[0]
	var enemy: ActorRef = setup[1]
	for i: int in 500:
		rig.step()
		var at := rig.position_of(enemy)
		assert_true(absf(at.x) <= 600.001 and absf(at.y) <= 330.001, str(at))
	var starts := _start_ticks(rig, enemy)
	assert_gt(starts.size(), 4)
	assert_true(starts[0] <= 60, "retreat limit bounds the delay")
	for index: int in range(1, starts.size()):
		assert_between(starts[index] - starts[index - 1], 90, 152)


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
