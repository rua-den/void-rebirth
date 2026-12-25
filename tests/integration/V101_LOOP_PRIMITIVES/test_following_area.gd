extends "res://tests/unit/V101_LOOP_BRAWLER/brawler_case.gd"
## V101-D79: later impacts of a flagged class area are placed again on their own tick, on the
## caster's position after movement. Mockup actors only; the skill rows are the authored ones.

const FAR: Vector2 = Vector2(2000, 2000)
const FLAGGED: Array[StringName] = [&"brawler_hundred_fists", &"brawler_rising_dragon",
	&"brawler_rend", &"warrior_whirl", &"wizard_arcane_barrage", &"wizard_tome_storm",
	&"archer_volley", &"assassin_crescent_flurry", &"assassin_death_lotus"]

var _sequence: int = 0
var _walk: Vector2 = Vector2.INF
var _walk_from: int = 0


func before_each() -> void:
	_sequence = 0
	_walk = Vector2.INF


## A hero of the live class profile, so it walks at the real speed, holding `action`.
func _arm(action: ActionDef, positions: Array[Vector2], foe_hp: Array = [],
		class_id: StringName = &"brawler") -> void:
	after_each()
	_sequence = 0
	host = SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 7, &"char_1", true))
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, V101W2PlaytestPolicy.stat_profile(class_id), 31,
		[_normal(&"strike", action.origin_family_id), action], &"fixture")
	foes = []
	for i: int in positions.size():
		var base := StatBlock.create(5000 if foe_hp.is_empty() else foe_hp[i], 1, 0)
		base.physical_def = 2
		base.attack_speed = StatRegistry.BPS
		base.cast_speed = StatRegistry.BPS
		base.projectile_speed = StatRegistry.BPS
		foes.append(_spawn(Combatant.Team.ENEMY, positions[i], ClassStatProfile.create(&"fixture", &"w4",
			base, StatBlock.new()), 1, [_normal(&"claw", &"claw")], &"fixture"))
	var ids: Array[StringName] = [action.action_id]
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, ids, action.resource_id,
		V101ClassCatalog.RESOURCE_CAPACITY_X100, action.resource_cost, 0, 30))


func _next() -> int:
	_sequence += 1
	return _sequence


func _skill(id: StringName) -> ActionDef:
	var profession := V101SkillCatalog.find(id).class_id
	var families := {&"warrior": &"sword", &"brawler": &"gloves", &"wizard": &"wand",
		&"archer": &"slingshot", &"assassin": &"dagger"}
	var out := ClassSkillCompiler.compile(profession, id, 1, families[profession])
	assert_true(out.accepted, out.reason)
	return out.action


func _walk_to(point: Vector2, from_tick: int) -> void:
	_walk = point
	_walk_from = from_tick


func _hero_at() -> Vector2:
	return host._combatants[hero.actor_id].position


## One tick of the cast; `tick` counts from the accepted start.
func _tick(tick: int) -> StepResult:
	if _walk.is_finite() and tick >= _walk_from:
		assert_eq(host.submit_move(MoveIntent.toward_point(_next(), hero, _walk, 30.0)), &"")
	return host.step()


func _start(action: ActionDef) -> void:
	assert_eq(host.submit_attack(AttackIntent.create(_next(), hero, foes[0], action.action_id)), &"")
	var started := _tick(0).events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_STARTED)
	assert_eq(started.size(), 1)


## [tick from start, foe index, damage] for every hit from tick `from` to `to`.
func _hits(from: int, to: int, events: Array = []) -> Array:
	var out: Array = []
	for tick: int in range(from, to + 1):
		for event: SimEvent in _tick(tick).events:
			events.append(event)
			if event.type != SimEvent.ATTACK_HIT:
				continue
			for i: int in foes.size():
				if event.other_actor.equals(foes[i]):
					out.append([tick, i, event.amount])
	return out


func _ticks_of(hits: Array, foe: int = -1) -> Array:
	return hits.filter(func(hit: Array) -> bool: return foe < 0 or hit[1] == foe).map(
		func(hit: Array) -> int: return hit[0])


