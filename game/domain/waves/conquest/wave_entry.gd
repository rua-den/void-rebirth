class_name WaveEntry
extends RefCounted
## One scheduled enemy of a wave. `scale_wave` is the D08 scaling wave (0 = unscaled).
## edge/t of -1 mean "drawn by the spawner" (SpawnRequest.DRAW).

var spawn_id: StringName = &""
var profile_id: StringName = &""
var scale_wave: int = 0
var edge: int = -1
var t: float = -1.0
var bypass_cap: bool = false
var uses_reserved_capacity: bool = false
## Scheduled local placement. Infinite position uses the ordinary edge placement.
var position: Vector2 = Vector2.INF
var due_tick: int = 0
## A local spawn uses no cadence slot and occupies the cap after this many ticks.
var cap_grace_ticks: int = 0
## Reinforcements and boss descendants never earn kill rewards or elite promotion.
var rewardless: bool = false


static func create(p_spawn_id: StringName, p_profile_id: StringName, p_scale_wave: int) -> WaveEntry:
	var entry := WaveEntry.new()
	entry.spawn_id = p_spawn_id
	entry.profile_id = p_profile_id
	entry.scale_wave = p_scale_wave
	return entry
