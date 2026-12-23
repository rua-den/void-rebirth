extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D47 combat generation through the real host, delivery and HP authority.
## Regeneration is set to zero where a test isolates one gain.

const BEHIND := Vector2(30, 0)  # default facing is right, so the hero at the origin is behind
const FRONT := Vector2(-30, 0)


func _quiet(class_id: StringName, overrides: Dictionary = {}) -> Dictionary:
	var row := _row(class_id, {"regen_x100": 0})
	row.merge(overrides, true)
	return row


func test_warrior_gains_per_hit_dealt_and_taken_up_to_capacity() -> void:
	var foes := _open(_quiet(&"warrior"))
	_idle(1)
	assert_eq(_amount(), 0)
	_use(&"strike", foes[0])
	assert_eq(_amount(), 600)
	_struck_by(foes[0])
	assert_eq(_amount(), 1000)
	_use(&"shot", foes[0])
	_idle(10)
	assert_eq(_amount(), 1600, "No delivery filter: a projectile hit counts.")
	foes = _open(_quiet(&"warrior", {"initial_x100": 9500}))
	_use(&"strike", foes[0])
	assert_eq(_amount(), 10000)
	_use(&"strike", foes[0])
	assert_eq(_amount(), 10000)


func test_two_action_impacts_in_one_tick_each_count() -> void:
	var foes := _open(_quiet(&"warrior"))
	_use(&"shot", foes[0])
	_idle(5)
	assert_eq(_amount(), 0, "The arrow is still flying.")
	assert_eq(_hits(_use(&"strike", foes[0])), 2, "The arrow lands with the strike.")
	assert_eq(_amount(), 1200)


func test_two_hits_taken_in_one_tick_each_count() -> void:
	var foes := _open(_quiet(&"warrior"), [Vector2(30, 0), Vector2(-30, 0)])
	_submit(foes[0], hero, &"claw")
	_submit(foes[1], hero, &"claw")
	assert_eq(_hits(host.step()), 2)
	assert_eq(_amount(), 800)


func test_two_targets_in_one_impact_count_once() -> void:
	var foes := _open(_quiet(&"warrior"), [Vector2(30, 0), Vector2(40, 0)])
	_submit(hero, foes[0], &"wave")
	_idle(30)
	assert_eq(_amount(), 0, "The warning gives nothing.")
	assert_eq(_hits(host.step()), 2)
	assert_eq(_amount(), 600)


func test_each_impact_of_one_action_counts() -> void:
	var foes := _open(_quiet(&"warrior"))
	_use(&"flurry", foes[0])
	assert_eq(_amount(), 600)
	_idle(5)
	assert_eq(_amount(), 1200)


func test_missed_impact_gives_nothing() -> void:
	var foes := _open(_quiet(&"warrior"))
	_submit(hero, foes[0], &"shot")
	_idle(1)
	assert_true(host.remove_actor(foes[0]))
	_idle(30)
	assert_eq(_amount(), 0)


func test_archer_gains_on_projectile_hits_only() -> void:
	var foes := _open(_quiet(&"archer", {"initial_x100": 1000}))
	_use(&"strike", foes[0])
	assert_eq(_amount(), 1000, "Melee is filtered out.")
	_use(&"shot", foes[0])
	_idle(10)
	assert_eq(_amount(), 1200)


func test_archer_loses_half_once_per_tick_with_a_floored_loss() -> void:
	var foes := _open(_quiet(&"archer"), [Vector2(30, 0), Vector2(40, 0)])
	_submit(foes[0], hero, &"claw")
	_submit(foes[1], hero, &"claw")
	assert_eq(_hits(host.step()), 2)
	assert_eq(_amount(), 5000, "Two hits in one tick halve once.")
	_struck_by(foes[0])
	assert_eq(_amount(), 2500)
	foes = _open(_quiet(&"archer", {"initial_x100": 101}))
	_struck_by(foes[0])
	assert_eq(_amount(), 51, "floor(101 / 2) = 50 is lost.")
	foes = _open(_quiet(&"archer", {"initial_x100": 0}))
	_struck_by(foes[0])
	assert_eq(_amount(), 0)