func test_exactly_the_nine_decided_rows_carry_the_flag() -> void:
	var flagged: Array = V101SkillCombatCatalog.DEFINITIONS.keys().filter(func(id: StringName) -> bool:
		return V101SkillCombatCatalog.definition(id).get("follow_caster", false))
	flagged.sort()
	var expected := FLAGGED.duplicate()
	expected.sort()
	assert_eq(flagged, Array(expected))
	for id: StringName in FLAGGED:
		assert_true(_skill(id).area_follows_caster, String(id))
		assert_true(_skill(id).duplicate_def().area_follows_caster, String(id))


func test_the_walking_premise_of_the_oracles() -> void:
	_arm(_skill(&"brawler_hundred_fists"), [FAR])
	_walk_to(Vector2(1000, 0), 0)
	_tick(0)
	assert_almost_eq(_hero_at(), Vector2(2, 0), Vector2(0.001, 0.001))
	_tick(1)
	assert_almost_eq(_hero_at(), Vector2(4, 0), Vector2(0.001, 0.001))


func test_a_still_target_takes_the_same_twelve_hits() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [FOE_AT])
	_start(def)
	var hits := _hits(1, 84)
	assert_eq(_ticks_of(hits), [6, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72])
	var frozen := def.duplicate_def()
	frozen.area_follows_caster = false
	_arm(frozen, [FOE_AT])
	_start(frozen)
	assert_eq(_hits(1, 84), hits, "same ticks and damage without the flag")


## The first target dies on impact 1; the next stands at 100 and the hero walks to it.
func test_hundred_fists_follows_the_hero_to_the_next_enemy() -> void:
	for flagged: bool in [true, false]:
		var def := _skill(&"brawler_hundred_fists")
		def.area_follows_caster = flagged
		_arm(def, [Vector2(30, 0), Vector2(100, 0)], [1, 5000])
		_start(def)
		var hits := _hits(1, 6)
		_walk_to(Vector2(100, 0), 7)
		hits.append_array(_hits(7, 84))
		assert_eq(_ticks_of(hits), [6, 42, 48, 54, 60, 66, 72] if flagged else [6], "flag %s" % flagged)


func test_whirl_follows_the_hero() -> void:
	for flagged: bool in [true, false]:
		var def := _skill(&"warrior_whirl")
		def.area_follows_caster = flagged
		_arm(def, [Vector2(30, 0), Vector2(120, 0)], [], &"warrior")
		_start(def)
		var hits := _hits(1, 10)
		assert_true(host.remove_actor(foes[0]))
		_walk_to(Vector2(120, 0), 11)
		hits.append_array(_hits(11, 42))
		assert_eq(_ticks_of(hits, 1), [30] if flagged else [], "flag %s" % flagged)


func test_a_living_original_in_reach_keeps_the_aim_over_a_nearer_enemy() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0), Vector2(-200, 0)])
	_start(def)
	_hits(1, 6)
	host._combatants[foes[1].actor_id].position = Vector2(-10, 0)
	assert_eq(_hits(7, 84).map(func(hit: Array) -> int: return hit[1]), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])


## A living original that left the reach is passed over for the nearest hostile inside it.
func test_an_original_out_of_reach_gives_way_to_the_nearest_in_reach() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0), FAR, FAR])
	_start(def)
	_hits(1, 6)
	host._combatants[foes[0].actor_id].position = Vector2(36, 0)
	host._combatants[foes[1].actor_id].position = Vector2(0, 25)
	host._combatants[foes[2].actor_id].position = Vector2(0, -20)
	assert_eq(_hits(7, 12).map(func(hit: Array) -> int: return hit[1]), [2])


