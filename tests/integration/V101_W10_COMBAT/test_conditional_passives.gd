extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"

const BLOODLUST := ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED
const EAGLE_EYE := ConditionalSkillEffect.Kind.TARGET_MIN_DISTANCE
const ATTUNEMENT := ConditionalSkillEffect.Kind.TARGET_ANY_STATUS
const EXECUTE := ConditionalSkillEffect.Kind.TARGET_MAX_HP


func _host() -> SimulationHost:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new(), 23, HERO, true))
	return host


func _action(id: StringName = &"fixture_normal", category: StringName = ActionDef.NORMAL) -> ActionDef:
	var def := ActionDef.new()
	def.action_id = id
	def.origin_family_id = &"sword"
	def.cooldown_group = id
	def.category = category
	def.range_units = 240.0
	def.recovery_ticks = 1
	return def


func _effect(kind: ConditionalSkillEffect.Kind, bonus: int, threshold: int = 0) -> ConditionalSkillEffect:
	var effect := ConditionalSkillEffect.new()
	effect.kind = kind
	effect.source_id = &"fixture_passive"
	effect.value_bps = bonus
	effect.threshold_bps = threshold
	if kind == EAGLE_EYE:
		effect.distance_units = 150.0
	if kind == ATTUNEMENT:
		effect.status_ids = [StatusDef.SLOW, StatusDef.BURN]
	return effect


func _spawn(host: SimulationHost, team: Combatant.Team, position: Vector2, actions: Array[ActionDef],
		effects: Array[ConditionalSkillEffect] = [], speed: int = 10000, mastery: bool = false) -> ActorRef:
	var base := StatBlock.create(1000, 100, 0)
	base.magic_atk = 100
	base.attack_speed = speed
	base.cast_speed = 10000
	base.projectile_speed = 10000
	base.move_speed = 600.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"fixture", &"w10", base, StatBlock.new())
	spawn.definition_id = &"fixture"
	spawn.team = team
	spawn.position = position
	spawn.action_definitions = actions
	spawn.normal_action_id = actions[0].action_id
	spawn.conditional_effects = effects
	var diag := ValidationResult.new()
	if mastery:
		spawn.character_id = HERO
		spawn.level = 30
		spawn.effective_primary = V101W2BaseWeaponContent.resolve_equipped_passive(
			&"sword", AttributeAllocation.new(), diag).primary_snapshot()
		spawn.w2_mastery = W2MasteryCombatStamp.create(&"sword", 8)
	var actor := host.register_actor(spawn, diag)
	assert_true(diag.is_valid(), diag.summary())
	return actor


func _foe(host: SimulationHost, position: Vector2 = Vector2(30, 0)) -> ActorRef:
	return _spawn(host, Combatant.Team.ENEMY, position, [_action()])


