extends "res://tests/unit/V101_LOOP_RESOURCE/resource_case.gd"
## V101-D73: a Haste may add resource to each normal impact that counts as a hit. Rampage and
## Feral Frenzy run on the live normal and weapon actions; the other cases are synthetic.

const RAMPAGE: StringName = &"warrior_rampage"
const FRENZY: StringName = &"brawler_feral_frenzy"
const BOOST: StringName = &"fixture_boost"
const PLAIN: StringName = &"fixture_plain"

var _loadout: V101W2PlaytestPolicy.BoundLoadout


## A live hero of `class_id` holding `skill`, a pool at exactly the cost with no regen, and one
## durable enemy. Returns the enemy.
func _open_live(class_id: StringName, family: StringName, skill: ActionDef) -> ActorRef:
	_start_host()
	var diag := ValidationResult.new()
	_loadout = V101W2PlaytestPolicy.create_reward_kit(diag).compile_loadout(family, 1,
		AttributeAllocation.new(), [], [], [], diag)
	var spawn := _loadout.player_spawn(&"char_1", 1, Vector2.ZERO)
	spawn.action_definitions.append(skill)
	hero = host.register_actor(spawn, diag)
	var enemy := V101W1BattleContent.enemy_spawn(&"grunt", Vector2(24.0, 0.0), 1)
	enemy.radius = 1.0
	enemy.profile.base.max_hp = 1000000
	var foe := host.register_actor(enemy, diag)
	assert_true(diag.is_valid(), diag.summary())
	var row := V101ClassCatalog.resource_row(class_id)
	row[&"initial_x100"] = skill.resource_cost
	row[&"regen_x100"] = 0
	var rule := ClassResourceRule.from_row(row)
	var ids: Array[StringName] = [skill.action_id]
	assert_true(host.register_class_actions(hero, &"rank_1", ids, rule.resource_id, rule.capacity_x100,
		rule.initial_x100, 0, rule.regen_interval_ticks, rule))
	return foe


## Submits `id` and runs until it is done; returns [impact, end] ticks from its start and the gain.
func _play(id: StringName, target: ActorRef) -> Array:
	var before := _amount()
	_submit(hero, target, id)
	var timing: Array = []
	var impact := -1
	var start := host.tick()
	for i: int in 80:
		for event: SimEvent in host.step().events:
			if event.type == SimEvent.ACTION_STARTED and event.action_def_id == id:
				timing = [event.release_tick - event.start_tick, event.end_tick - event.start_tick]
				start = event.start_tick
			elif event.type == SimEvent.ATTACK_HIT and event.action_def_id == id and impact < 0:
				impact = event.tick - start
		if not timing.is_empty() and host.tick() > start + timing[1]:
			break
	return [timing, _amount() - before]


func _skill(class_id: StringName, id: StringName, family: StringName, rank: int = 1) -> ActionDef:
	var out := ClassSkillCompiler.compile(class_id, id, rank, family)
	assert_true(out.accepted, out.reason)
	return out.action


func test_the_rows_of_both_skills_at_every_rank() -> void:
	var table: Dictionary = {
		RAMPAGE: [&"warrior", &"sword", [2500, 3000, 3500, 4000, 4500], 360, 300, 5000, 1200],
		FRENZY: [&"brawler", &"gloves", [3000, 3500, 4000, 4500, 5000], 300, 400, 4500, 1200],
	}
	for id: StringName in table:
		var row: Array = table[id]
		for rank: int in range(1, 6):
			var def := _skill(row[0], id, row[1], rank)
			var status := def.statuses[0]
			assert_eq([def.delivery_kind, def.windup_ticks, def.windup_ticks + def.recovery_ticks],
				[ActionDef.SELF, 6, 18], String(id))
			assert_eq([status.status_id, status.magnitude_bps, status.duration_ticks, status.normal_gain_x100],
				[StatusDef.HASTE, row[2][rank - 1], row[3], row[4]], "%s %d" % [id, rank])
			assert_eq([def.resource_cost, def.cooldown_ticks], [row[5], row[6]], String(id))
			assert_eq(def.duplicate_def().statuses[0].normal_gain_x100, row[4])


## Synergy raises a self-cast Haste with the branch family and never the gain.
func test_synergy_never_raises_the_gain() -> void:
	var saber := _skill(&"warrior", RAMPAGE, &"saber").statuses[0]
	assert_eq([saber.magnitude_bps, saber.normal_gain_x100], [2875, 300])
	var claws := _skill(&"brawler", FRENZY, &"claws").statuses[0]
	assert_eq([claws.magnitude_bps, claws.normal_gain_x100], [3450, 400])