func test_equally_near_enemies_go_to_the_lower_actor_id() -> void:
	for positions: Array in [[Vector2(0, 20), Vector2(0, -20)], [Vector2(0, -20), Vector2(0, 20)]]:
		var def := _skill(&"brawler_hundred_fists")
		_arm(def, [Vector2(30, 0), positions[0], positions[1]], [1, 5000, 5000])
		_start(def)
		# The lower id goes last in the host's table, so only the id rule can pick it.
		var lower: Combatant = host._combatants[foes[1].actor_id]
		host._combatants.erase(foes[1].actor_id)
		host._combatants[foes[1].actor_id] = lower
		var order: Array = host._combatants.keys()
		assert_gt(order.find(foes[1].actor_id), order.find(foes[2].actor_id))
		var hits := _hits(1, 84)
		assert_lt(foes[1].actor_id, foes[2].actor_id)
		assert_eq(hits.map(func(hit: Array) -> int: return hit[1]), [0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
			str(positions))


## Nobody in reach: the last aim stays, the impact hits nothing and the cast goes on.
func test_an_empty_impact_keeps_the_aim_and_the_cast() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0), FAR], [1, 5000])
	_start(def)
	var events: Array = []
	assert_eq(_ticks_of(_hits(1, 23, events)), [6])
	host._combatants[foes[1].actor_id].position = Vector2(0, 20)
	assert_eq(_ticks_of(_hits(24, 29, events)), [24])
	host._combatants[foes[1].actor_id].position = FAR
	assert_eq(_hits(30, 35, events), [])
	var parent := host._scheduler.active_snapshot(hero)
	assert_eq(parent.area_telegraph.get_shape().facing, Vector2.DOWN, "the last aim")
	host._combatants[foes[1].actor_id].position = Vector2(0, 20)
	assert_eq(_ticks_of(_hits(36, 84, events)), [36, 42, 48, 54, 60, 66, 72])
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_CANCELLED or event.type == SimEvent.ACTION_MISSED), [])


## V101-D55: a Stun drops the impacts still owed, following or not.
func test_a_stunned_caster_stops_a_following_cast() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0)])
	_start(def)
	assert_eq(_ticks_of(_hits(1, 14)), [6, 12])
	host._scheduler.stun(hero, host.tick() + 5)
	var events: Array = []
	assert_eq(_hits(15, 84, events), [])
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTION_CANCELLED).size(), 1)
	assert_null(host._scheduler.active_snapshot(hero))


func test_a_killed_caster_ends_a_following_cast_without_an_error() -> void:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0), Vector2(100, 0)])
	_start(def)
	assert_eq(_ticks_of(_hits(1, 14)), [6, 12])
	host._combatants[hero.actor_id].state._hp = 0
	var events: Array = []
	assert_eq(_hits(15, 84, events), [])
	assert_eq(events.filter(func(event: SimEvent) -> bool:
		return event.type == SimEvent.ACTOR_DIED and event.actor.equals(hero)).size(), 1)
	assert_eq(events.filter(func(event: SimEvent) -> bool: return event.type == SimEvent.ACTION_MISSED), [])
	assert_null(host.actor_state(hero))


## A circle has no aim to publish; its cue only moves.
func test_an_unaimed_following_shape_publishes_no_facing() -> void:
	var def := _skill(&"warrior_whirl")
	_arm(def, [FOE_AT], [], &"warrior")
	_start(def)
	var events: Array = []
	assert_eq(_hits(1, 42, events).size(), 3)
	for event: SimEvent in events:
		if event.type != SimEvent.ATTACK_HIT:
			continue
		assert_true(event.area_follows_caster)
		assert_eq(event.area_facing, Vector2.ZERO)
	var published := StepResult.new()
	published.events.assign(events)
	for row: Dictionary in CombatVisualProjection.resolved_events(published):
		assert_false(row.has("area_facing"), str(row["type"]))


## The host publishes the flag, and the aim on the hits only; a frozen action publishes neither.
func test_published_facts() -> void:
	for flagged: bool in [true, false]:
		var def := _skill(&"brawler_hundred_fists")
		def.area_follows_caster = flagged
		_arm(def, [Vector2(0, 30)])
		assert_eq(host.submit_attack(AttackIntent.create(_next(), hero, foes[0], def.action_id)), &"")
		var events: Array = _tick(0).events
		_hits(1, 6, events)
		for event: SimEvent in events:
			assert_eq(event.area_follows_caster, flagged)
			assert_eq(event.area_facing, Vector2.DOWN if flagged and event.type == SimEvent.ATTACK_HIT
				else Vector2.ZERO)


