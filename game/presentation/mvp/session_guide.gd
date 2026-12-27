extends RefCounted
## Derived hints only. No input interception, timer, profile mutation or simulation calls.
var _enabled := {}
var _combat_intro_done := {}


func observe(model: Dictionary) -> void:
	if model.get("app_state", "") in ["FAILED", "CLEARED", "WON"]:
		_combat_intro_done[String(model.get("selected_character_id", ""))] = true


func begin(model: Dictionary, fresh: bool) -> void:
	var id := String(model.get("selected_character_id", ""))
	if fresh and not id.is_empty():
		_enabled[id] = true


func active(model: Dictionary) -> bool:
	return _enabled.get(String(model.get("selected_character_id", "")), false)


func caption(model: Dictionary) -> String:
	if active(model):
		return "Dismiss tips"
	return "Replay tips" if _enabled.has(String(model.get("selected_character_id", ""))) else "Guide"


func toggle(model: Dictionary) -> void:
	var id := String(model.get("selected_character_id", ""))
	if not id.is_empty():
		_enabled[id] = not active(model)
		if _enabled[id]:
			_combat_intro_done.erase(id)


func hint(model: Dictionary, drop: bool) -> String:
	if not active(model) or not String(model.get("save_notice", "")).is_empty():
		return ""
	match String(model.get("app_state", "")):
		"MENU":
			if String(model.get("weapon_family", "")).is_empty():
				return "Open PACK and equip a weapon."
			if not model.get("can_start", false):
				return ""
			return "%s · Press START" % model.get("area_name", "Selected area")
		"RUNNING":
			if model.get("boss", {}).get("present", false) or model.get("presentation_paused", false):
				return ""
			if not model.get("floor_loot", []).is_empty():
				return "Make space, then Pick Up All."
			if drop:
				return "Open PACK to compare your drop."
			if not _combat_intro_done.has(String(model.get("selected_character_id", ""))) and not model.get("w2_weapon_active", {}).is_empty():
				return "Auto attacks · Q requests weapon skill"
	return ""


func pack_hint(model: Dictionary, selection: Dictionary) -> String:
	if not active(model) or not String(model.get("save_notice", "")).is_empty():
		return ""
	if selection.get("selected", {}).is_empty():
		return "Select a weapon to inspect it."
	if selection.get("can_take", false) and selection["selected"].get("equip_eligible", false):
		return "TAKE moves this to your Pack."
	if selection.get("can_equip", false):
		return "Check Changes, then EQUIP."
	if not String(selection.get("lock_reason", "")).is_empty():
		return String(selection["lock_reason"])
	return "Compare Changes and Rolls."