func test_loss_applies_before_the_gains_of_the_same_tick() -> void:
	var foes := _open(_quiet(&"archer", {"initial_x100": 1000}))
	_submit(hero, foes[0], &"shot")
	_idle(6)
	_submit(foes[0], hero, &"claw")
	assert_eq(_hits(host.step()), 2, "Arrow and claw land in the same tick.")
	assert_eq(_amount(), 700, "1000 halves to 500, then gains 200.")


func test_wizard_gains_once_per_kill_from_any_hero_damage() -> void:
	var foes := _open(_quiet(&"wizard", {"initial_x100": 0}), [Vector2(30, 0), Vector2(40, 0)], 100)
	var tough := _foe(Vector2(50, 0))
	_use(&"strike", tough)
	assert_eq(_amount(), 0, "A hit that does not kill gives nothing.")
	_submit(hero, foes[0], &"wave")
	_idle(30)
	assert_eq(_hits(host.step()), 3)
	assert_eq(_amount(), 2000, "Two enemies die in one impact.")
	foes = _open(_quiet(&"wizard", {"initial_x100": 9500}), [Vector2(30, 0)], 100)
	_use(&"strike", foes[0])
	assert_eq(_amount(), 10000)


func test_class_active_kills_count_but_its_hits_do_not() -> void:
	var foes := _open(_quiet(&"wizard"), [Vector2(30, 0)], 100, 3000)
	_use(SKILL, foes[0])
	assert_eq(_amount(), 8000, "10000 - 3000 cost + 1000 kill.")
	foes = _open(_quiet(&"warrior", {"initial_x100": 3000}))
	assert_eq(_hits(_use(SKILL, foes[0])), 1)
	assert_eq(_amount(), 0)


func test_zone_pulses_give_no_hit_gain_but_their_kills_count() -> void:
	var foes := _open(_quiet(&"warrior"))
	_submit(hero, foes[0], &"field")
	var landed := 0
	for i: int in 70:
		landed += _hits(host.step())
	assert_eq(landed, 4, "Primary impact and three pulses.")
	assert_eq(_amount(), 600)
	foes = _open(_quiet(&"wizard", {"initial_x100": 0}), [Vector2(30, 0)], 150)
	_submit(hero, foes[0], &"field")
	_idle(70)
	assert_null(host.actor_state(foes[0]), "A pulse killed it.")
	assert_eq(_amount(), 1000)


func test_brawler_combo_needs_a_previous_melee_hit_within_60_ticks() -> void:
	var foes := _open(_quiet(&"brawler"))
	_use(&"strike", foes[0])  # tick 0
	assert_eq(_amount(), 0, "The first hit gives nothing.")
	_idle(59)
	_use(&"strike", foes[0])  # tick 60
	assert_eq(_amount(), 800, "Exactly 60 ticks later counts.")
	_idle(60)
	_use(&"strike", foes[0])  # tick 121
	assert_eq(_amount(), 800, "61 ticks breaks the chain.")
	_use(&"strike", foes[0])  # tick 122
	assert_eq(_amount(), 1600, "The late hit started a new chain.")


func test_brawler_projectile_hit_neither_gains_nor_extends_the_combo() -> void:
	var foes := _open(_quiet(&"brawler"))
	_use(&"strike", foes[0])
	_idle(39)
	_use(&"shot", foes[0])
	_idle(39)
	_use(&"strike", foes[0])
	assert_eq(_amount(), 0)


func test_brawler_combo_counts_one_area_melee_impact_once_per_tick() -> void:
	var foes := _open(_quiet(&"brawler", {"gain_delivery_kind": &""}), [Vector2(30, 0), Vector2(40, 0)])
	_submit(hero, foes[0], &"wave")
	_idle(31)
	assert_eq(_amount(), 0)
	_use(&"strike", foes[0])
	assert_eq(_amount(), 800)