func _damage(host: SimulationHost, source: ActorRef, target: ActorRef, amount: int) -> void:
	var state := host.actor_state(target)
	var attack := amount + state.combat_stats().physical_def
	var request := DamageRequest.create_v101(source, target, StatBlock.create(1, attack, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	var result := state.apply_damage(request)
	assert_true(result.accepted, result.diagnostics.summary())
	assert_eq(result.applied, amount)


func _events(host: SimulationHost, ticks: int, kind: StringName = SimEvent.ATTACK_HIT) -> Array[SimEvent]:
	var events: Array[SimEvent] = []
	for ignored: int in ticks:
		var step := host.step()
		assert_true(step.rejections.is_empty(), str(step.rejections))
		for event: SimEvent in step.events:
			if event.type == kind:
				events.append(event)
	return events


func _hit_amounts(events: Array[SimEvent]) -> Array:
	return events.map(func(event: SimEvent) -> int: return event.applied_damage)


func _cast(host: SimulationHost, source: ActorRef, target: ActorRef, sequence: int,
		id: StringName = &"") -> void:
	assert_eq(host.submit_attack(AttackIntent.create(sequence, source, target, id)), &"")


func test_distance_inclusive_per_actual_area_contact_after_movement() -> void:
	var host := _host()
	var effect := _effect(EAGLE_EYE, 1000)
	var area := _action()
	area.delivery_kind = ActionDef.INSTANT
	area.windup_ticks = 1
	area.area_shape = ImpactShape.circle(Vector2.ZERO, 220.0)
	area.area_center_source = true
	area.area_max_targets = 4
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [area], [effect])
	effect.value_bps = 600
	var near := _foe(host, Vector2(149.99, 0))
	var exact := _foe(host, Vector2(150, 0))
	var far := _foe(host, Vector2(150.01, 0))
	var moving := _foe(host, Vector2(151, 0))
	_cast(host, hero, near, 1)
	_events(host, 1)
	assert_eq(host.submit_move(MoveIntent.toward_point(1, moving, Vector2(141, 0), 0.0)), &"")
	var hits := _events(host, 1)
	assert_eq(hits.map(func(event: SimEvent) -> int: return event.other_actor.actor_id),
		[moving.actor_id, near.actor_id, exact.actor_id, far.actor_id])
	assert_eq(_hit_amounts(hits), [100, 100, 110, 110])
	host.stop()


func test_execute_edges_and_rechecks_after_the_first_direct_contact() -> void:
	for values: Array in [[500, 500, 105], [300, 600, 106]]:
		var host := _host()
		var hp_edge := int(values[0])
		var bonus := int(values[1])
		var boosted_hit := int(values[2])
		var normal := _action()
		var flurry := _action(&"fixture_flurry", ActionDef.WEAPON_ACTIVE)
		flurry.windup_ticks = 1
		flurry.recovery_ticks = 3
		flurry.impact_offsets = [1, 3]
		flurry.stop_on_invalid_original_target = true
		var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [normal, flurry],
			[_effect(EXECUTE, bonus, hp_edge * 10)])
		var foe := _foe(host)
		var second := _foe(host)
		var third := _foe(host)
		_damage(host, hero, foe, 999 - hp_edge)
		_damage(host, hero, second, 1000 - hp_edge)
		_damage(host, hero, third, 1001 - hp_edge)
		_cast(host, hero, foe, 1, flurry.action_id)
		assert_eq(_hit_amounts(_events(host, 4)), [100, boosted_hit])
		_cast(host, hero, second, 2)
		assert_eq(_hit_amounts(_events(host, 1)), [boosted_hit])
		_cast(host, hero, third, 3)
		assert_eq(_hit_amounts(_events(host, 1)), [boosted_hit])
		host.stop()


func test_statuses_apply_after_landing_refresh_and_expire_without_stacking_or_pulse_bonuses() -> void:
	var host := _host()
	var strike := _action()
	var mark := _action(&"mark", ActionDef.WEAPON_ACTIVE)
	mark.statuses = [StatusDef.create(StatusDef.SLOW, 1000, 3), StatusDef.create(StatusDef.BURN, 1000, 31)]
	var refresh := _action(&"refresh")
	refresh.statuses = [StatusDef.create(StatusDef.SLOW, 500, 4)]
	var field := _action(&"field")
	field.delivery_kind = ActionDef.INSTANT
	field.windup_ticks = 1
	field.area_shape = ImpactShape.circle(Vector2.ZERO, 40.0)
	field.area_max_targets = 1
	field.area_zone_duration_ticks = 1
	field.area_zone_pulse_interval_ticks = 1
	field.area_zone_coefficient_bps = 2000
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [strike, mark, refresh, field],
		[_effect(ATTUNEMENT, 600)])
	var foe := _foe(host)
	_cast(host, hero, foe, 1, mark.action_id)
	assert_eq(_hit_amounts(_events(host, 1)), [100], "A new mark cannot boost its own contact.")
	_cast(host, hero, foe, 2)
	assert_eq(_hit_amounts(_events(host, 2)), [106], "Slow plus Burn grants one bonus.")
	_cast(host, hero, foe, 3, refresh.action_id)
	assert_eq(_hit_amounts(_events(host, 3)), [106], "Refresh lands on the original last active tick.")
	assert_eq(host.actor_statuses(foe)[StatusDef.SLOW].expires_tick, 7)
	_cast(host, hero, foe, 4, field.action_id)
	assert_eq(_hit_amounts(_events(host, 3)), [106, 20], "Only the field's initial contact qualifies.")
	_cast(host, hero, foe, 5)
	assert_eq(_hit_amounts(_events(host, 1)), [106], "Burn alone qualifies.")
	assert_eq(_hit_amounts(_events(host, 22)), [10], "The Burn pulse itself never receives the bonus.")
	_cast(host, hero, foe, 6, refresh.action_id)
	assert_eq(_hit_amounts(_events(host, 1)), [100], "The first tick after Burn's expiry is neutral.")
	_cast(host, hero, foe, 7)
	assert_eq(_hit_amounts(_events(host, 1)), [106], "Slow alone qualifies.")
	host.stop()


