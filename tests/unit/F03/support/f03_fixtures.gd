class_name F03Fixtures
extends RefCounted
## Test-only helpers for F03 suites.

const NO_CONTRIBUTIONS: Array[StatContribution] = []


static func combatant(
	profile_id: StringName, team: Combatant.Team, actor_id: int, position: Vector2, generation: int = 1
) -> Combatant:
	var spawn: ActorSpawn = ActorSpawn.from_fixture(profile_id, team, position)
	return combatant_from(spawn, actor_id, generation)


static func combatant_from(spawn: ActorSpawn, actor_id: int, generation: int = 1) -> Combatant:
	var diagnostics := ValidationResult.new()
	var result := Combatant.new()
	result.state = ActorCombatState.create(
		ActorRef.create(generation, actor_id), spawn.profile, spawn.level, spawn.contributions, diagnostics
	)
	assert(diagnostics.is_valid(), diagnostics.summary())
	result.team = spawn.team
	result.definition_id = spawn.definition_id
	result.position = spawn.position
	result.radius = spawn.radius
	result.move_speed = spawn.move_speed
	result.attack_range = spawn.attack_range
	result.attack_interval_ticks = spawn.attack_interval_ticks
	return result


static func world(entries: Array[Combatant]) -> Dictionary:
	var result: Dictionary = {}
	for entry: Combatant in entries:
		result[entry.actor_id()] = entry
	return result


## Leaves the combatant at exactly `hp` (> 0) by applying external damage.
static func set_hp(target: Combatant, hp: int) -> void:
	var missing: int = target.state.hp() - hp
	if missing > 0:
		var defense: int = target.state.final_stats().defense
		target.state.apply_damage(DamageRequest.create(ActorRef.create(target.actor().generation, 999), target.actor(), missing + defense))


## Fragile fixture actor: 5 max HP, attack 10, defense 0, range 50, radius 10.
static func glass_spawn(team: Combatant.Team, position: Vector2) -> ActorSpawn:
	var spawn := ActorSpawn.new()
	spawn.profile = ClassStatProfile.create(&"glass", &"test", StatBlock.create(5, 10, 0), StatBlock.new())
	spawn.team = team
	spawn.definition_id = &"glass"
	spawn.position = position
	spawn.radius = 10.0
	spawn.move_speed = 60.0
	spawn.attack_range = 50.0
	spawn.attack_interval_ticks = 10
	return spawn


static func fingerprint(snapshot: SimulationSnapshot) -> String:
	var parts: PackedStringArray = PackedStringArray(["t%d" % snapshot.tick])
	for entry: CombatantSnapshot in snapshot.actors:
		parts.append(
			"%s:%s hp%d cd%d p(%.6f,%.6f) tg%s"
			% [
				entry.actor.actor.label(),
				entry.actor.definition_id,
				entry.actor.hp,
				entry.cooldown_ticks,
				entry.actor.position.x,
				entry.actor.position.y,
				entry.target.label(),
			]
		)
	return " | ".join(parts)


static func event_line(event: SimEvent) -> String:
	return "%d:%d:%s:%s>%s:%d" % [event.event_id, event.tick, event.type, event.actor.label(), event.other_actor.label(), event.amount]
