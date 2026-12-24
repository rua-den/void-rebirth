extends RefCounted
## Photosensitivity limit (V101-D78 extended to effects): one key, a target or the arena, may light
## up at most LIMIT times in any second of REAL time, at every game speed. The owner feeds real
## frame time. Bounded: the key that lit up longest ago is forgotten first.

const LIMIT: int = 3
const WINDOW: float = 1.0
const KEY_CAP: int = 48

var _now: float = 0.0
var _lit: Dictionary = {}


func advance(real_delta: float) -> void:
	_now += maxf(real_delta, 0.0)


## True when the key may light up now; that use is then counted.
func allow(key: Variant) -> bool:
	var times: Array = _lit.get(key, [])
	while not times.is_empty() and _now - float(times[0]) >= WINDOW:
		times.pop_front()
	if times.size() >= LIMIT:
		return false
	times.append(_now)
	_lit.erase(key)
	_lit[key] = times
	if _lit.size() > KEY_CAP:
		_lit.erase(_lit.keys()[0])
	return true


func clear() -> void:
	_lit.clear()