func test_bloodlust_samples_at_start_and_healing_does_not_retime_a_running_action() -> void:
	var host := _host()
	var normal := _action()
	normal.windup_ticks = 100
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [normal], [_effect(BLOODLUST, 200, 1000)])
	var foe := _foe(host)
	_damage(host, foe, hero, 99)
	_cast(host, hero, foe, 1)
	assert_eq(_events(host, 1, SimEvent.ACTION_STARTED)[0].release_tick, 100)
	_events(host, 100)
	_damage(host, foe, hero, 1)
	_cast(host, hero, foe, 2)
	var sped_up := _events(host, 1, SimEvent.ACTION_STARTED)[0]
	assert_eq(sped_up.release_tick - sped_up.start_tick, 99, "Exactly ten percent missing adds one step.")
	assert_eq(host.heal_actor(hero, 1), 1)
	var hit := _events(host, 99)[0]
	assert_eq(hit.tick, sped_up.release_tick)
	_cast(host, hero, foe, 3)
	var healed := _events(host, 1, SimEvent.ACTION_STARTED)[0]
	assert_eq(healed.release_tick - healed.start_tick, 100)
	assert_eq(host.actor_state(hero).combat_stats().attack_speed, 10000)
	host.stop()


func test_bloodlust_caps_attack_speed_without_affecting_cast_speed() -> void:
	var host := _host()
	var normal := _action()
	normal.windup_ticks = 100
	var magic := _action(&"fixture_magic", ActionDef.WEAPON_ACTIVE)
	magic.windup_ticks = 100
	magic.speed_channel = StatRegistry.CAST_SPEED
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [normal, magic],
		[_effect(BLOODLUST, 200, 1000)], 19950, true)
	var foe := _foe(host)
	_damage(host, foe, hero, 980)
	_cast(host, hero, foe, 1)
	assert_eq(_events(host, 1, SimEvent.ACTION_STARTED)[0].release_tick, 50)
	_events(host, 50)
	assert_true(host.acquire_target(hero, TargetPolicy.any()).equals(foe))
	assert_eq(host.request_equipped_weapon_active(hero), &"")
	var cast := _events(host, 1, SimEvent.ACTION_STARTED)[0]
	assert_eq(cast.release_tick - cast.start_tick, 100)
	host.stop()


func test_mastery_secondary_keeps_unboosted_base() -> void:
	var host := _host()
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [_action()],
		[_effect(EXECUTE, 1000, 5000)], 10000, true)
	var primary := _foe(host)
	var secondary := _foe(host, Vector2(31, 0))
	_damage(host, hero, primary, 500)
	_damage(host, hero, secondary, 500)
	_cast(host, hero, primary, 1)
	var hits := _events(host, 1)
	assert_eq(_hit_amounts(hits), [110, DamageFormula.pre_defense(100, V101WeaponMasteryRules.SPLASH_PRE_DEF_BPS)])
	if hits.size() == 2:
		assert_true(hits[1].mastery_secondary)
	host.stop()


