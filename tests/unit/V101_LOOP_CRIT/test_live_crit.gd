extends GutTest

const Streak := preload("res://game/presentation/hud/kill_streak_model.gd")


func test_fixed_critical_roll_vectors() -> void:
	for vector: Array in [[1, 1, 0, 2, 6619], [1, 2, 0, 2, 2273],
			[7, 5, 1, 3, 2038], [1, 4, 0, 2, 124], [1, 12, 0, 2, 102], [1, 49, 0, 2, 81]]:
		assert_eq(ActionDelivery.critical_roll(vector[0], vector[1], vector[2], vector[3]), vector[4])
	assert_eq(ActionDelivery.critical_roll(1, 4, -1, 2), 124)


func test_critical_damage_is_per_action_after_damage_taken_and_before_defense() -> void:
	assert_eq(_hits(Combatant.Team.PLAYER, 1000, 10000), [130, 130, 130, 196])
	assert_eq(_hits(Combatant.Team.PLAYER, 1000, 5000), [64, 64, 64, 97])
	assert_eq(_hits(Combatant.Team.PLAYER, 0, 10000), [130, 130, 130, 130])
	assert_eq(_hits(Combatant.Team.ENEMY, 1000, 10000), [130, 130, 130, 130])


func _hits(team: Combatant.Team, chance: int, vulnerability: int) -> Array[int]:
	var source := _actor(1, team, Vector2.ZERO)
	source.critical_chance_bps = chance
	var target := _actor(2, Combatant.Team.ENEMY if team == Combatant.Team.PLAYER else Combatant.Team.PLAYER,
		Vector2(10, 0))
	target.damage_taken_bps = vulnerability
	var actors := {1: source, 2: target}
	var definition := ActionDef.new()
	definition.action_id = &"fixture_crit"
	definition.cooldown_group = definition.action_id
	definition.origin_family_id = &"sword"
	definition.range_units = 20.0
	definition.windup_ticks = 1
	definition.recovery_ticks = 1
	definition.cooldown_ticks = 2
	var scheduler := ActionScheduler.create(1, 1)
	var delivery := ActionDelivery.create(1, 1)
	var damage: Array[int] = []
	for tick: int in 16:
		var diagnostics := ValidationResult.new()
		if tick % 4 == 0:
			scheduler.submit(source.actor(), target.actor(), definition)
		var releases := scheduler.advance(tick, actors, diagnostics)
		for outcome: ActionImpact in delivery.advance(tick, releases, actors, diagnostics):
			assert_not_null(outcome.damage, diagnostics.summary())
			if outcome.damage != null:
				damage.append(outcome.damage.damage)
				assert_eq(outcome.critical, outcome.damage.damage in [196, 97])
		assert_true(diagnostics.is_valid(), diagnostics.summary())
	return damage


func _actor(id: int, team: Combatant.Team, position: Vector2) -> Combatant:
	var base := StatBlock.create(2000, 132, 2)
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	var profile := ClassStatProfile.create(&"fixture", &"w5", base, StatBlock.new())
	var actor := Combatant.new()
	var diagnostic := ValidationResult.new()
	actor.state = ActorCombatState.create_v101(ActorRef.create(1, id), profile, 1, [], diagnostic)
	assert_true(diagnostic.is_valid(), diagnostic.summary())
	actor.team = team
	actor.position = position
	return actor


func test_streak_uses_inclusive_simulation_window_and_milestones() -> void:
	var streak := Streak.new()
	for tick: int in [0, 100, 279]:
		assert_eq(streak.record_kill(tick), 0)
	assert_eq(streak.count, 3)
	streak.advance(459)
	streak.record_kill(459)
	assert_eq(streak.count, 4)
	streak.advance(640)
	assert_eq(streak.count, 0)
	streak.record_kill(640)
	assert_eq(streak.count, 1)
	var milestones: Array[int] = []
	for tick: int in range(641, 740):
		var milestone := streak.record_kill(tick)
		if milestone > 0:
			milestones.append(milestone)
	assert_eq(milestones, [10, 25, 50, 100])
	streak.reset()
	assert_eq(streak.count, 0)


