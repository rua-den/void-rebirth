class_name AreaBossDriver
extends RefCounted
## Runs one AreaBossContent record against the living boss, once per completed host step:
## HP phases, the periodic ability, adds, shield wall, exposed window, cadence and soft
## enrage. It only calls host writers; no damage, HP or geometry of its own.

var boss: ActorRef = ActorRef.none()
var _record: Dictionary = {}
var _pattern := EncounterAttackPattern.new()
var _rifts := EncounterRifts.new()
var _fight_ticks: int = 0
var _phase: int = -1
var _ability_due: int = 0
var _ability_index: int = 0
var _secondary_due: int = 0
var _summoned_by_action: Dictionary[StringName, int] = {}
## Only live or queued summon identities; dead entries are pruned on each cap query.
var _live_summons: Dictionary = {}
var _spawned_tick: int = 0
var _cadence: int = 0
var _applied_cadence: int = 0
var _enrage_stacks: int = 0
var _exposed_from: int = -1
var _exposed: Dictionary = {}
var _exposed_ticks: int = 0
var _exposure_bonus_ready: bool = false
var _guard_bps: int = 0
var _guard_ids: Array[StringName] = []
var spawn_cycle := 0
var _add_counter: int = 0


func start(record: Dictionary, boss_ref: ActorRef, spawned_tick: int = 0) -> void:
	reset()
	_record = record.duplicate(true)
	boss = boss_ref.duplicate_ref()
	_spawned_tick = spawned_tick
	_cadence = _record["interval_ticks"]
	_applied_cadence = _cadence


func reset() -> void:
	boss = ActorRef.none()
	_record = {}
	_pattern = EncounterAttackPattern.new()
	_rifts = EncounterRifts.new()
	_fight_ticks = 0
	_phase = -1
	_ability_due = 0
	_ability_index = 0
	_secondary_due = 0
	_summoned_by_action.clear()
	_live_summons.clear()
	_spawned_tick = 0
	_enrage_stacks = 0
	_exposed_from = -1
	_exposed = {}
	_exposed_ticks = 0
	clear_exposure_bonus()
	_guard_bps = 0
	_guard_ids = []
	_add_counter = 0


## One pre-spawn step of an authored boss fight, starting it on first sight of the boss.
## Returns the adds to enqueue.
func drive(boss_id: StringName, boss_ref: ActorRef, session: CombatSession, result: StepResult,
		player: ActorRef, wave: int, reserve_id: Callable = Callable()) -> Array[WaveEntry]:
	if not is_active():
		start(AreaBossContent.record(boss_id), boss_ref, result.tick)
	return step(session.host(), result, player, wave,
		func(spawn_id: StringName) -> ActorRef: return session.spawner().actor_for(spawn_id),
		session.spawner().pending_ids(), reserve_id, session.spawner())


func is_active() -> bool:
	return not _record.is_empty()


## 1-based phase for read models; 0 before the fight.
func phase() -> int:
	return _phase + 1


func is_exposed(tick: int) -> bool:
	return _exposed_from >= 0 and tick >= _exposed_from and tick < _exposed_from + _exposed_ticks


## Detached read model; zero before a committed exposure or after expiry.
func exposed_remaining(tick: int) -> int:
	return _exposed_from + _exposed_ticks - tick if is_exposed(tick) else 0


func exposed_total(tick: int) -> int:
	return _exposed_ticks if is_exposed(tick) else 0


func exposure_bonus_ready() -> bool:
	return _exposure_bonus_ready


func clear_exposure_bonus() -> void:
	_exposure_bonus_ready = false


