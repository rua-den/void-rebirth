extends RefCounted
## Dagger-only retiming of existing locked whole-body poses, not a combat clock.
## First beat uses the shorter crossing key; third keeps the full downward follow-through.
const NORMAL_CLIP := "heavy_slash"
const ACTIVE_CLIP := "combo_3"
const NORMAL_KEYS: Array[float] = [0.38]
const ACTIVE_KEYS: Array[float] = [0.165, 0.55, 0.92]
const PRECONTACT_FRACTION := 0.78


static func clip(active: bool) -> String:
	return ACTIVE_CLIP if active else NORMAL_CLIP


static func phase_at(tick: int, start: int, end: int, plan: Array[int], confirmed: int,
		active: bool, duration: float) -> float:
	var keys := ACTIVE_KEYS if active else NORMAL_KEYS
	if plan.size() != keys.size() or tick < start or tick >= end:
		return -1.0
	var previous_tick := start
	var previous_key := 0.0
	for i: int in plan.size():
		# When the next real result is absent, keep the blade before its
		# contact key even if the planned tick has already been reached.
		if tick <= plan[i] or i > confirmed:
			var fraction := clampf(float(tick - previous_tick) / float(maxi(1, plan[i] - previous_tick)), 0.0, 1.0)
			if i > confirmed:
				fraction *= PRECONTACT_FRACTION
			return lerpf(previous_key, keys[i], fraction)
		previous_tick = plan[i]
		previous_key = keys[i]
	return lerpf(previous_key, duration,
		clampf(float(tick - previous_tick) / float(maxi(1, end - previous_tick)), 0.0, 1.0))
