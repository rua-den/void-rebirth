class_name ConquestEvent
extends RefCounted
## Immutable-by-convention run-level event. `identity` is stable for a logical event so repeated
## delivery can be recognized; a retry has a new attempt_id and therefore new identities
## (D11-c). Required consumer sequence on a conquering tick: wave_completed, then
## conquest_completed (heal/checkpoint/rewards consumers follow this order).

const WAVE_STARTED: StringName = &"wave_started"
const WAVE_COMPLETED: StringName = &"wave_completed"
const CONQUEST_COMPLETED: StringName = &"conquest_completed"
const RUN_FAILED: StringName = &"run_failed"
const BOSS_ENRAGED: StringName = &"boss_enraged"

var type: StringName = &""
var attempt_id: int = 0
## Ephemeral host-generation authority; distinct from persisted per-character attempt_id.
var session_generation: int = 0
## Character that owned the producing session, stamped by the director at event creation.
var character_id: StringName = &""
## Authored area that produced this event; empty only for legacy W2 callers.
var area_id: StringName = &""
var event_id: int = 0
var tick: int = 0
var wave: int = 0
var cycle: int = 0
var identity: StringName = &""
## run_failed only: "player_died" or "spawn_failed".
var reason: StringName = &""
