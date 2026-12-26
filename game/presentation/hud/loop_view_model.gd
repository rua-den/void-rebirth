extends RefCounted
## Words and visibility for the Loop Director HUD, derived only from the read model. The panel
## draws exactly what this returns; it decides nothing.

const MODE_COUNTDOWN := "RETRY_COUNTDOWN"
const MODE_BANNER := "ADVANCE_BANNER"


static func status(model: Dictionary) -> Dictionary:
	var loop: Dictionary = model.get("loop", {})
	var app_state := String(model.get("app_state", ""))
	var view := {"visible": not loop.is_empty() and app_state != "MENU", "text": "", "alert": false,
		"cancel": false, "go": "", "stay": false}
	if not view["visible"]:
		return view
	var settings: Dictionary = loop["settings"]
	var target := String(loop.get("target_name", ""))
	var go_label := "GO TO %s" % target.to_upper()
	match String(loop["mode"]):
		MODE_COUNTDOWN:
			var seconds := _seconds(int(loop["retry_ticks_left"]))
			if bool(loop.get("retry_farm", false)):
				view["text"] = "Farm restarts in %d s" % seconds
			else:
				view["text"] = "Retrying in %d s  ·  retry %d of %d" % [
					seconds, int(loop["death_streak"]), int(settings["retry_limit"])]
			view["cancel"] = true
			view["alert"] = true
		MODE_BANNER:
			if bool(loop["go_requested"]):
				view["text"] = "Advancing to %s after this farm cycle" % target
			else:
				var verb := "advancing" if bool(settings["auto_advance"]) else "closing"
				view["text"] = "%s is open  ·  %s in %d s" % [
					target, verb, _seconds(int(loop["banner_ticks_left"]))]
				view["go"] = go_label if bool(loop["go_available"]) else ""
				view["stay"] = true
			view["alert"] = true
		"FARM":
			view["text"] = "Auto farm"
			if String(loop.get("hint_id", "")) == "get_stronger":
				view["text"] = "Auto farm  ·  get stronger, then push on"
			if bool(loop["go_requested"]):
				view["text"] = "Advancing to %s after this farm cycle" % target
			elif bool(loop["go_available"]):
				view["go"] = go_label
			elif String(loop.get("hint_id", "")).is_empty() and model.get("run_mode") == "FARM":
				# The wave plate already shows automatic farming and the cycle.
				view["visible"] = false
		"CONQUEST", "BOSS":
			# A plain conquest needs no chip: the wave plate already says what is happening.
			view["visible"] = int(loop["death_streak"]) > 0
			view["text"] = "Auto run  ·  deaths on this wave: %d" % int(loop["death_streak"])
		"BOSS_REMATCH":
			view["text"] = "Boss rematch"
		_:
			view["text"] = "Auto run stopped" if app_state == "FAILED" else "Auto run off"
			# Retries ran out with nothing to farm (T10): say why the run stopped.
			if app_state == "FAILED" and String(loop.get("hint_id", "")) == "get_stronger":
				view["text"] = "Get stronger, then push on"
				view["alert"] = true
	return view


## Replaces the plain failure line where the strip says more: a countdown is running, or the
## retries ran out. Empty keeps the game's own message.
static func footer(model: Dictionary) -> String:
	var loop: Dictionary = model.get("loop", {})
	if String(model.get("app_state", "")) != "FAILED" or loop.is_empty():
		return ""
	if String(loop.get("mode", "")) == MODE_COUNTDOWN:
		return "Run failed. It restarts by itself; RETRY starts now."
	if String(loop.get("hint_id", "")) == "get_stronger":
		return "Run failed. Press RETRY, or Return to menu to change gear."
	return ""


static func settings_rows(model: Dictionary) -> Dictionary:
	var settings: Dictionary = model.get("loop", {}).get("settings", {})
	if settings.is_empty():
		return {}
	return {"auto_advance": bool(settings["auto_advance"]), "auto_retry": bool(settings["auto_retry"]),
		"retry_limit": int(settings["retry_limit"]),
		"fallback_farm": String(settings["fallback_mode"]) == "best_farm",
		"resume_on_launch": bool(settings["resume_on_launch"])}


static func _seconds(ticks: int) -> int:
	return ceili(ticks / 60.0)