func test_rampage_on_the_sword() -> void:
	var foe := _open_live(&"warrior", &"sword", _skill(&"warrior", RAMPAGE, &"sword"))
	var normal := _loadout.actions[0].action_id
	var active := _loadout.actions[1].action_id
	assert_eq(_play(normal, foe), [[12, 30], 600])
	assert_eq(_play(RAMPAGE, hero)[1], -5000)
	# The plan's "10 / 24" adds the unscaled ratio; windup and recovery are each rounded up.
	assert_eq(_play(normal, foe), [[10, 25], 900])
	assert_eq(_play(active, foe)[1], 600, "a weapon active earns no bonus")
	_idle(360)
	assert_eq(_play(normal, foe), [[12, 30], 600], "expired")


func test_feral_frenzy_on_the_gloves() -> void:
	var foe := _open_live(&"brawler", &"gloves", _skill(&"brawler", FRENZY, &"gloves"))
	var normal := _loadout.actions[0].action_id
	assert_eq(_play(FRENZY, hero)[1], -4500)
	assert_eq(_play(normal, foe), [[8, 26], 400], "first hit: the bonus needs no combo")
	_idle(10)
	assert_eq(_play(normal, foe), [[8, 26], 1200], "combo hit")
	_idle(300)
	assert_eq(_play(normal, foe), [[10, 33], 0], "expired, and the chain is broken")


func _boost(id: StringName, magnitude: int, duration: int, gain: int) -> ActionDef:
	var def := _action(id, ActionDef.CLASS_ACTIVE, ActionDef.SELF)
	def.coefficient_bps = 0
	def.range_units = 0.0
	def.resource_id = &"rage"
	def.resource_cost = 1
	def.statuses = [StatusDef.create(StatusDef.HASTE, magnitude, duration, false, gain)]
	return def


## A warrior pool without regen and synthetic normals: a plain one, a two-impact one, a
## two-target area and a burning one.
func _open_synthetic(boosts: Array[ActionDef], initial: int = 2) -> Array[ActorRef]:
	_start_host()
	var actions := _hero_actions(&"rage", 3000)
	var double := _action(&"double")
	double.impact_offsets = [0, 5]
	double.recovery_ticks = 6
	var sweep := _area(&"sweep", true)
	sweep.category = ActionDef.NORMAL
	var burning := _action(&"burning")
	burning.statuses = [StatusDef.create(StatusDef.BURN, 100, 90)]
	actions.append_array([double, sweep, burning] as Array[ActionDef])
	actions.append_array(boosts)
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000, actions)
	var foes: Array[ActorRef] = [_foe(Vector2(30, 0)), _foe(Vector2(40, 0))]
	var ids: Array[StringName] = []
	for boost: ActionDef in boosts:
		ids.append(boost.action_id)
	if boosts.is_empty():
		ids = [SKILL]
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"rage", 10000, initial, 0, 30,
		_rule(_row(&"warrior", {"regen_x100": 0, "initial_x100": initial}))))
	for boost: ActionDef in boosts:
		_submit(hero, hero, boost.action_id)
		_idle(3)
	return foes


func _gain(id: StringName, target: ActorRef, ticks: int) -> int:
	var before := _amount()
	_submit(hero, target, id)
	_idle(ticks)
	return _amount() - before


func test_the_bonus_is_paid_once_per_normal_impact() -> void:
	var foes := _open_synthetic([_boost(BOOST, 100, 2000, 300)])
	assert_eq(_gain(&"strike", foes[0], 2), 900)
	assert_eq(_gain(&"double", foes[0], 12), 1800, "two impacts")
	assert_eq(_gain(&"sweep", foes[0], 40), 900, "two targets, one impact")
	assert_eq(_gain(&"wave", foes[0], 40), 600, "weapon active")
	assert_eq(_gain(&"flurry", foes[0], 12), 1200, "two weapon impacts")


func test_damage_over_time_earns_nothing() -> void:
	var foes := _open_synthetic([_boost(BOOST, 100, 2000, 300)])
	assert_eq(_gain(&"burning", foes[0], 2), 900)
	assert_eq(_gain(&"strike", foes[1], 2), 900)
	var before := _amount()
	var hp := host.actor_state(foes[0]).hp()
	_idle(100)
	assert_lt(host.actor_state(foes[0]).hp(), hp, "it burned")
	assert_eq(_amount(), before)