func test_the_flag_is_refused_without_a_class_caster_area_with_two_impacts() -> void:
	var good := _skill(&"brawler_rend")
	assert_true(good.validate().is_valid(), good.validate().summary())
	var changes: Dictionary = {
		"weapon active": func(def: ActionDef) -> void:
			def.category = ActionDef.WEAPON_ACTIVE
			def.resource_id = &""
			def.resource_cost = 0,
		"centred on the target": func(def: ActionDef) -> void: def.area_center_source = false,
		"one impact": func(def: ActionDef) -> void: def.impact_offsets.clear(),
		"no area": func(def: ActionDef) -> void:
			def.area_shape = null
			def.area_center_source = false
			def.area_max_targets = 0
			def.impact_offsets.clear(),
	}
	for label: String in changes:
		var def := good.duplicate_def()
		changes[label].call(def)
		var with_flag := def.validate().summary()
		assert_true(with_flag.contains("area_follows_caster"), label + ": " + with_flag)
		def.area_follows_caster = false
		assert_false(def.validate().summary().contains("area_follows_caster"), label)


## A row with the key and no code: the key is optional, false by default and a bool.
func test_a_data_only_following_variant() -> void:
	var node := SkillNodeDef.active(&"fixture_variant", &"warrior", &"berserker", 1, &"saber",
		&"rage", 1500, 90)
	var row := V101SkillCombatCatalog.definition(&"warrior_rending_slash")
	row["shape"] = {"kind": ImpactShape.Kind.LINE, "range_units": 60.0, "width": 10.0}
	row["impacts"] = [6, 12]
	var plain := ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword")
	assert_false(plain.action.area_follows_caster)
	row["follow_caster"] = 1
	assert_eq(ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword").reason,
		ClassSkillCompiler.INVALID_DEFINITION)
	row["follow_caster"] = true
	var def := ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword").action
	assert_true(def.area_follows_caster)
	_arm(def, [Vector2(40, 0), Vector2(1000, 0)], [], &"warrior")
	_start(def)
	_hits(1, 6)
	host._combatants[hero.actor_id].position = Vector2(1000, -50)
	assert_eq(_hits(7, 12).map(func(hit: Array) -> Array: return [hit[0], hit[1]]), [[12, 1]],
		"the line left from the new position, aimed at the enemy there")
	row["impacts"] = [6]
	assert_eq(ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword").reason,
		ClassSkillCompiler.INVALID_DEFINITION, "one impact cannot follow")


func test_traces_are_identical_at_every_playback_speed() -> void:
	var baseline := _trace(1, 60)
	assert_gt(baseline.size(), 6)
	for scale: int in [1, 2, 3, 4]:
		for fps: int in [30, 60, 120]:
			assert_eq(_trace(scale, fps), baseline, "%dx at %d fps" % [scale, fps])


## A walking cast with a lost first target, advanced by the real clock accumulator.
func _trace(scale: int, fps: int) -> Array:
	var def := _skill(&"brawler_hundred_fists")
	_arm(def, [Vector2(30, 0), Vector2(100, 0), Vector2(90, 30)], [1, 5000, 5000])
	assert_eq(host.submit_attack(AttackIntent.create(_next(), hero, foes[0], def.action_id)), &"")
	_walk_to(Vector2(100, 0), 7)
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(scale, true))
	var trace: Array = []
	var steps := 0
	while steps < 90:
		for i: int in clock.advance(1.0 / float(fps)):
			if steps >= 90:
				break
			for event: SimEvent in _tick(steps).events:
				if event.type == SimEvent.ATTACK_HIT:
					trace.append([event.tick, event.other_actor.actor_id, event.applied_damage,
						event.impact_index, event.area_facing, _hero_at()])
			steps += 1
	return trace
