class_name EncounterRifts
extends RefCounted
## Source-owned reinforcement clocks. The spawner still owns actor registration.

const SUMMON_INTERVAL: int = 360

class Source extends RefCounted:
	var id: StringName
	var anchor: Vector2
	var due: int = -1
	var summoned: bool = false
	var adds: Array[StringName] = []

var _sources: Array[Source] = []


func open(host: SimulationHost, count: int, profile: StringName, reserve_id: Callable,
		entries: Array[WaveEntry]) -> void:
	if not _sources.is_empty() or not reserve_id.is_valid():
		return
	var bounds := host.arena_safe_half_extents() - Vector2.ONE * ArenaCollapse.INTERACTION_MARGIN
	for index: int in count:
		var source := Source.new()
		source.id = reserve_id.call()
		source.anchor = Vector2(-120.0, -bounds.y) if index == 0 else Vector2(120.0, bounds.y)
		_sources.append(source)
		entries.append(_entry(source.id, profile, source.anchor, 0))


func update(host: SimulationHost, result: StepResult, config: Dictionary, wave: int,
		spawner: SpawnService, reserve_id: Callable, entries: Array[WaveEntry]) -> void:
	var bounds := host.arena_safe_half_extents() - Vector2.ONE * ArenaCollapse.INTERACTION_MARGIN
	var pending := spawner.pending_ids()
	for source: Source in _sources:
		var ref := spawner.actor_for(source.id)
		if host.actor_state(ref) == null:
			if not pending.has(source.id):
				_cancel_pending(source.adds, spawner)
			continue
		var position := source.anchor.clamp(-bounds, bounds)
		host.update_summon_anchor(ref, position)
		if source.due < 0:
			source.due = result.tick + SUMMON_INTERVAL
		if result.tick >= source.due and not (source.summoned and config.get("summon_once", false)):
			source.due = result.tick + SUMMON_INTERVAL
			if not _has_adds(source, host, spawner, pending):
				source.summoned = true
				source.adds.clear()
				for id: StringName in config["adds"]:
					var spawn_id: StringName = reserve_id.call()
					source.adds.append(spawn_id)
					entries.append(_entry(spawn_id, id, position, mini(wave, 20)))
		host.set_summon_due(ref, -1 if source.summoned and config.get("summon_once", false) else source.due)


func retire(host: SimulationHost, spawner: SpawnService, clean_adds: bool) -> void:
	for source: Source in _sources:
		spawner.cancel(source.id)
		host.remove_actor(spawner.actor_for(source.id))
		_cancel_pending(source.adds, spawner)
		if clean_adds:
			for id: StringName in source.adds:
				host.remove_actor(spawner.actor_for(id))
	_sources.clear()


static func _entry(id: StringName, profile: StringName, position: Vector2, wave: int) -> WaveEntry:
	var entry := WaveEntry.create(id, profile, wave)
	entry.position = position
	entry.rewardless = true
	entry.uses_reserved_capacity = true
	return entry


static func _cancel_pending(ids: Array[StringName], spawner: SpawnService) -> void:
	for id: StringName in ids:
		spawner.cancel(id)


static func _has_adds(source: Source, host: SimulationHost, spawner: SpawnService,
		pending: Array[StringName]) -> bool:
	for id: StringName in source.adds:
		if pending.has(id) or host.actor_state(spawner.actor_for(id)) != null:
			return true
	return false
