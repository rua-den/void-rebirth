class_name StepResult
extends RefCounted
## Output of one explicit step. `ran` is false when the host was not running (nothing mutated).

var ran: bool = false
var generation: int = 0
## The tick index this step processed.
var tick: int = 0
var events: Array[SimEvent] = []
var rejections: Array[IntentRejection] = []