func test_projection_distinguishes_crit_from_burn_and_preserves_zone_schedule() -> void:
	var result := StepResult.new()
	result.generation = 4
	result.attempt_id = 1
	result.tick = 25
	result.character_id = &"char_1"
	var caster := ActorRef.create(4, 1)
	var target := ActorRef.create(4, 2)
	var hit := SimEvent.create(SimEvent.ATTACK_HIT, 1, 25, caster, target, 196, 1, &"char_1")
	hit.typed = true
	hit.critical = true
	hit.action_category = ActionDef.CLASS_ACTIVE
	hit.area_shape = ImpactShape.circle(Vector2(30, 10), 20.0)
	hit.area_telegraph_identity = &"fixture_zone"
	hit.area_pulse_index = 1
	hit.area_zone_duration_ticks = 60
	hit.area_zone_pulse_interval_ticks = 30
	var burn := SimEvent.create(SimEvent.ATTACK_HIT, 2, 25, caster, target, 4, 1, &"char_1")
	burn.typed = true
	burn.delivery_kind = StatusDef.BURN
	result.events = [hit, burn]
	var rows := CombatVisualProjection.resolved_events(result)
	assert_eq(rows.size(), 2)
	assert_true(rows[0].get("critical"))
	assert_false(rows[0].get("burn_pulse"))
	assert_eq(rows[0].get("area_pulse_index"), 1)
	assert_eq(rows[0].get("area_zone_duration_ticks"), 60)
	assert_eq(rows[0].get("area_zone_pulse_interval_ticks"), 30)
	assert_eq(rows[0].get("area_shape", {}).get("center"), Vector2(30, 10))
	assert_false(rows[1].get("critical"))
	assert_true(rows[1].get("burn_pulse"))
	assert_false(rows[1].has("area_shape"))


func test_zone_rolls_per_victim_and_pulse_but_burn_does_not_roll() -> void:
	var source := _actor(1, Combatant.Team.PLAYER, Vector2.ZERO)
	source.critical_chance_bps = 1000
	var target := _actor(2, Combatant.Team.ENEMY, Vector2(10, 0))
	var second := _actor(3, Combatant.Team.ENEMY, Vector2(15, 0))
	var actors := {1: source, 2: target, 3: second}
	var definition := ActionDef.new()
	definition.action_id = &"fixture_crit_zone"
	definition.cooldown_group = definition.action_id
	definition.origin_family_id = &"wand"
	definition.delivery_kind = ActionDef.INSTANT
	definition.range_units = 30.0
	definition.windup_ticks = 1
	definition.recovery_ticks = 1
	definition.coefficient_bps = 10000
	definition.area_shape = ImpactShape.circle(Vector2.ZERO, 20.0)
	definition.area_max_targets = 2
	definition.area_zone_duration_ticks = 60
	definition.area_zone_pulse_interval_ticks = 30
	definition.area_zone_coefficient_bps = 1000
	var scheduler := ActionScheduler.create(1, 20)
	var delivery := ActionDelivery.create(1, 20)
	var diagnostics := ValidationResult.new()
	scheduler.submit(source.actor(), target.actor(), definition)
	var outcome_rows: Array[Array] = []
	var original_action: ActionInstance
	for tick: int in 32:
		var releases := scheduler.advance(tick, actors, diagnostics)
		for outcome: ActionImpact in delivery.advance(tick, releases, actors, diagnostics):
			outcome_rows.append([outcome.action.impact_index, outcome.contact_target.actor_id, outcome.critical])
			if outcome.action.impact_index == 0 and outcome.contact_target.actor_id == 2:
				original_action = outcome.action
	assert_true(diagnostics.is_valid(), diagnostics.summary())
	assert_eq(outcome_rows, [[0, 2, true], [0, 3, false], [1, 2, false], [1, 3, false]])
	assert_not_null(original_action)
	if original_action == null:
		return
	var burn_pulse := ActorStatuses.Entry.new()
	burn_pulse.action = original_action
	burn_pulse.magnitude_bps = StatRegistry.BPS
	var burn := delivery.burn(32, [burn_pulse], actors, diagnostics)
	assert_true(diagnostics.is_valid(), diagnostics.summary())
	assert_eq(burn.size(), 1)
	assert_false(burn[0].critical)
