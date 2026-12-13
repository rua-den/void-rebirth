class_name StepResult
extends RefCounted
## Output of one explicit step. `ran` is false when the host was not running (nothing mutated).

var ran: bool = false
var generation: int = 0
## Persisted per-character run attempt identity. This may differ from the session generation.
var attempt_id: int = 0
## Character that owned the producing attempt, stamped by the host at start.
var character_id: StringName = &""
## The tick index this step processed.
var tick: int = 0
var events: Array[SimEvent] = []
var rejections: Array[IntentRejection] = []
