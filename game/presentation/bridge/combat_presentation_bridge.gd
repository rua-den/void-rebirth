class_name CombatPresentationBridge
extends RefCounted
## Scope filtering and routing for the live presentation. This bridge has no
## application/session mutation API. Keep the existing per-tick observation:
## frame interpolation must not discard reversals, spawn/death or contact cues.

static func observe_snapshot(view: ArenaView, snapshot: SimulationSnapshot) -> void:
	if view != null:
		view.render(snapshot, true)


static func apply_resolved(view: ArenaView, events: Array[Dictionary], model: Dictionary) -> Array[Dictionary]:
	var accepted: Array[Dictionary] = []
	if view == null or not _active(model):
		return accepted
	var typed: bool = bool(model.get("v101", false))
	for event: Dictionary in events:
		if _matches(event, model, false) and bool(event.get("typed", false)) == typed:
			accepted.append(event)
	if not accepted.is_empty():
		view.set_area(StringName(model.get("area_id", &"area_01")))
		if typed:
			view.apply_typed_combat_events(accepted)
		else:
			view.apply_live_combat_events(accepted)
	return accepted


static func matches_published(event: Dictionary, model: Dictionary) -> bool:
	return _active(model) and _matches(event, model, true)


static func _active(model: Dictionary) -> bool:
	return String(model.get("app_state", "")) in ["RUNNING", "PAUSED", "FAILED"]


static func _matches(event: Dictionary, model: Dictionary, published: bool) -> bool:
	var generation: int = int(event.get("session_generation", event.get("generation", -1))) if published else int(event.get("generation", -1))
	return generation == int(model.get("generation", -1)) and int(event.get("attempt_id", -1)) == int(model.get("attempt_id", -1)) and String(event.get("character_id", "")) == String(model.get("selected_character_id", ""))
