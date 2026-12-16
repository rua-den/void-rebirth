class_name ActionDelivery
extends RefCounted
## Attempt-local delivery/impact phase for the existing fixed-step host.
## Input is the trusted scheduler output for this tick, never controller/user input.
## Freeze eligibility for the entire batch before calling the existing HP authority.
## Host resolves deaths/rewards after this phase; do not also run legacy AttackPhase.
const INVALID_RELEASE: StringName = &"invalid_action_release"
const DUPLICATE_RELEASE: StringName = &"duplicate_action_release"
const FLIGHT_EXPIRED: StringName = &"projectile_expired"
const ENDPOINT_MISS: StringName = &"projectile_endpoint_miss"
const SELECTED_TARGET_MISS: StringName = &"projectile_selected_target_miss"
const FLIGHT_LIMIT: StringName = &"projectile_capacity"
const MAX_FLIGHTS: int = 4096

var _generation: int = -1
var _attempt_id: int = -1
var _last_tick: int = -1
# One active scheduled action per source makes its own release sequence monotonic.
# Different sources can release out of sequence. A source's identity is not reused
# by the host within this generation; retirement drops only this watermark.
var _released_by_source: Dictionary = {}
var _flights: Dictionary = {}


static func create(generation: int, attempt_id: int) -> ActionDelivery:
	if generation < 0 or attempt_id < 0:
		return null
	var delivery := ActionDelivery.new()
	delivery._generation = generation
	delivery._attempt_id = attempt_id
	return delivery


func advance(
	tick: int, releases: Array[ActionInstance], combatants: Dictionary, diagnostics: ValidationResult
) -> Array[ActionImpact]:
	var outcomes: Array[ActionImpact] = []
	if _generation < 0 or tick < 0 or tick > ActionScheduler.MAX_TICK or (_last_tick >= 0 and tick != _last_tick + 1):
		diagnostics.add(ActionScheduler.INVALID_TICK, "delivery", "tick", "Expected next host tick.")
		return outcomes
	_last_tick = tick
	var reserved_this_tick: Dictionary = {}
	# Resolve existing flights before admitting new ones. A selected-target
	# sweep can free its slot earlier; either policy retains one terminal.
	for sequence: int in _flights.keys():
		var impact := _resolve_flight(_flights[sequence], tick, combatants)
		if impact == null:
			continue
		_flights.erase(sequence)
		reserved_this_tick[sequence] = true
		outcomes.append(impact)
	for release: ActionInstance in releases:
		if not _valid_release(release, tick):
			diagnostics.add(INVALID_RELEASE, "delivery", "release", "Invalid or stale scheduler release.")
			continue
		var source_id := release.source.actor_id
		if (reserved_this_tick.has(release.sequence) or _flights.has(release.sequence)
				or release.sequence <= int(_released_by_source.get(source_id, 0))):
			diagnostics.add(DUPLICATE_RELEASE, "delivery", "sequence", "Release already consumed.")
			continue
		reserved_this_tick[release.sequence] = true
		var source := _find(release.source, combatants)
		if source != null and source.is_alive():
			_released_by_source[source_id] = release.sequence
		var impact := ActionImpact.create(release, tick)
		impact.miss_reason = _target_status(release, combatants, false)
		if release.definition.delivery_kind == ActionDef.PROJECTILE and impact.miss_reason == &"":
			var flight := ActionFlight.create(release)
			if flight == null:
				impact.miss_reason = INVALID_RELEASE
			elif _flights.size() >= MAX_FLIGHTS:
				impact.miss_reason = FLIGHT_LIMIT
				diagnostics.add(FLIGHT_LIMIT, "delivery", "flights", "Pilot flight limit reached.")
			else:
				_flights[release.sequence] = flight
				continue
		outcomes.append(impact)
	# Stable order across due flights and new contact/instant releases. Every
	# eligibility check above completed before any HP write, preserving mutual kills.
	outcomes.sort_custom(func(a: ActionImpact, b: ActionImpact) -> bool: return a.action.sequence < b.action.sequence)
	for impact: ActionImpact in outcomes:
		if impact.miss_reason != &"":
			continue
		var action := impact.action
		var request := DamageRequest.create_v101(
			action.source, action.target, action.source_stats,
			action.definition.damage_channel, action.definition.coefficient_bps
		)
		var target := _find(action.target, combatants)
		impact.damage = target.state.apply_damage(request)
		if not impact.damage.accepted:
			diagnostics.merge(impact.damage.diagnostics)
	return outcomes


