class_name CombatVisualProjection
extends RefCounted
## Presentation-only value projection of ordered resolved combat events.
## The application owns attempt validation; this object has no simulation host,
## scene nodes, gameplay mutations or presentation timing authority.

const _TYPED_PHASES := {
	SimEvent.FRIENDLY_HEAL_PULSE: &"friendly_heal_pulse",
	SimEvent.ALLY_HEALED: &"ally_healed",
	SimEvent.ACTION_STARTED: &"start",
	SimEvent.ACTION_CANCELLED: &"cancel",
	SimEvent.PROJECTILE_RELEASED: &"release",
	SimEvent.ATTACK_HIT: &"impact",
	SimEvent.ACTION_MISSED: &"miss",
	SimEvent.ACTOR_DIED: &"death",
}

var _positions: Dictionary = {}
var _last_tick: int = -1


func prime(snapshot: SimulationSnapshot) -> void:
	_positions = actor_positions(snapshot)


func clear() -> void:
	_positions.clear()
	_last_tick = -1


func clear_positions() -> void:
	_positions.clear()


func positions_empty() -> bool:
	return _positions.is_empty()


func prepare(result: StepResult, terminal: bool, snapshot: SimulationSnapshot) -> Array[Dictionary]:
	if result.tick <= _last_tick:
		return []
	_last_tick = result.tick
	var positions: Dictionary = actor_positions(snapshot)
	var rows: Array[Dictionary] = resolved_events(result, positions, _positions)
	_positions = {} if terminal else positions
	return rows


static func actor_positions(snapshot: SimulationSnapshot) -> Dictionary:
	var positions: Dictionary = {}
	for entry: CombatantSnapshot in snapshot.actors:
		positions[entry.actor.actor.actor_id] = entry.actor.position
	return positions


