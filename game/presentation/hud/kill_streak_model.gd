extends RefCounted
## Presentation-only: the simulation supplies both the kills and the clock.

const WINDOW_TICKS := 180
const SHOW_FROM := 5
const MILESTONES := [10, 25, 50, 100]

var count: int = 0
var _last_kill_tick: int = -1


func advance(tick: int) -> void:
	if _last_kill_tick >= 0 and tick - _last_kill_tick > WINDOW_TICKS:
		reset()


func record_kill(tick: int) -> int:
	if tick < 0 or tick < _last_kill_tick:
		return 0
	advance(tick)
	count += 1
	_last_kill_tick = tick
	return count if count in MILESTONES else 0


func reset() -> void:
	count = 0
	_last_kill_tick = -1
