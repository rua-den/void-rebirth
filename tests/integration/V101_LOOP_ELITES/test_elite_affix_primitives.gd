extends GutTest
## P1-WP08: lifesteal in the shared delivery and the death impact that outlives its source,
## driven on the typed host with real elite spawns.

const ARCHETYPE := &"brute"
const HIT := &"rig_elite_hit"

var host: SimulationHost
var player: ActorRef
var events: Array[SimEvent] = []


func _start(player_hp: int = 100000) -> void:
	host = SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag, 1, &"char_1", true), diag.summary())
	var stats := StatBlock.create(player_hp, 1, 0)
	stats.move_speed = 0.0
	stats.attack_speed = 10000
	stats.cast_speed = 10000
	stats.projectile_speed = 10000
	var action := ActionDef.new()
	action.action_id = &"rig_hit"
	action.origin_family_id = &"sword"
	action.cooldown_group = action.action_id
	action.range_units = 30.0
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"rig", &"w1", stats, StatBlock.new())
	spawn.definition_id = &"rig"
	spawn.character_id = &"char_1"
	spawn.team = Combatant.Team.PLAYER
	spawn.radius = 14.0
	spawn.action_definitions = [action]
	spawn.normal_action_id = action.action_id
	player = host.register_actor(spawn, diag)
	assert_not_null(player, diag.summary())
	events.clear()


func _elite(affix: StringName, at: Vector2 = Vector2(30, 0), archetype: StringName = ARCHETYPE) -> ActorRef:
	var spawn := EnemyArchetypeContent.spawn(&"area_02", archetype, at, 1)
	ElitePromotion.apply(spawn, affix)
	var strike := spawn.action_definitions[0].duplicate_def()
	strike.action_id = HIT
	strike.cooldown_group = HIT
	strike.category = ActionDef.WEAPON_ACTIVE
	strike.cooldown_ticks = 0
	spawn.action_definitions.append(strike)
	var diag := ValidationResult.new()
	var ref := host.register_actor(spawn, diag)
	assert_not_null(ref, diag.summary())
	return ref


func _step(ticks: int = 1) -> void:
	for tick: int in ticks:
		var result := host.step()
		assert_eq(result.rejections.size(), 0)
		events.append_array(result.events)


func _of(kind: StringName, source: ActorRef) -> Array[SimEvent]:
	var out: Array[SimEvent] = []
	for event: SimEvent in events:
		if event.type == kind and event.actor.equals(source):
			out.append(event)
	return out


func _hurt(ref: ActorRef, amount: int) -> void:
	var state := host.actor_state(ref)
	var request := DamageRequest.create_v101(player, ref, StatBlock.create(1, 0, 0),
		DamageRequest.PHYSICAL, StatRegistry.BPS)
	request.pre_defense_amount = amount + state.final_stats().physical_def
	assert_eq(state.apply_damage(request).applied, mini(amount, state.hp() + amount))


func _strike(source: ActorRef) -> void:
	assert_eq(host.request_scripted_action(source, player, HIT), &"")
	_step(60)


func _kill(ref: ActorRef) -> void:
	_hurt(ref, host.actor_state(ref).hp())
	_step()


func test_vampiric_heals_30_percent_of_the_damage_dealt_up_to_max_hp() -> void:
	_start()
	var elite := _elite(EliteAffixes.VAMPIRIC)
	var state := host.actor_state(elite)
	_hurt(elite, 100)
	var before := state.hp()
	_strike(elite)
	var hits := _of(SimEvent.ATTACK_HIT, elite)
	assert_eq(hits.size(), 1)
	var dealt := hits[0].applied_damage
	assert_gt(dealt, 0)
	assert_eq(state.hp(), before + dealt * 3 / 10)
	state.heal(state.max_hp())
	_hurt(elite, 1)
	assert_eq(state.hp(), state.max_hp() - 1)
	_strike(elite)
	assert_eq(state.hp(), state.max_hp(), "never past max HP")


func test_vampiric_counts_only_hp_actually_removed_and_other_elites_heal_nothing() -> void:
	_start(7)
	var elite := _elite(EliteAffixes.VAMPIRIC)
	_hurt(elite, 100)
	var before := host.actor_state(elite).hp()
	_strike(elite)
	assert_eq(_of(SimEvent.ATTACK_HIT, elite)[0].applied_damage, 7)
	assert_eq(host.actor_state(elite).hp(), before + 2, "30% of 7, rounded down")
	host.stop()
	_start()
	var armored := _elite(EliteAffixes.ARMORED)
	_hurt(armored, 100)
	before = host.actor_state(armored).hp()
	_strike(armored)
	assert_eq(_of(SimEvent.ATTACK_HIT, armored).size(), 1)
	assert_eq(host.actor_state(armored).hp(), before)


func test_vampiric_shot_from_a_dead_source_lands_without_healing_anyone() -> void:
	_start()
	var elite := _elite(EliteAffixes.VAMPIRIC, Vector2(150, 0), &"spitter")
	assert_eq(host.request_scripted_action(elite, player, HIT), &"")
	for tick: int in 120:
		_step()
		if not _of(SimEvent.PROJECTILE_RELEASED, elite).is_empty():
			break
	_kill(elite)
	_step(120)
	assert_eq(_of(SimEvent.ATTACK_HIT, elite).size(), 1)
	assert_null(host.actor_state(elite))