## Projection only: no mutable ActorRef, SimEvent or domain state escapes through this signal.
static func resolved_events(result: StepResult, positions: Dictionary = {}, previous_positions: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if result == null:
		return rows
	for event: SimEvent in result.events:
		if event == null or event.actor == null or event.actor.is_none():
			continue
		if event.attempt_id != result.attempt_id or event.character_id != result.character_id or event.actor.generation != result.generation:
			continue
		if event.typed:
			if event.tick != result.tick or not _TYPED_PHASES.has(event.type):
				continue
			if event.type == SimEvent.PROJECTILE_RELEASED and not _valid_trajectory(event):
				continue
		elif event.type != SimEvent.ATTACK_HIT and event.type != SimEvent.ACTOR_DIED:
			continue
		var has_target := event.type not in [SimEvent.ACTOR_DIED, SimEvent.FRIENDLY_HEAL_PULSE]
		if has_target and (event.other_actor == null or event.other_actor.is_none() or event.other_actor.generation != result.generation):
			continue
		var row: Dictionary = {
			"type": event.type,
			"generation": result.generation,
			"attempt_id": event.attempt_id,
			"character_id": event.character_id,
			"event_id": event.event_id,
			"tick": event.tick,
			"actor_id": event.actor.actor_id,
		}
		_add_visual_anchor(row, "actor", event.actor.actor_id, positions, previous_positions)
		if has_target:
			row["target_id"] = event.other_actor.actor_id
			if event.type == SimEvent.ATTACK_HIT:
				row["formula_damage"] = event.amount
				row["critical"] = event.critical
				row["burn_pulse"] = event.delivery_kind == StatusDef.BURN
			_add_visual_anchor(row, "target", event.other_actor.actor_id, positions, previous_positions)
		if event.typed:
			_add_typed_fields(row, event)
		row.make_read_only()
		rows.append(row)
	rows.make_read_only()
	return rows


static func _valid_trajectory(event: SimEvent) -> bool:
	var path := event.trajectory
	var origin: Variant = path.get("origin")
	var endpoint: Variant = path.get("endpoint")
	var arrival: Variant = path.get("arrival_tick")
	var expiry: Variant = path.get("expiry_tick")
	if path.get("contact_policy") == ActionDef.FIRST_ELIGIBLE_CONTACT:
		var duration: Variant = path.get("travel_ticks_exact")
		if not (duration is float and is_finite(duration) and duration > 0.0):
			return false
	return (event.delivery_kind == ActionDef.PROJECTILE and event.action_sequence > 0
		and event.tick == event.release_tick and origin is Vector2 and origin.is_finite()
		and endpoint is Vector2 and endpoint.is_finite() and typeof(arrival) == TYPE_INT
		and typeof(expiry) == TYPE_INT and arrival > event.release_tick and expiry > event.release_tick)


static func _add_typed_fields(row: Dictionary, event: SimEvent) -> void:
	row["typed"] = true
	row["phase"] = _TYPED_PHASES[event.type]
	if event.type == SimEvent.ACTOR_DIED:
		return
	row["action_instance_id"] = event.action_sequence
	row["action_def_id"] = event.action_def_id
	row["origin_family_id"] = event.origin_family_id
	if event.type == SimEvent.FRIENDLY_HEAL_PULSE:
		if event.area_shape != null:
			row["support_radius"] = event.area_shape.radius
		return
	if event.type == SimEvent.ALLY_HEALED:
		row["healed_hp"] = event.amount
		return
	if event.rampage_extensions > 0:
		row["rampage_extensions"] = event.rampage_extensions
	if event.frenzy_fork:
		row["frenzy_fork"] = true
	if event.type == SimEvent.ATTACK_HIT and event.mastery_secondary:
		# Keep the causal action identity, not the parent's flight/impact
		# ordinal or contact point. This is a new instant hit at its victim.
		row["mastery_secondary"] = true
		row["delivery_kind"] = ActionDef.INSTANT
		row["applied_damage"] = event.applied_damage
		row["killed"] = event.killed
		if event.swept_target_center.is_finite():
			row["target_position"] = event.swept_target_center
			row["target_position_source"] = &"resolved_mastery_secondary"
		return
	row["delivery_kind"] = event.delivery_kind
	row["start_tick"] = event.start_tick
	row["release_tick"] = event.release_tick
	row["end_tick"] = event.end_tick
	if event.impact_index >= 0:
		row["impact_index"] = event.impact_index
	if event.area_shape != null and event.delivery_kind != StatusDef.BURN:
		row["area_warning_tick"] = event.area_warning_tick
		row["area_impact_tick"] = event.area_impact_tick
		row["area_shape"] = _area_values(event.area_shape)
		row["area_telegraph_identity"] = event.area_telegraph_identity
		row["area_zone_duration_ticks"] = event.area_zone_duration_ticks
		row["area_zone_pulse_interval_ticks"] = event.area_zone_pulse_interval_ticks
		if event.area_pulse_index >= 0:
			row["area_pulse_index"] = event.area_pulse_index
	if event.area_detached:
		row["area_detached"] = true
	if event.area_follows_caster:
		row["area_follows_caster"] = true
	match event.type:
		SimEvent.ACTION_STARTED:
			row["action_category"] = event.action_category
			if event.action_category == ActionDef.CLASS_ACTIVE and not event.planned_impact_ticks.is_empty():
				var detached := event.planned_impact_ticks.duplicate()
				detached.make_read_only()
				row["planned_impact_ticks"] = detached
			elif event.origin_family_id == &"dagger" and event.delivery_kind == ActionDef.MELEE:
				var ticks := event.planned_impact_ticks
				if (ticks.size() == 3 and ticks[0] == event.release_tick and ticks[0] >= event.start_tick
						and ticks[0] < ticks[1] and ticks[1] < ticks[2] and ticks[2] < event.end_tick):
					var detached := ticks.duplicate()
					detached.make_read_only()
					row["planned_impact_ticks"] = detached
		SimEvent.ATTACK_HIT:
			row["impact_index"] = maxi(0, event.impact_index)
			row["applied_damage"] = event.applied_damage
			row["killed"] = event.killed
			if event.swept_target_center.is_finite():
				# A lethal moving target may already be absent from the latest
				# snapshot. Use the center seen by the authoritative contact tick.
				row["target_position"] = event.swept_target_center
				row["target_position_source"] = &"resolved_swept_contact"
			if event.projectile_contact_point.is_finite():
				row["projectile_contact_point"] = event.projectile_contact_point
				if event.projectile_continues:
					row["projectile_continues"] = true
			if event.area_facing != Vector2.ZERO:
				row["area_facing"] = event.area_facing
		SimEvent.ACTION_MISSED:
			row["miss_reason"] = event.miss_reason
		SimEvent.PROJECTILE_RELEASED:
			var trajectory := event.trajectory.duplicate()
			trajectory.make_read_only()
			row["trajectory"] = trajectory


## Detached values of the published warning geometry (never the ImpactShape itself).
static func _area_values(shape: ImpactShape) -> Dictionary:
	var offsets := shape.offsets.duplicate()
	var values := {"kind": int(shape.kind), "center": shape.center, "facing": shape.facing,
		"radius": shape.radius, "inner_radius": shape.inner_radius, "range_units": shape.range_units,
		"width": shape.width, "half_angle_radians": shape.half_angle_radians, "offsets": offsets}
	values.make_read_only()
	return values


## Current state records are not combat events. Do not feed these to resolved_events.
static func current_scope(status: StringName, generation: int = -1, attempt: int = -1,
		character: StringName = &"", next_tick: int = 0) -> Dictionary:
	var actions: Array[Dictionary] = []
	var areas: Array[Dictionary] = []
	var flights: Array[Dictionary] = []
	actions.make_read_only()
	areas.make_read_only()
	flights.make_read_only()
	var absent := {}
	absent.make_read_only()
	var row := {"status": status, "generation": generation, "attempt_id": attempt,
		"character_id": character, "next_tick": next_tick, "resolved_tick": next_tick - 1,
		"actions": actions, "areas": areas, "flights": flights,
		"collapse_shape": absent, "collapse_future_shape": absent}
	row.make_read_only()
	return row


static func current_common(action: ActionInstance, team: int, fan: int = 0) -> Dictionary:
	return {"actor_id": action.source.actor_id, "target_id": action.target.actor_id,
		"source_team": team, "action_def_id": action.definition.action_id,
		"origin_family_id": action.definition.origin_family_id, "action_category": action.definition.category,
		"delivery_kind": action.definition.delivery_kind, "sequence": action.sequence,
		"action_instance_id": action.presentation_sequence(fan), "start_tick": action.start_tick,
		"release_tick": action.release_tick, "end_tick": action.end_tick,
		"impact_index": action.impact_index, "fan_index": fan}


static func current_area(action: ActionInstance, team: int, kind: StringName,
		shape: ImpactShape = null) -> Dictionary:
	var row := current_common(action, team)
	var warning := action.area_telegraph
	row.merge({"kind": kind, "area_telegraph_identity": warning.get_identity(),
		"area_shape": _area_values(warning.get_shape() if shape == null else shape),
		"area_warning_tick": warning.get_warning_tick(), "area_impact_tick": warning.get_impact_tick(),
		"area_detached": action.detached, "area_follows_caster": action.definition.area_follows_caster,
		"area_boss": warning.is_boss()})
	return row


static func current_flight(record: Dictionary) -> Dictionary:
	var action: ActionInstance = record.action
	var row := current_common(action, record.source_team, record.fan_index)
	var path: Dictionary = record.trajectory.duplicate()
	path.make_read_only()
	row.merge({"trajectory": path, "due_tick": record.due_tick,
		"guided_segment": record.guided_segment.duplicate()})
	row.make_read_only()
	return row


static func current_before(a: Dictionary, b: Dictionary) -> bool:
	for key: String in ["sequence", "impact_index", "fan_index"]:
		if a[key] != b[key]:
			return a[key] < b[key]
	if a.get("kind", &"") != b.get("kind", &""):
		return String(a.get("kind", &"")) < String(b.get("kind", &""))
	return String(a.get("area_telegraph_identity", &"")) < String(b.get("area_telegraph_identity", &""))


static func current_shape(shape: ImpactShape) -> Dictionary:
	if shape != null:
		return _area_values(shape)
	var row := {}
	row.make_read_only()
	return row


static func _add_visual_anchor(row: Dictionary, subject: String, actor_id: int, positions: Dictionary, previous_positions: Dictionary) -> void:
	if positions.has(actor_id):
		row[subject + "_position"] = positions[actor_id]
		row[subject + "_position_source"] = &"resolved_snapshot"
	elif previous_positions.has(actor_id):
		row[subject + "_position"] = previous_positions[actor_id]
		row[subject + "_position_source"] = &"last_known_snapshot"

