extends GutTest
## Quarry Colossus: slam telegraph and radius, Exposed window, Shield Wall and death cleanup
## (WORLD_AND_LOOT 3.3).

const Rig = preload("res://tests/integration/V101_LOOP_BOSSES/boss_rig.gd")
const SLAM := &"v101_quarry_colossus_slam"
const WIDE := &"v101_quarry_colossus_slam_wide"

var rig: Rig


func before_each() -> void:
	rig = Rig.new(&"area_03")
	rig.start_fight()


func after_each() -> void:
	assert_eq(rig.errors, PackedStringArray())
	rig.dispose()


## Damage a 1000 pre-DEF front hit would deal now, on a detached probe of the boss state.
func _front_hit() -> int:
	var state := rig.boss_state()
	var entry := rig.session.snapshot().find(rig.boss())
	var before := state.hp()
	var request := DamageRequest.create_v101(rig.player, rig.boss(), StatBlock.create(1, 0, 0),
		DamageRequest.PHYSICAL, 10000)
	request.pre_defense_amount = 1000
	request.victim_position = entry.actor.position
	request.victim_facing = rig.session.host().actor_facing(rig.boss())
	request.source_position = entry.actor.position + request.victim_facing * 50.0
	var damage := state.apply_damage(request).damage
	state.heal(before - state.hp())
	return damage


func test_row_slam_telegraph_and_exposed_window() -> void:
	var state := rig.boss_state()
	assert_eq([state.max_hp(), state.final_stats().physical_atk, state.final_stats().physical_def,
		state.final_stats().magic_def], [9500, 90, 12, 6])
	# The first slam (tick 360) lands while the boss still walks in, 120 units out: a miss.
	rig.run(723)
	var starts := rig.of_type(SimEvent.ACTION_STARTED, SLAM)
	assert_eq(starts.size(), 2)
	assert_between(starts[0].tick, 360, 363)
	assert_eq(rig.of_type(SimEvent.ATTACK_HIT, SLAM).size(), 0)
	var start := starts[1]
	assert_between(start.tick, 720, 723)
	assert_eq(start.area_impact_tick - start.area_warning_tick, 60)
	assert_eq([start.area_shape.radius, start.area_shape.offsets.size()], [110.0, 0])
	# DEF 12 then 40% frontal reduction.
	assert_eq(_front_hit(), 592)
	rig.run(start.area_impact_tick - rig.session.host().tick() + 1)
	var hits := rig.of_type(SimEvent.ATTACK_HIT, SLAM)
	assert_eq(hits.map(func(e: SimEvent) -> int: return e.applied_damage), [180], "200% of 90 PATK")
	assert_eq(_front_hit(), 988, "no frontal reduction while exposed")
	assert_eq(rig.session.host().get("_combatants")[rig.boss().actor_id].damage_taken_bps, 12500)
	rig.run(119)
	assert_eq(rig.session.host().get("_combatants")[rig.boss().actor_id].damage_taken_bps, 12500)
	rig.run(1)
	assert_eq(rig.session.host().get("_combatants")[rig.boss().actor_id].damage_taken_bps, 10000)
	assert_eq(_front_hit(), 592)


func test_shield_wall_lasts_while_a_summoned_shieldbearer_lives() -> void:
	rig.wound(5000)
	rig.run(2)
	var adds := rig.enemies(&"shieldbearer")
	assert_eq(adds.size(), 2)
	# Area 03 Shieldbearer at wave 20: 330 HP +76%.
	assert_eq(adds[0].actor.max_hp, 580)
	assert_eq(_front_hit(), 296, "70% wall")
	rig.session.host().remove_actor(adds[0].actor.actor)
	rig.run(2)
	assert_eq(_front_hit(), 296)
	rig.session.host().remove_actor(adds[1].actor.actor)
	rig.run(2)
	assert_eq(_front_hit(), 592)


func test_last_phase_widens_the_slam_and_death_cancels_a_pending_one() -> void:
	rig.wound(1500)
	rig.run(302)
	var starts := rig.of_type(SimEvent.ACTION_STARTED, WIDE)
	assert_eq(starts.size(), 1)
	assert_eq(starts[0].area_shape.radius, 140.0)
	rig.wound(0)
	rig.run(120)
	assert_eq(rig.of_type(SimEvent.ATTACK_HIT, WIDE).size(), 0)
	assert_eq(rig.session.host().actor_count(Combatant.Team.ENEMY), 0)
	assert_not_null(rig.director.run.completed_event())


func test_turns_at_sixty_degrees_per_second() -> void:
	var combatant: Combatant = rig.session.host().get("_combatants")[rig.boss().actor_id]
	assert_almost_eq(combatant.turn_cap_radians, deg_to_rad(1.0), 0.000001)