## Returns the adds to schedule now. `actor_of` maps a spawn id to its actor.
func step(host: SimulationHost, result: StepResult, player: ActorRef, wave: int,
		actor_of: Callable, pending_ids: Array[StringName] = [], reserve_id: Callable = Callable(), spawner: SpawnService = null) -> Array[WaveEntry]:
	var adds: Array[WaveEntry] = []
	var state := host.actor_state(boss)
	if not is_active() or state == null or not state.is_alive():
		return adds
	var support: Dictionary = _record.get("support_pulse", {})
	if not support.is_empty():
		var elapsed := result.tick + 1 - _spawned_tick
		if elapsed > 0 and elapsed % int(support["every_ticks"]) == 0:
			host.heal_friendly_area(result, boss, support["action_id"], support["radius"],
				support["ally_bps"], support["boss_bps"])
		return adds
	_fight_ticks += 1
	_watch_summon_deaths(result, actor_of)
	_watch_exposed(result)
	var phases: Array = _record["phases"]
	# One hit can cross several thresholds; each phase still enters once, in order.
	while _phase + 1 < phases.size() and state.hp() * StatRegistry.BPS <= state.max_hp() * int(phases[_phase + 1]["enter_hp_bps"]):
		_phase += 1
		_enter(phases[_phase], wave, adds)
		if phases[_phase].get("open_rifts", false):
			_open_rifts(host, reserve_id, adds)
	if _record.has("max_hp"):
		_update_stats(host, state)
		_update_mitigation(host, result.tick, actor_of, adds)
	_collect_reinforcements(host, player, result, wave, adds, actor_of, pending_ids, reserve_id)
	if spawner != null and _record.has("rifts"):
		for event: SimEvent in result.events:
			if (event.actor.equals(boss) and event.type == SimEvent.AREA_UTILITY_RELEASED
					and event.action_def_id == _record.get("rift_release", &"")):
				_open_rifts(host, reserve_id, adds)
		_rifts.update(host, result, _record["rifts"], wave, spawner, reserve_id, adds)
	var queued := pending_ids.duplicate()
	for entry: WaveEntry in adds:
		if entry.spawn_id != &"":
			queued.append(entry.spawn_id)
	if _phase >= 0 and not (bool(_exposed.get("locks_attacks", false)) and is_exposed(result.tick + 1)):
		if _record.has("rotation"):
			_pattern.step(host, result, boss, player, _spawned_tick, _record, phases[_phase])
		else:
			_request_ability(host, player, phases[_phase], actor_of, queued)
	return adds


func retire_rifts(host: SimulationHost, spawner: SpawnService) -> void:
	var config: Dictionary = _record.get("rifts", {})
	if not config.is_empty():
		_rifts.retire(host, spawner, config.get("clean_adds_on_parent_death", false))


func _open_rifts(host: SimulationHost, reserve_id: Callable, adds: Array[WaveEntry]) -> void:
	var config: Dictionary = _record["rifts"]
	_rifts.open(host, config["count"], config["source"], reserve_id, adds)


func _request_ability(host: SimulationHost, player: ActorRef, phase_data: Dictionary,
		actor_of: Callable, pending_ids: Array[StringName]) -> void:
	var secondary: Dictionary = phase_data.get("secondary", {})
	var primary_ready := _fight_ticks >= _ability_due
	var secondary_ready := not secondary.is_empty() and _fight_ticks >= _secondary_due
	# Try the older deadline first. Range is specific to the ability: leave an
	# out-of-reach cast due without keeping the other due cast from being tried.
	if secondary_ready and (not primary_ready or _secondary_due <= _ability_due):
		if _request_secondary(host, player, secondary) != IntentRejection.OUT_OF_REACH:
			return
		secondary_ready = false
	if primary_ready and _request_primary(host, player, phase_data, actor_of, pending_ids) != IntentRejection.OUT_OF_REACH:
		return
	if secondary_ready:
		_request_secondary(host, player, secondary)


func _request_secondary(host: SimulationHost, player: ActorRef, secondary: Dictionary) -> StringName:
	var outcome := host.request_scripted_action(boss, player, secondary["ability"])
	if outcome == &"":
		_secondary_due = _fight_ticks + int(secondary["every_ticks"])
	return outcome


func _request_primary(host: SimulationHost, player: ActorRef, phase_data: Dictionary,
		actor_of: Callable, pending_ids: Array[StringName]) -> StringName:
	var ability: Variant = phase_data["ability"]
	var action_id: StringName = ability[_ability_index % ability.size()] if ability is Array else ability
	var summon: Dictionary = _record["actions"][action_id].get("summon", {})
	var exhausted := false
	if summon.has("live_limit"):
		exhausted = _live_count(host, action_id, actor_of, pending_ids) >= int(summon["live_limit"])
	elif not summon.is_empty():
		exhausted = _summoned_by_action.get(action_id, 0) >= int(summon["limit"])
	var outcome := &"" if exhausted else host.request_scripted_action(boss, player, action_id)
	if outcome == &"":
		_ability_index += 1
		_ability_due = _fight_ticks + int(phase_data["every_ticks"])
	return outcome


