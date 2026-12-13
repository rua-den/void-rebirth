class_name SpawnAccounting
extends RefCounted
## Value copy of spawn bookkeeping for one generation. Invariant (balanced()):
## accepted_total == pending + placed_total + cancelled_total + failed_total, so a request
## can never vanish. Requests refused at enqueue are counted in rejected_total only.

var accepted_total: int = 0
var pending: int = 0
var placed_total: int = 0
var cancelled_total: int = 0
var failed_total: int = 0
var rejected_total: int = 0
var deferred_events: int = 0
## Living enemies observed at the last process() call.
var live: int = 0


func balanced() -> bool:
	return accepted_total == pending + placed_total + cancelled_total + failed_total


## True when nothing is pending: the F07 "no pending spawns" half of wave completion (D01).
func drained() -> bool:
	return pending == 0
