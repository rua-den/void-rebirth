class_name SpawnRequest
extends RefCounted
## One enemy spawn request scoped to a generation (run attempt). `spawn_id` follows D11-c
## ("w{wave}c{cycle}s{index}"). edge/t of -1 mean "draw from the spawn RNG stream" (D11-d);
## explicit values pin the placement (for example the boss at top-center: edge 0, t 0.5).
## `bypass_cap` is for boss-wave adds (D01) only.

var generation: int = 0
var spawn_id: StringName = &""
var profile_id: StringName = &""
var level: int = 1
var edge: int = -1
var t: float = -1.0
var bypass_cap: bool = false

## Exact sentinel for "draw from the spawn RNG stream". Any other edge/t must be valid.
const DRAW: int = -1


func duplicate_request() -> SpawnRequest:
	var copy := SpawnRequest.create(generation, spawn_id, profile_id, level)
	copy.edge = edge
	copy.t = t
	copy.bypass_cap = bypass_cap
	return copy


static func create(p_generation: int, p_spawn_id: StringName, p_profile_id: StringName, p_level: int = 1) -> SpawnRequest:
	var request := SpawnRequest.new()
	request.generation = p_generation
	request.spawn_id = p_spawn_id
	request.profile_id = p_profile_id
	request.level = p_level
	return request


static func make_id(wave: int, cycle: int, index: int) -> StringName:
	return StringName("w%dc%ds%d" % [wave, cycle, index])