func _live_count(host: SimulationHost, action_id: StringName, actor_of: Callable,
		pending_ids: Array[StringName]) -> int:
	var kept: Array[StringName] = []
	for spawn_id: StringName in _live_summons.get(action_id, []):
		var state := host.actor_state(actor_of.call(spawn_id))
		if (state != null and state.is_alive()) or pending_ids.has(spawn_id):
			kept.append(spawn_id)
	_live_summons[action_id] = kept
	return kept.size()


func _collect_reinforcements(host: SimulationHost, player: ActorRef, result: StepResult,
		wave: int, adds: Array[WaveEntry], actor_of: Callable, pending_ids: Array[StringName],
		reserve_id: Callable) -> void:
	for event: SimEvent in result.events:
		if event.type != SimEvent.AREA_UTILITY_RELEASED or not event.actor.equals(boss):
			continue
		var action: Dictionary = _record["actions"].get(event.action_def_id, {})
		var group: Dictionary = action.get("summon", {})
		if group.is_empty():
			continue
		if group.has("live_limit"):
			_collect_live_summons(host, player, event.action_def_id, group, wave, adds,
				actor_of, pending_ids, reserve_id)
			continue
		var count: int = _summoned_by_action.get(event.action_def_id, 0)
		var amount := mini(int(group["count"]), int(group["limit"]) - count)
		for index: int in amount:
			var entry := WaveEntry.create(&"", group["archetype_id"], wave)
			entry.rewardless = true
			adds.append(entry)
		_summoned_by_action[event.action_def_id] = count + amount


func _collect_live_summons(host: SimulationHost, player: ActorRef, action_id: StringName,
		group: Dictionary, wave: int, adds: Array[WaveEntry], actor_of: Callable,
		pending_ids: Array[StringName], reserve_id: Callable) -> void:
	if not reserve_id.is_valid():
		return
	var count := _live_count(host, action_id, actor_of, pending_ids)
	var amount := mini(int(group["count"]), int(group["live_limit"]) - count)
	var owner := host.actor_snapshot(boss)
	var hero := host.actor_snapshot(player)
	if owner == null or hero == null:
		return
	var tangent := hero.actor.position.direction_to(owner.actor.position).orthogonal()
	if tangent.is_zero_approx():
		tangent = Vector2.UP
	var first_side := -1.0
	if count == 1:
		var existing: Array = _live_summons[action_id]
		var sibling := host.actor_snapshot(actor_of.call(existing[0]))
		if sibling != null and (sibling.actor.position - owner.actor.position).dot(tangent) < 0.0:
			first_side = 1.0
	for index: int in amount:
		var id: StringName = reserve_id.call()
		var entry := WaveEntry.create(id, group["archetype_id"], group.get("scale_wave", wave))
		entry.rewardless = true
		entry.bypass_cap = _record.has("max_hp")
		# The spawner chooses the nearest eligible stationary placement to this
		# preferred boss-side point using the player's actual position on placement.
		entry.position = owner.actor.position + tangent * 72.0 * (first_side if index == 0 else -first_side)
		adds.append(entry)
		_live_summons[action_id].append(id)


func _enter(data: Dictionary, wave: int, adds: Array[WaveEntry]) -> void:
	var every: int = data.get("every_ticks", 0)
	# A phase with a shorter cadence may pull a pending cast forward.
	_ability_due = (_fight_ticks + int(data.get("first_ticks", every)) - (1 if data.has("first_ticks") else 0)
		if _phase == 0 else mini(_ability_due, _fight_ticks + every))
	var secondary: Dictionary = data.get("secondary", {})
	if not secondary.is_empty():
		_secondary_due = _fight_ticks + int(secondary["every_ticks"])
	_cadence = data.get("interval_ticks", _cadence)
	var group: Dictionary = data.get("adds", {})
	if group.is_empty():
		return
	for index: int in int(group["count"]):
		var entry := WaveEntry.create(StringName("w%dc%dadd%d" % [wave, spawn_cycle, _add_counter]),
			group["archetype_id"], group["scale_wave"])
		_add_counter += 1
		entry.edge = index % AreaBossContent.ADD_EDGE_COUNT
		entry.bypass_cap = not _record.has("rotation")
		entry.rewardless = group.get("rewardless", false)
		adds.append(entry)
		if data.has("guard_reduction_bps"):
			_guard_bps = data["guard_reduction_bps"]
			_guard_ids.append(entry.spawn_id)


