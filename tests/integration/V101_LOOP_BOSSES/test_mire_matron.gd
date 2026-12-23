extends GutTest
## Mire Matron: telegraph timing and shape, one hit per cast across circles, zone pulses,
## phases, adds, cadence and death cleanup (WORLD_AND_LOOT 3.2).

const Rig = preload("res://tests/integration/V101_LOOP_BOSSES/boss_rig.gd")
const LOB := &"v101_mire_matron_lob"
const LOB_FIVE := &"v101_mire_matron_lob_five"

var rig: Rig


func before_each() -> void:
	rig = Rig.new(&"area_02")
	rig.start_fight()


func after_each() -> void:
	assert_eq(rig.errors, PackedStringArray())
	rig.dispose()


func test_boss_row_and_first_lob_telegraph() -> void:
	var state := rig.boss_state()
	assert_eq([state.max_hp(), state.final_stats().physical_atk, state.final_stats().magic_atk,
		state.final_stats().physical_def, state.final_stats().magic_def], [4600, 40, 55, 6, 4])
	rig.run(400)
	var starts := rig.of_type(SimEvent.ACTION_STARTED, LOB)
	assert_eq(starts.size(), 1)
	var start := starts[0]
	assert_between(start.tick, 300, 303, "first cast one interval after the boss appears")
	assert_eq(start.area_impact_tick - start.area_warning_tick, 45)
	var shape: ImpactShape = start.area_shape
	assert_eq([shape.kind, shape.radius, shape.offsets],
		[ImpactShape.Kind.CIRCLE, 40.0, PackedVector2Array([Vector2.ZERO, Vector2(0, 60), Vector2(0, -60)])])
	assert_eq(shape.center, Vector2.ZERO, "aimed at the player's position")


func test_lob_hits_once_per_cast_and_leaves_six_pulses() -> void:
	rig.run(302)
	var start := rig.of_type(SimEvent.ACTION_STARTED, LOB)[0]
	rig.run(45 + 200)
	var hits := rig.of_type(SimEvent.ATTACK_HIT, LOB)
	# 55 MATK x 140% = 77 on impact, then 15% = 8 every 30 ticks for 180 ticks.
	assert_eq(hits.map(func(e: SimEvent) -> int: return e.tick - start.area_impact_tick),
		[0, 30, 60, 90, 120, 150, 180])
	assert_eq(hits.map(func(e: SimEvent) -> int: return e.applied_damage), [77, 8, 8, 8, 8, 8, 8])


func test_phase_two_summons_four_spitters_once_and_speeds_the_lob() -> void:
	rig.wound(6000)
	rig.run(2)
	assert_eq(rig.director.boss_driver.phase(), 2)
	var adds := rig.enemies(&"spitter")
	assert_eq(adds.size(), 4)
	for add: CombatantSnapshot in adds:
		# Area 02 Spitter at wave 15: 66 HP +56%.
		assert_eq(add.actor.max_hp, 102)
	rig.wound(5000)
	rig.run(900)
	assert_eq(rig.enemies(&"spitter").size(), 4, "adds are summoned once")
	var starts := rig.of_type(SimEvent.ACTION_STARTED, LOB)
	assert_gt(starts.size(), 2)
	for index: int in range(1, starts.size()):
		assert_between(starts[index].tick - starts[index - 1].tick, 240, 244)


func test_one_hit_crossing_both_thresholds_enters_both_phases() -> void:
	rig.wound(2000)
	rig.run(2)
	assert_eq(rig.director.boss_driver.phase(), 3)
	assert_eq(rig.enemies(&"spitter").size(), 4)
	rig.run(600)
	assert_eq(rig.of_type(SimEvent.ACTION_STARTED, LOB).size(), 0)
	var five := rig.of_type(SimEvent.ACTION_STARTED, LOB_FIVE)
	assert_gt(five.size(), 0)
	assert_eq(five[0].area_shape.offsets.size(), 5)
	var swipes := rig.of_type(SimEvent.ACTION_STARTED, &"v101_mire_matron_attack")
	var last := swipes.size() - 1
	assert_gt(last, 1)
	assert_between(swipes[last].tick - swipes[last - 1].tick, 55, 100, "55-tick cadence, delayed only by a cast")
	assert_true(swipes.any(func(e: SimEvent) -> bool:
		var at := swipes.find(e)
		return at > 0 and e.tick - swipes[at - 1].tick == 55))


