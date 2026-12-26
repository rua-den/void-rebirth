class_name ElitePromotion
extends RefCounted
## P1-WP08: promotes ordinary spawns to elites on its own seeded `elite` stream, so no other
## stream moves. Only the data spawns of the archetypes listed in the elite content are
## eligible: Area 01 (stock rows), bosses and scripted boss adds are never drawn for.

var enabled: bool = true
var chance_bps: int = EliteAffixes.CHANCE_BPS
var affix_pool: Array[StringName] = EliteAffixes.AFFIX_IDS.duplicate()
var rust_mobile_affix_pool: Array[StringName] = EliteAffixes.RUST_MOBILE_AFFIX_IDS.duplicate()

var _rng := RandomNumberGenerator.new()
var _affix_by_spawn: Dictionary = {}  # spawn_id -> affix, until the spawn scope retires


func begin(run_seed: int, attempt_id: int) -> void:
	_affix_by_spawn.clear()
	_rng.seed = hash("%d|%d|%s" % [run_seed, attempt_id, "elite"])


func clear() -> void:
	_affix_by_spawn.clear()


func stream_state() -> int:
	return _rng.state


static func eligible(spawn: ActorSpawn, request: SpawnRequest) -> bool:
	return (spawn != null and request != null and not request.bypass_cap and not request.rewardless
		and request.cap_grace_ticks == 0 and spawn.team == Combatant.Team.ENEMY and spawn.profile != null
		and spawn.profile.fixture_label == EnemyArchetypeContent.FIXTURE_LABEL
		and EliteAffixes.ELIGIBLE_ARCHETYPES.has(spawn.definition_id))


## One draw per eligible spawn, plus the affix draw on success. A success over the alive cap
## is dropped, never carried to a later spawn. Returns the affix or empty.
func draw(alive_elites: int, rust_mobile: bool = false) -> StringName:
	var pool := rust_mobile_affix_pool if rust_mobile else affix_pool
	if pool.is_empty() or _rng.randi_range(1, StatRegistry.BPS) > chance_bps:
		return &""
	var affix := pool[_rng.randi_range(0, pool.size() - 1)]
	return &"" if alive_elites >= EliteAffixes.MAX_ALIVE else affix


## The one spawn hook: rewrites a freshly built spawn in place when it is promoted.
func promote(spawn: ActorSpawn, request: SpawnRequest, alive_elites: int) -> void:
	if not enabled or not eligible(spawn, request):
		return
	var affix := draw(alive_elites, request.area_id == &"area_06" and spawn.move_speed > 0.0)
	if affix != &"":
		apply(spawn, affix)


static func apply(spawn: ActorSpawn, affix: StringName) -> void:
	var row := EnemyArchetypeContent.base_row(spawn.definition_id)
	var area_def_add: int = spawn.profile.base.physical_def - int(row["pdef"])
	spawn.elite_affix = affix
	spawn.lifesteal_bps = EliteAffixes.lifesteal_bps(affix)
	for definition: ActionDef in spawn.action_definitions:
		if definition.action_id == spawn.normal_action_id:
			spawn.death_action = EliteAffixes.death_action(affix, definition)
	spawn.persistent_contributions = EliteAffixes.contributions(affix, area_def_add, spawn.move_speed)
	var interval := EliteAffixes.interval_ticks(affix, spawn.attack_interval_ticks)
	if interval == spawn.attack_interval_ticks:
		return
	spawn.attack_interval_ticks = interval
	var actions: Array[ActionDef] = []
	for definition: ActionDef in spawn.action_definitions:
		var action := definition.duplicate_def()
		if action.action_id == spawn.normal_action_id:
			action.cooldown_ticks = interval
			action.recovery_ticks = maxi(0, interval - action.windup_ticks)
		actions.append(action)
	spawn.action_definitions = actions


func record(spawn_id: StringName, affix: StringName) -> void:
	if affix != &"":
		_affix_by_spawn[spawn_id] = affix


func affix_of(spawn_id: StringName) -> StringName:
	return _affix_by_spawn.get(spawn_id, &"")


func forget(spawn_id: StringName) -> void:
	_affix_by_spawn.erase(spawn_id)


## Elites still registered in the host; `actors` maps spawn id to ActorRef.
func alive_count(host: SimulationHost, actors: Dictionary) -> int:
	var count := 0
	for spawn_id: StringName in _affix_by_spawn:
		if host.actor_state(actors.get(spawn_id)) != null:
			count += 1
	return count
