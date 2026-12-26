extends GutTest

const BossRig := preload("res://tests/integration/V101_LOOP_BOSSES/boss_rig.gd")
const HEAT := &"v101_gearwright_overheat"
const TURRET := &"turret"
const TURRET_ID := &"w21c0s99"

var rig: BossRig


func after_each() -> void:
	if rig != null:
		assert_eq(rig.errors, PackedStringArray())
		rig.dispose()
		rig = null


func _open() -> void:
	rig = BossRig.new(&"area_06", 11)
	for index: int in 900:
		rig.step()
		if rig.enemies(TURRET).size() >= 2:
			break
	assert_eq(rig.enemies(TURRET).size(), 2)


func _kill(victim: ActorRef) -> void:
	var state := rig.session.host().actor_state(victim)
	var damage := DamageRequest.create_v101(rig.player, victim, StatBlock.create(1, 0, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	damage.pre_defense_amount = state.hp() + state.combat_stats().physical_def
	assert_true(state.apply_damage(damage).killed)


func _wait_for_overheat_start() -> SimEvent:
	for index: int in 900:
		for event: SimEvent in rig.step().events:
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == HEAT:
				return event
	fail_test("Gearwright timed out before starting Overheat.")
	return null


func test_ordinary_turret_death_and_owned_despawn_do_not_bank_an_opening() -> void:
	_open()
	var request := rig.session.make_request(TURRET_ID, TURRET)
	request.position = Vector2(140, 0)
	rig.session.enqueue_spawns([request])
	var ordinary := rig.session.spawner().actor_for(TURRET_ID)
	assert_false(ordinary.is_none())
	if ordinary.is_none() or rig.enemies(TURRET).size() < 2:
		return
	var deployed := rig.enemies(TURRET)[0].actor.actor
	assert_false(deployed.equals(ordinary))
	_kill(ordinary)
	assert_true(rig.session.host().remove_actor(deployed))
	var step := rig.step()
	assert_true(step.events.any(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTOR_DIED and event.actor.equals(ordinary)))
	assert_false(step.events.any(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTOR_DIED and event.actor.equals(deployed)))
	assert_false(rig.director.boss_driver.exposure_bonus_ready())


func test_two_deaths_on_release_grant_only_one_opening_and_replay_cannot_bank_again() -> void:
	_open()
	rig.wound(5500)
	var warning := _wait_for_overheat_start()
	if warning == null:
		return
	var driver := rig.director.boss_driver
	var host := rig.session.host()
	var spawner := rig.session.spawner()
	rig.run(warning.area_impact_tick - host.tick())
	assert_false(driver.exposure_bonus_ready())
	var turrets := rig.enemies(TURRET)
	assert_gte(turrets.size(), 2)
	if turrets.size() < 2:
		return
	for turret: CombatantSnapshot in turrets.slice(0, 2):
		_kill(turret.actor.actor)
	var release := rig.step()
	assert_eq(release.tick, warning.area_impact_tick)
	assert_eq(rig.of_type(SimEvent.AREA_UTILITY_RELEASED, HEAT).size(), 1)
	assert_eq(driver.exposed_remaining(host.tick()), 210)
	assert_false(driver.exposure_bonus_ready())
	driver.step(host, release, rig.player, 21, spawner.actor_for, spawner.pending_ids())
	assert_false(driver.exposure_bonus_ready(), "Replaying the same owned deaths cannot restore spent credit.")
	assert_eq(driver.exposed_remaining(host.tick()), 210, "Replaying the release cannot shorten its window.")
	var next_warning := _wait_for_overheat_start()
	if next_warning == null:
		return
	rig.run(next_warning.area_impact_tick + 1 - host.tick())
	assert_eq(driver.exposed_remaining(host.tick()), 150, "Bonus credit cannot stack or persist after consumption.")


func test_pending_credit_is_cleared_when_a_player_death_tears_down_the_attempt() -> void:
	_open()
	if rig.enemies(TURRET).is_empty():
		return
	_kill(rig.enemies(TURRET)[0].actor.actor)
	rig.step()
	assert_true(rig.director.boss_driver.exposure_bonus_ready())
	_kill(rig.player)
	rig.step()
	assert_true(rig.director.is_failed())
	assert_false(rig.director.boss_driver.exposure_bonus_ready())
	assert_eq(rig.session.spawner().pending_count(), 0)
	assert_eq(rig.session.host().actor_count(Combatant.Team.ENEMY), 0)