func _resolve_flight(flight: ActionFlight, tick: int, combatants: Dictionary) -> ActionImpact:
	var due := tick == flight.due_tick()
	if flight.action.definition.sweeps_selected_target():
		var target := _find(flight.action.target, combatants)
		var status := _eligible_target_status(target)
		if status == &"":
			var contact := flight.step_selected_target(tick, target.position)
			if contact.is_finite():
				var impact := ActionImpact.create(flight.action, tick)
				impact.swept_target_center = contact
				return impact
		if not due and (not flight.is_guided() or status == &""):
			return null
		var miss := ActionImpact.create(flight.action, tick)
		if flight.is_guided():
			miss.miss_reason = status if status != &"" else FLIGHT_EXPIRED
		else:
			miss.miss_reason = (FLIGHT_EXPIRED if flight.arrival_tick > flight.expiry_tick
				else (SELECTED_TARGET_MISS if status == &"" else status))
		return miss
	if not due:
		return null
	var outcome := ActionImpact.create(flight.action, tick)
	outcome.miss_reason = (FLIGHT_EXPIRED if flight.arrival_tick > flight.expiry_tick
		else _target_status(flight.action, combatants, true))
	return outcome


## Released flights retain their own detached identities, even after source retirement.
func forget_source(source: ActorRef) -> void:
	if source != null and source.generation == _generation:
		_released_by_source.erase(source.actor_id)


func retained_source_count() -> int:
	return _released_by_source.size()


func flight_count() -> int:
	return _flights.size()


## Detached presentation data for guided flights only. No new combat events
## per tick; a view consumes the same segments used for contact.
func guided_segments() -> Dictionary[int, PackedVector2Array]:
	var segments: Dictionary[int, PackedVector2Array] = {}
	for sequence: int in _flights:
		var flight: ActionFlight = _flights[sequence]
		if flight.is_guided():
			segments[sequence] = flight.guided_segment()
	segments.make_read_only()
	return segments


## Read-only observation of the actual admitted flight, not a second path/timer.
func admitted_trajectory(release: ActionInstance) -> Dictionary:
	var flight: ActionFlight = _flights.get(release.sequence)
	if (flight == null or flight.action.release_tick != release.release_tick
			or flight.action.attempt_id != release.attempt_id or not flight.action.source.equals(release.source)
			or not flight.action.target.equals(release.target)):
		return {}
	var data := {"origin": flight.action.release_origin, "endpoint": flight.action.release_target,
		"arrival_tick": flight.arrival_tick, "expiry_tick": flight.expiry_tick}
	if flight.is_guided():
		data["guidance"] = ActionDef.TRACK_LOCKED_TARGET
	data.make_read_only()
	return data


func _valid_release(release: ActionInstance, tick: int) -> bool:
	if release == null or release.source == null or release.target == null or release.definition == null or release.source_stats == null:
		return false
	if not release.released or release.sequence <= 0 or release.attempt_id != _attempt_id or release.release_tick != tick:
		return false
	if release.start_tick < 0 or release.start_tick > tick or release.end_tick < tick:
		return false
	if release.source.generation != _generation or release.target.generation != _generation or release.source.equals(release.target):
		return false
	if not release.release_origin.is_finite() or not release.release_target.is_finite() or not release.definition.validate().is_valid():
		return false
	if not TargetSelector.within_reach(release.release_origin, release.release_target, release.definition.range_units):
		return false
	var speed: int = release.source_stats.projectile_speed
	if release.definition.delivery_kind == ActionDef.PROJECTILE and (speed < StatRegistry.MIN_SPEED_BPS or speed > StatRegistry.MAX_SPEED_BPS):
		return false
	var request := DamageRequest.create_v101(
		release.source, release.target, release.source_stats,
		release.definition.damage_channel, release.definition.coefficient_bps
	)
	return request.validate().is_valid()


## At release, verify both actors and current contact range. At projectile impact,
## the source may be dead/removed; its original family and attack snapshot remain.
## Team membership and actor ID non-reuse within an attempt are host invariants.
static func _target_status(release: ActionInstance, combatants: Dictionary, in_flight: bool) -> StringName:
	var target := _find(release.target, combatants)
	var status := _eligible_target_status(target)
	if status != &"":
		return status
	if in_flight:
		if target.position.distance_to(release.release_target) > release.definition.projectile_hit_radius + CombatConstants.EPS:
			return ENDPOINT_MISS
		return &""
	var source := _find(release.source, combatants)
	if source == null or not source.is_alive():
		return IntentRejection.ACTOR_DEAD
	if source.team == target.team:
		return IntentRejection.TARGET_FRIENDLY
	if not source.state.uses_typed_stats() or not source.position.is_finite():
		return IntentRejection.INVALID_PAYLOAD
	if not TargetSelector.within_reach(source.position, target.position, release.definition.range_units):
		return IntentRejection.OUT_OF_REACH
	# Both phases consume the same post-movement position snapshot.
	if source.position != release.release_origin or target.position != release.release_target:
		return INVALID_RELEASE
	return &""


static func _eligible_target_status(target: Combatant) -> StringName:
	if target == null:
		return IntentRejection.TARGET_MISSING
	if not target.is_alive():
		return IntentRejection.TARGET_DEAD
	if not target.state.uses_typed_stats() or not target.position.is_finite():
		return IntentRejection.INVALID_PAYLOAD
	return &""


static func _find(ref: ActorRef, combatants: Dictionary) -> Combatant:
	var actor: Combatant = combatants.get(ref.actor_id)
	if actor == null or actor.state == null or not actor.actor().equals(ref):
		return null
	return actor