func test_volatile_lands_45_ticks_after_death_for_150_percent_without_a_source() -> void:
	_start()
	var elite := _elite(EliteAffixes.VOLATILE, Vector2(55, 0))
	var atk := host.actor_state(elite).final_stats().physical_atk
	var hp := host.actor_state(player).hp()
	_kill(elite)
	assert_null(host.actor_state(elite))
	var warnings := _of(SimEvent.ACTION_STARTED, elite)
	assert_eq(warnings.size(), 1)
	var warning := warnings[0]
	assert_true(warning.area_detached)
	assert_eq(warning.area_impact_tick - warning.area_warning_tick, 45)
	assert_eq(warning.area_shape.center, Vector2(55, 0), "at the corpse")
	assert_eq(warning.area_shape.radius, 60.0)
	_step(warning.area_impact_tick - host.tick())
	assert_eq(_of(SimEvent.ATTACK_HIT, elite).size(), 0, "not before the warning ends")
	assert_eq(host.actor_state(player).hp(), hp)
	_step()
	var hits := _of(SimEvent.ATTACK_HIT, elite)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].tick, warning.area_impact_tick)
	assert_eq(hits[0].applied_damage, atk * 15000 / 10000)
	assert_eq(host.actor_state(player).hp(), hp - hits[0].applied_damage)
	_step(120)
	assert_eq(_of(SimEvent.ATTACK_HIT, elite).size(), 1, "once")


func test_volatile_misses_a_player_outside_the_circle() -> void:
	_start()
	var elite := _elite(EliteAffixes.VOLATILE, Vector2(30, 0))
	_kill(elite)
	var bodies: Dictionary = host.get("_combatants")
	(bodies[player.actor_id] as Combatant).position = Vector2(-31, 0)
	_step(60)
	assert_eq(_of(SimEvent.ATTACK_HIT, elite).size(), 0)


func test_volatile_is_dropped_with_the_player_and_with_the_attempt() -> void:
	_start()
	var elite := _elite(EliteAffixes.VOLATILE)
	_kill(elite)
	var delivery: ActionDelivery = host.get("_delivery")
	assert_eq(delivery.detached_count(), 1)
	_hurt(player, host.actor_state(player).hp())
	_step()
	assert_eq(delivery.detached_count(), 0, "player death cancels it")
	_step(60)
	assert_eq(_of(SimEvent.ATTACK_HIT, elite).size(), 0)

	host.stop()
	_start()
	var both := _elite(EliteAffixes.VOLATILE)
	_hurt(player, host.actor_state(player).hp())
	_kill(both)
	assert_eq(_of(SimEvent.ACTION_STARTED, both).size(), 0, "dying together leaves no warning")

	host.stop()
	_start()
	var pending := _elite(EliteAffixes.VOLATILE)
	_kill(pending)
	host.stop()
	_start()
	assert_eq((host.get("_delivery") as ActionDelivery).detached_count(), 0, "new attempt is clean")
	var hp := host.actor_state(player).hp()
	_step(90)
	assert_eq(events.size(), 0)
	assert_eq(host.actor_state(player).hp(), hp)


func test_removal_without_a_death_leaves_no_volatile() -> void:
	_start()
	var elite := _elite(EliteAffixes.VOLATILE)
	assert_true(host.remove_actor(elite))
	assert_eq((host.get("_delivery") as ActionDelivery).detached_count(), 0)
	_step(60)
	assert_eq(events.size(), 0)


func _layer_snapshot(tick: int, with_player: bool) -> SimulationSnapshot:
	var snapshot := SimulationSnapshot.new()
	snapshot.generation = 1
	snapshot.tick = tick
	snapshot.running = true
	if with_player:
		var entry := CombatantSnapshot.new()
		entry.actor = ActorSnapshot.create(ActorRef.create(1, 1), &"rig", &"char_1", Vector2.ZERO, 1, 1, 0.0)
		entry.team = Combatant.Team.PLAYER
		snapshot.actors.append(entry)
	return snapshot


func test_the_warning_outlives_its_source_freezes_with_the_ticks_and_leaves_with_the_player() -> void:
	var layer: Node2D = load("res://game/presentation/fx/telegraph_layer.gd").new()
	add_child_autofree(layer)
	layer.observe_snapshot(_layer_snapshot(10, true))
	var shape := {"kind": int(ImpactShape.Kind.CIRCLE), "center": Vector2.ZERO, "facing": Vector2.RIGHT,
		"radius": 60.0, "inner_radius": 0.0, "range_units": 0.0, "width": 0.0, "half_angle_radians": PI,
		"offsets": PackedVector2Array()}
	layer.apply_action_row({"generation": 1, "type": SimEvent.ACTION_STARTED, "actor_id": 2,
		"action_instance_id": 9, "area_shape": shape, "area_warning_tick": 10, "area_impact_tick": 55,
		"area_detached": true})
	var rows: Array[Dictionary] = [{"type": SimEvent.ACTOR_DIED, "generation": 1, "actor_id": 2}]
	layer.apply_events(rows)
	layer.observe_snapshot(_layer_snapshot(20, true))
	assert_eq(layer.active_count(), 1)
	assert_true(layer.active_slots()[0].rim.visible, "outline repeated above the bodies")
	var progress: float = layer.active_slots()[0].progress
	layer.observe_snapshot(_layer_snapshot(20, true))
	assert_eq(layer.active_slots()[0].progress, progress, "no tick, no progress")
	layer.observe_snapshot(_layer_snapshot(21, false))
	assert_eq(layer.active_count(), 0, "no player left to warn")