func test_assassin_gains_only_from_behind() -> void:
	var row := _quiet(&"assassin", {"initial_x100": 0})
	for case: Array in [[BEHIND, 1500], [FRONT, 0], [Vector2(0, 30), 0], [Vector2(0, -30), 0],
			[Vector2(1, 30), 1500], [Vector2(-1, 30), 0]]:
		var foes := _open(row, [case[0]])
		assert_eq(_hits(_use(&"strike", foes[0])), 1)
		assert_eq(_amount(), int(case[1]), "victim at %s" % case[0])


func test_assassin_area_impact_counts_once_when_any_target_is_behind() -> void:
	var foes := _open(_quiet(&"assassin", {"initial_x100": 0}), [FRONT, BEHIND, Vector2(40, 0)])
	_submit(hero, foes[0], &"wave")
	_idle(30)
	assert_eq(_hits(host.step()), 3)
	assert_eq(_amount(), 1500)


func test_new_amount_is_spendable_from_the_next_tick() -> void:
	var foes := _open(_quiet(&"warrior", {"initial_x100": 2600}))
	_submit(foes[0], hero, &"claw")
	_submit(hero, foes[0], SKILL)
	var result := host.step()
	assert_true(_rejected(result, ClassActionState.INSUFFICIENT_RESOURCE), "Starts precede impacts.")
	assert_eq(_amount(), 3000)
	_use(SKILL, foes[0])
	assert_eq(_amount(), 0)