func test_a_class_hit_earns_nothing() -> void:
	var foes := _open_synthetic([], 6000)
	var boost := ActorStatuses.new()
	boost.merge(StatusDef.create(StatusDef.HASTE, 100, 500, false, 300), 100, host.tick(), null, BOOST)
	host._statuses[hero.actor_id] = boost
	assert_eq(_gain(SKILL, foes[0], 3), -3000)
	assert_eq(_gain(&"strike", foes[0], 2), 900)


func test_the_bonus_stops_at_capacity() -> void:
	var foes := _open_synthetic([_boost(BOOST, 100, 2000, 300)], 9300)
	assert_eq(_amount(), 9299)
	assert_eq(_gain(&"strike", foes[0], 2), 701)
	assert_eq(_amount(), 10000)


## It ends with its own entry, although a stronger Haste without a gain stays.
func test_the_bonus_ends_with_its_own_entry() -> void:
	var foes := _open_synthetic([_boost(BOOST, 100, 30, 300), _boost(PLAIN, 3000, 500, 0)])
	assert_eq(_amount(), 0)
	assert_eq(_gain(&"strike", foes[0], 2), 900)
	_idle(40)
	assert_eq(host.actor_statuses(hero)[StatusDef.HASTE]["magnitude_bps"], 3000)
	assert_eq(_gain(&"strike", foes[0], 2), 600)


## The D47 delivery filter still decides what counts: a shot is no melee hit.
func test_a_hit_that_does_not_count_earns_no_bonus() -> void:
	_start_host()
	var boost := _boost(BOOST, 100, 500, 300)
	boost.resource_id = &"chi"
	hero = _spawn(Combatant.Team.PLAYER, Vector2.ZERO, 1000,
		[_action(&"strike"), _action(&"shot", ActionDef.NORMAL, ActionDef.PROJECTILE), boost])
	var foe := _foe(Vector2(30, 0))
	var ids: Array[StringName] = [BOOST]
	var row := _row(&"brawler", {"regen_x100": 0, "initial_x100": 1})
	assert_true(host.register_class_actions(hero, &"rank_1", ids, &"chi", 10000, 1, 0, 30, _rule(row)))
	_submit(hero, hero, BOOST)
	_idle(3)
	assert_eq(_gain(&"shot", foe, 20), 0)
	assert_eq(_gain(&"strike", foe, 2), 300)


## A different Haste with a different bonus is a row and no code.
func test_a_data_only_variant() -> void:
	var node := SkillNodeDef.active(&"fixture_variant", &"warrior", &"berserker", 1, &"saber",
		&"rage", 1500, 90)
	var row := V101SkillCombatCatalog.definition(RAMPAGE)
	row["statuses"] = [{"id": StatusDef.HASTE, "magnitude_bps": 1000, "duration_ticks": 200,
		"normal_gain_x100": 700}]
	var out := ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword")
	assert_true(out.accepted, out.reason)
	var foe := _open_live(&"warrior", &"sword", out.action)
	assert_eq(_play(out.action.action_id, hero)[1], -1500)
	assert_eq(_play(_loadout.actions[0].action_id, foe)[1], 1300)
	row["statuses"][0]["normal_gain_x100"] = "700"
	assert_eq(ClassSkillCompiler.compile_definition(node, row, &"warrior", 1, &"sword").reason,
		ClassSkillCompiler.INVALID_DEFINITION)


## The same hits and pool at every playback speed.
func test_traces_are_identical_at_every_playback_speed() -> void:
	var baseline := _trace(1, 60)
	assert_gt(baseline.size(), 8)
	for scale: int in [1, 2, 3, 4]:
		for fps: int in [30, 60, 120]:
			assert_eq(_trace(scale, fps), baseline, "%dx at %d fps" % [scale, fps])


func _trace(scale: int, fps: int) -> Array:
	var foe := _open_live(&"warrior", &"sword", _skill(&"warrior", RAMPAGE, &"sword"))
	assert_true(host.set_weapon_active_autocast(hero, func() -> bool: return true))
	host.acquire_target(hero, TargetPolicy.any())
	var clock := FixedStepAccumulator.new()
	assert_true(clock.set_time_scale(scale, true))
	var trace: Array = []
	var steps := 0
	while steps < 500:
		for i: int in clock.advance(1.0 / float(fps)):
			if steps >= 500:
				break
			if steps % 45 == 20:
				_sequence += 1
				host.submit_attack(AttackIntent.create(_sequence, hero, foe))
			for event: SimEvent in host.step().events:
				trace.append([event.tick, event.type, event.action_def_id, event.amount, _amount()])
			steps += 1
	return trace