func test_death_cancels_puddles_clears_adds_and_completes_the_wave() -> void:
	rig.wound(6000)
	rig.run(302)
	var start := rig.of_type(SimEvent.ACTION_STARTED, LOB)[0]
	rig.run(start.area_impact_tick - rig.session.host().tick() + 2)
	var landed := rig.of_type(SimEvent.ATTACK_HIT, LOB).size()
	assert_eq(landed, 1)
	rig.wound(0)
	rig.step()
	assert_not_null(rig.director.run.completed_event(), "the boss death conquers the area")
	assert_eq(rig.session.host().actor_count(Combatant.Team.ENEMY), 0)
	rig.run(100)
	assert_eq(rig.of_type(SimEvent.ATTACK_HIT, LOB).size(), landed, "no pulse outlives the caster")


func test_retry_restores_full_hp_and_phase_one() -> void:
	rig.wound(2000)
	rig.run(2)
	var player_state := rig.session.host().actor_state(rig.player)
	var request := DamageRequest.create_v101(rig.boss(), rig.player, StatBlock.create(1, 0, 0),
		DamageRequest.PHYSICAL, 10000)
	request.pre_defense_amount = player_state.hp()
	player_state.apply_damage(request)
	rig.step()
	assert_true(rig.director.is_failed())
	assert_eq(rig.session.host().actor_count(Combatant.Team.ENEMY), 0)
	var diag := ValidationResult.new()
	var content := AreaRunContent.for_area(&"area_02")
	rig.director.detach()
	rig.session.start(2, 7, diag, &"rig", content.enemy_builder)
	var spawn := EnemyArchetypeContent.spawn(&"area_02", &"grunt", Vector2.ZERO, 1)
	spawn.team = Combatant.Team.PLAYER
	spawn.character_id = &"rig"
	rig.player = rig.session.register_player(spawn, null, diag)
	assert_true(rig.director.retry(rig.player), diag.summary())
	assert_false(rig.director.boss_driver.is_active())
	rig.start_fight()
	assert_eq([rig.director.boss_driver.phase(), rig.boss_state().hp()], [1, 4600])
	assert_eq(rig.enemies(&"spitter").size(), 0)


func test_soft_enrage_stacks_from_240_seconds_and_same_seed_is_identical() -> void:
	rig.run(14390)
	assert_eq(rig.boss_state().final_stats().magic_atk, 55)
	rig.run(20)
	assert_eq([rig.boss_state().final_stats().physical_atk, rig.boss_state().final_stats().magic_atk], [44, 60])
	rig.run(900)
	assert_eq([rig.boss_state().final_stats().physical_atk, rig.boss_state().final_stats().magic_atk], [48, 66])


func test_same_seed_same_trace_and_frame_chunking() -> void:
	var other := Rig.new(&"area_02")
	rig.director.boss_driver.reset()
	rig.dispose()
	rig = Rig.new(&"area_02")
	rig.run(900)
	# The other rig advances through the clock in uneven frames of 1..3 ticks.
	other.session.stepped.connect(func(result: StepResult) -> void: other.events.append_array(result.events))
	var frame := 0
	while other.session.host().tick() < 900:
		var ticks := 1 + frame % 3
		frame += 1
		other.session.clock().advance_frame(mini(ticks, 900 - other.session.host().tick()) / 60.0 + 0.000001)
	assert_eq(other.session.host().tick(), 900)
	assert_eq(other.trace(), rig.trace())
	other.dispose()