func test_mutual_kill_drops_the_pool_with_its_owner() -> void:
	var foes := _open(_quiet(&"warrior"))
	var doomed := _foe(Vector2(20, 0), 100)
	var wound := DamageRequest.create_v101(foes[0], hero, StatBlock.create(1000, 900, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(host.actor_state(hero).apply_damage(wound).accepted)
	_submit(doomed, hero, &"claw")
	_submit(hero, doomed, &"strike")
	assert_eq(_hits(host.step()), 2)
	assert_eq(_amount(), -1)


func test_pool_generates_once_per_tick_only_for_a_living_owner() -> void:
	var ids: Array[StringName] = []
	var pool := ClassActionState.create(&"rank_1", ids, &"rage", 10000, 0, 0, 30, _rule(_quiet(&"warrior")))
	var actors := {1: _body(1, Combatant.Team.PLAYER), 2: _body(2, Combatant.Team.ENEMY)}
	var outcome := _outcome(actors[1].actor(), actors[2].actor())
	pool.generate(5, actors[1], [outcome], actors)
	pool.generate(5, actors[1], [outcome], actors)
	assert_eq(pool.amount(), 600, "Once per tick.")
	outcome.mastery_secondary = true
	pool.generate(6, actors[1], [outcome], actors)
	assert_eq(pool.amount(), 600, "Mastery splash is not a counted hit.")
	outcome.mastery_secondary = false
	var owner: Combatant = actors[1]
	var lethal := DamageRequest.create_v101(actors[2].actor(), owner.actor(), StatBlock.create(1000, 900, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	assert_true(owner.state.apply_damage(lethal).killed)
	pool.generate(7, owner, [outcome], actors)
	assert_eq(pool.amount(), 600, "A dead owner gains nothing.")


func test_real_mastery_splash_adds_no_hit_but_its_kill_counts() -> void:
	for case: Array in [[_quiet(&"warrior"), 600], [_quiet(&"wizard", {"initial_x100": 0}), 1000]]:
		_start_host()
		var diag := ValidationResult.new()
		hero = host.register_actor(_master(diag), diag)
		assert_true(diag.is_valid(), diag.summary())
		var primary := _foe(Vector2(20, 0))
		var nearby := _foe(Vector2(30, 0), 5)
		var row: Dictionary = case[0]
		var ids: Array[StringName] = []
		assert_true(host.register_class_actions(hero, &"rank_1", ids, row.resource_id, row.capacity_x100,
			row.initial_x100, row.regen_x100, row.regen_interval_ticks, _rule(row)))
		_submit(hero, primary, &"")
		var splashed := 0
		for i: int in 60:
			for event: SimEvent in host.step().events:
				if event.type == SimEvent.ATTACK_HIT and event.mastery_secondary:
					splashed += 1
		assert_eq(splashed, 1)
		assert_null(host.actor_state(nearby), "The splash killed it.")
		assert_eq(_amount(), int(case[1]), String(row.resource_id))


## Real Base Sword content with mastery 8, the authored splash rank.
func _master(diag: ValidationResult) -> ActorSpawn:
	var allocation := AttributeAllocation.restore(8, &"base", AttributeAllocation.earned_for(8, &"base"),
		{&"str": 0, &"agi": 0, &"vit": 0, &"int": 0}, AttributeAllocation.earned_for(8, &"base"), diag)
	var spawn := ActorSpawn.new()
	spawn.profile = V101W1BattleContent.base_profile()
	spawn.level = 8
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = &"char_1"
	spawn.radius = 1.0
	spawn.action_definitions = V101W2PlaytestPolicy.actions_for_family(&"sword", diag)
	spawn.normal_action_id = spawn.action_definitions[0].action_id
	spawn.effective_primary = V101W2BaseWeaponContent.resolve_equipped_passive(
		&"sword", allocation, diag).primary_snapshot()
	spawn.w2_mastery = W2MasteryCombatStamp.create(&"sword", 8)
	return spawn


func _body(id: int, team: Combatant.Team) -> Combatant:
	var base := StatBlock.create(300, 100, 0)
	base.attack_speed = 10000
	base.cast_speed = 10000
	base.projectile_speed = 10000
	var diag := ValidationResult.new()
	var rows: Array[TypedStatContribution] = []
	var body := Combatant.new()
	body.state = ActorCombatState.create_v101(ActorRef.create(1, id),
		ClassStatProfile.create(&"fixture", &"w3", base, StatBlock.new()), 1, rows, diag)
	assert_true(diag.is_valid(), diag.summary())
	body.team = team
	return body


func _outcome(source: ActorRef, victim: ActorRef) -> ActionImpact:
	var release := ActionInstance.pending(source, victim, _action(&"strike"))
	release.sequence = 1
	release.source_stats = StatBlock.create(300, 100, 0)
	var impact := ActionImpact.create(release, 5)
	impact.damage = DamageResult.new()
	impact.damage.accepted = true
	impact.damage.applied = 100
	impact.damage.target = victim
	return impact


## The same scripted fight, driven by the shared accumulator at each playback speed.
func test_identical_amounts_at_every_playback_speed() -> void:
	var baseline: Array = _fight(1, 60)
	assert_gt(baseline.size(), 200)
	assert_true(baseline.any(func(row: Array) -> bool: return row[1] != baseline[0][1]))
	for scale: int in [1, 2, 3, 4]:
		for fps: int in [30, 60, 120]:
			assert_eq(_fight(scale, fps), baseline, "%dx at %d fps" % [scale, fps])


## [tick, warrior amount] after every one of the first 240 fixed steps.
func _fight(scale: int, fps: int) -> Array:
	var foes := _open(_row(&"warrior"), [Vector2(30, 0), Vector2(40, 0)], 1000, 1000)
	var script := {0: [hero, foes[0], &"strike"], 10: [foes[0], hero, &"claw"],
		20: [hero, foes[0], &"flurry"], 40: [hero, foes[0], &"wave"], 90: [hero, foes[1], SKILL],
		100: [hero, foes[1], &"shot"], 120: [hero, foes[0], &"field"], 200: [hero, foes[1], SLOW_SKILL]}
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(scale, true))
	var trace: Array = []
	while trace.size() < 240:
		for i: int in clock.advance(1.0 / float(fps)):
			if trace.size() >= 240:
				break
			if script.has(host.tick()):
				var order: Array = script[host.tick()]
				_submit(order[0], order[1], order[2])
			host.step()
			trace.append([host.tick(), _amount()])
	return trace