func test_first_body_projectile_uses_its_contact_and_retains_a_retired_source_build() -> void:
	var host := _host()
	var shot := _action()
	shot.delivery_kind = ActionDef.PROJECTILE
	shot.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	shot.projectile_speed_units_s = 600.0
	shot.projectile_hit_radius = 2.0
	shot.projectile_travel_limit_units = 240.0
	shot.projectile_expiry_ticks = 40
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [shot], [_effect(EAGLE_EYE, 1000)])
	var interceptor := _foe(host, Vector2(140, 0))
	var aim := _foe(host, Vector2(180, 0))
	_cast(host, hero, aim, 1)
	var first := _events(host, 25)
	assert_eq(_hit_amounts(first), [100])
	if first.size() == 1:
		assert_true(first[0].other_actor.equals(interceptor))
	assert_true(host.remove_actor(interceptor))
	_cast(host, hero, aim, 2)
	assert_eq(_events(host, 1, SimEvent.PROJECTILE_RELEASED).size(), 1)
	assert_true(host.remove_actor(hero))
	var second := _events(host, 25)
	assert_eq(_hit_amounts(second), [110])
	if second.size() == 1:
		assert_true(second[0].other_actor.equals(aim))
	host.stop()


func test_class_contact_uses_passive_after_one_resource_debit() -> void:
	var host := _host()
	var skill := _action(&"fixture_skill", ActionDef.CLASS_ACTIVE)
	skill.resource_id = &"focus"
	skill.resource_cost = 4500
	var hero := _spawn(host, Combatant.Team.PLAYER, Vector2.ZERO, [_action(), skill], [_effect(EAGLE_EYE, 600)])
	var foe := _foe(host, Vector2(150, 0))
	assert_true(host.register_class_actions(hero, AttributeAllocation.RANK_1, [skill.action_id],
		&"focus", 10000, 4500, 0, 60))
	_cast(host, hero, foe, 1, skill.action_id)
	assert_eq(_hit_amounts(_events(host, 1)), [106])
	assert_eq(host.class_resource_amount(hero), 0)
	_cast(host, hero, foe, 2, skill.action_id)
	var rejected := host.step()
	assert_true(rejected.events.is_empty())
	assert_eq(rejected.rejections.size(), 1)
	if rejected.rejections.size() == 1:
		assert_true(rejected.rejections[0].diagnostics.has_code(ClassActionState.INSUFFICIENT_RESOURCE))
	assert_eq(host.class_resource_amount(hero), 0)
	host.stop()


func _rewarded_normal_latency(game: MvpGame) -> int:
	if not _start(game):
		return -1
	var host := game.session.host()
	var hero := game.director.player
	var foe := _foe(host, host.actor_snapshot(hero).actor.position + Vector2(20, 0))
	var hp := host.actor_state(hero).max_hp()
	_damage(host, foe, hero, hp - ceili(hp / 10.0))
	_cast(host, hero, foe, 1)
	var started := _hero_started(game, host.step(), ActionDef.NORMAL)
	assert_not_null(started)
	return started.release_tick - started.start_tick if started != null else -1


func test_rewarded_spawn_uses_learned_rank_after_reload_and_drops_it_after_respec() -> void:
	if not _guard():
		return
	var game := _build(60, {"warrior_rending_slash": 3}, [])
	game = _edit(game, func(row: Dictionary) -> void: row["wallet"]["gold"] = "3000")
	_ok(game, &"learn", &"warrior_bloodlust")
	for rank_step: int in 4:
		_ok(game, &"rank_up", &"warrior_bloodlust")
	game = _reopen()
	var with_passive := _rewarded_normal_latency(game)
	assert_true(game.return_to_menu().accepted, game.last_message)
	var stale := _scope(game)
	_ok(game, &"respec")
	assert_eq(game.skill_command(&"learn", &"warrior_bloodlust", -1, stale).reason,
		V101LoadoutTransaction.CODE_SCOPE)
	game = _reopen()
	var without_passive := _rewarded_normal_latency(game)
	assert_gt(with_passive, 0)
	assert_lt(with_passive, without_passive)
