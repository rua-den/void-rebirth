extends RefCounted
## Presentation model for the equipped weapon-active button. It reads the authoritative status
## (`family`, `action_id`, `remaining_ticks`, `ready`) that the facade publishes and separates a
## real cooldown from "busy" (remaining 0 but another action is running or no target), which the
## host reports as `ready == false` and which flaps about four times a second. Busy is a dim, never
## a cooldown ring, so the button does not flicker. It owns no clock and never advances anything.

enum State { UNAVAILABLE, READY, COOLDOWN, BUSY }

const TICKS_PER_SECOND: int = 60

var _family: StringName = &""
var _action: StringName = &""
var _total_ticks: int = 0
var _cooling: bool = false


## `status` is `read_model.w2_weapon_active`; `held_family` is `read_model.weapon_family`;
## `authored_total_ticks` is the authored base cooldown for that family (0 when unknown).
## Returns `{state, remaining_ticks, total_ticks, fraction, seconds_text, family, action_id}`.
func observe(status: Dictionary, held_family: StringName, authored_total_ticks: int) -> Dictionary:
	var family := _id(status.get("family"))
	var action := _id(status.get("action_id"))
	var ticks_value: Variant = status.get("remaining_ticks")
	var ready_value: Variant = status.get("ready")
	if (status.is_empty() or family == &"" or action == &"" or family != held_family
			or typeof(ticks_value) != TYPE_INT or int(ticks_value) < 0 or typeof(ready_value) != TYPE_BOOL):
		reset()
		return _view(State.UNAVAILABLE, 0, 0, family, action)
	var remaining: int = ticks_value
	if family != _family or action != _action:
		reset()
		_family = family
		_action = action
	if remaining == 0:
		_cooling = false
		_total_ticks = 0
		return _view(State.READY if bool(ready_value) else State.BUSY, 0, 0, family, action)
	if not _cooling:
		# First sight of this cooldown cycle. The authored base is the best total when the first
		# reading is not larger than it; otherwise trust the larger authoritative reading.
		_cooling = true
		_total_ticks = authored_total_ticks if authored_total_ticks >= remaining else remaining
	elif remaining > _total_ticks:
		_total_ticks = remaining
	return _view(State.COOLDOWN, remaining, _total_ticks, family, action)


func reset() -> void:
	_family = &""
	_action = &""
	_total_ticks = 0
	_cooling = false


## "2.4" under ten seconds, whole seconds above; rounded up so the label never shows 0 early.
static func seconds_text(ticks: int) -> String:
	if ticks <= 0:
		return ""
	var tenths := ceili(float(ticks) * 10.0 / float(TICKS_PER_SECOND))
	if tenths >= 100:
		@warning_ignore("integer_division")
		return str((tenths + 9) / 10)
	@warning_ignore("integer_division")
	return "%d.%d" % [tenths / 10, tenths % 10]


static func state_name(state: State) -> String:
	return State.keys()[state].to_lower()


static func _view(state: State, remaining: int, total: int, family: StringName, action: StringName) -> Dictionary:
	var fraction := 0.0
	if state == State.COOLDOWN and total > 0:
		fraction = clampf(float(remaining) / float(total), 0.0, 1.0)
	return {"state": state, "remaining_ticks": remaining, "total_ticks": total, "fraction": fraction,
		"seconds_text": seconds_text(remaining), "family": family, "action_id": action}


static func _id(raw: Variant) -> StringName:
	return StringName(raw) if raw is String or raw is StringName else &""