## Phase 4 has removed dead actors already, but their spawn bindings are retained
## through this step. Consume the owned identity before a live-cap query prunes it.
func _watch_summon_deaths(result: StepResult, actor_of: Callable) -> void:
	for action_id: StringName in _live_summons:
		var group: Dictionary = _record["actions"][action_id]["summon"]
		if not group.get("banks_exposure_bonus", false):
			continue
		var ids: Array = _live_summons[action_id]
		for event: SimEvent in result.events:
			if event.type != SimEvent.ACTOR_DIED or event.tick != result.tick or event.attempt_id != result.attempt_id:
				continue
			if event.actor.generation != boss.generation:
				continue
			for spawn_id: StringName in ids:
				var spawned_ref: ActorRef = actor_of.call(spawn_id)
				if event.actor.equals(spawned_ref):
					ids.erase(spawn_id)
					_exposure_bonus_ready = true
					break


func _watch_exposed(result: StepResult) -> void:
	for event: SimEvent in result.events:
		if not event.actor.equals(boss):
			continue
		var data: Dictionary = _record["actions"].get(event.action_def_id, {})
		if not data.has("exposed"):
			continue
		var exposure: Dictionary = data["exposed"]
		if exposure.get("locks_attacks", false):
			# W8: only a real damaging-area release, even a miss, can expose.
			# Its own impact tick is not yet part of the vulnerability window.
			if event.type == SimEvent.AREA_UTILITY_RELEASED and _exposed_from != event.tick + 1:
				_exposed = exposure
				_exposed_from = event.tick + 1
				_exposed_ticks = int(exposure["ticks"])
				var bonus_ticks := int(exposure.get("bonus_ticks", 0))
				if bonus_ticks > 0 and _exposure_bonus_ready:
					_exposed_ticks += bonus_ticks
					clear_exposure_bonus()
		elif event.type == SimEvent.ACTION_STARTED:
			# Preserve the previously shipped Quarry timing.
			_exposed = exposure
			_exposed_from = event.area_impact_tick
			_exposed_ticks = int(exposure["ticks"])


## Takes effect from the next tick. Adds returned this step are not registered yet.
func _update_mitigation(host: SimulationHost, tick: int, actor_of: Callable,
		scheduled: Array[WaveEntry]) -> void:
	var locks_attacks := bool(_exposed.get("locks_attacks", false))
	var exposure_tick := tick + 1 if locks_attacks else tick
	var exposed := is_exposed(exposure_tick)
	if locks_attacks and exposed and exposure_tick == _exposed_from:
		host.inhibit_actor_attacks(boss, _exposed_from + _exposed_ticks - 1)
	host.set_actor_damage_taken(boss, int(_exposed["damage_taken_bps"]) if exposed else StatRegistry.BPS)
	var frontal: Dictionary = _record.get("frontal", {})
	if frontal.is_empty():
		return
	var reduction: int = frontal["reduction_bps"]
	var guarded := not scheduled.is_empty() and not _guard_ids.is_empty()
	for spawn_id: StringName in _guard_ids:
		guarded = guarded or host.actor_state(actor_of.call(spawn_id)) != null
	if exposed:
		reduction = 0
	elif guarded:
		reduction = _guard_bps
	host.set_actor_frontal_reduction(boss, reduction, frontal["arc_degrees"])


func _update_stats(host: SimulationHost, state: ActorCombatState) -> void:
	var stacks := 0
	var enrage_start: int = _record.get("soft_enrage_start_ticks", AreaBossContent.SOFT_ENRAGE_START_TICKS)
	if _fight_ticks >= enrage_start:
		@warning_ignore("integer_division")
		stacks = 1 + (_fight_ticks - enrage_start) / AreaBossContent.SOFT_ENRAGE_STEP_TICKS
	var cadence_changed := _applied_cadence != _cadence
	if stacks == _enrage_stacks and not cadence_changed:
		return
	var rows: Array[TypedStatContribution] = []
	if stacks > 0:
		for entry: Array in [[StatRegistry.PHYSICAL_ATK, "patk"], [StatRegistry.MAGIC_ATK, "matk"]]:
			@warning_ignore("integer_division")
			var bonus: int = int(_record[entry[1]]) * AreaBossContent.SOFT_ENRAGE_ATK_BPS * stacks / StatRegistry.BPS
			rows.append(TypedStatContribution.create(&"soft_enrage", entry[0], StatRegistry.FLAT, bonus))
	_enrage_stacks = stacks
	if host.queue_stat_change_v101(boss, state.level(), rows, _cadence if cadence_changed else 0) == &"":
		_applied_cadence = _cadence
