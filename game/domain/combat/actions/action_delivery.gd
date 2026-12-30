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
const FIRST_CONTACT_MISS: StringName = &"projectile_first_contact_miss"
const FLIGHT_LIMIT: StringName = &"projectile_capacity"
const SOURCE_RETIRED: StringName = &"source_retired"
const MAX_FLIGHTS: int = 4096


class PendingSplash extends RefCounted:
	var outcome: ActionImpact
	var request: DamageRequest

var _generation: int = -1
var _attempt_id: int = -1
var _last_tick: int = -1
# One foreground action per source, with a monotonic cast/ordinal watermark.
# Different sources can release out of order. Retirement drops this one mark,
# not any of the source’s detached flights.
var _released_by_source: Dictionary = {}
# A player's accepted flights and zones retain the attempt's fixed chance
# even if their caster has already been retired from the combatant table.
var _player_critical_chances: Dictionary[int, int] = {}
var _flights: Dictionary = {}
var _first_contact_flight_count: int = 0
var _zones: Dictionary = {}
var _collapse: ArenaCollapse
var _detached: Dictionary = {}  # delivery key -> {"action", "source_team"}


static func create(generation: int, attempt_id: int) -> ActionDelivery:
	if generation < 0 or attempt_id < 0:
		return null
	var delivery := ActionDelivery.new()
	delivery._generation = generation
	delivery._attempt_id = attempt_id
	return delivery


## Capture only for admitted arrows, immediately before the shared movement phase.
func centers_before_movement(combatants: Dictionary) -> Dictionary[int, Vector2]:
	var centers: Dictionary[int, Vector2] = {}
	if _first_contact_flight_count > 0:
		for id: int in combatants:
			var body: Combatant = combatants[id]
			if body.position.is_finite():
				centers[id] = body.position
	return centers


func advance(tick: int, releases: Array[ActionInstance], combatants: Dictionary,
		diagnostics: ValidationResult, previous_centers: Dictionary[int, Vector2] = {},
		committed_family: Callable = Callable(), statuses: Dictionary = {}) -> Array[ActionImpact]:
	var outcomes: Array[ActionImpact] = []
	if _generation < 0 or tick < 0 or tick > ActionScheduler.MAX_TICK or (_last_tick >= 0 and tick != _last_tick + 1):
		diagnostics.add(ActionScheduler.INVALID_TICK, "delivery", "tick", "Expected next host tick.")
		return outcomes
	_last_tick = tick
	var reserved_this_tick: Dictionary = {}
	# Retain the retiring flight only through this tick's ordered HP writes.
	var piercing: Dictionary[int, ActionFlight] = {}
	# Resolve existing flights before admitting new ones, one terminal each.
	for key: Variant in _flights.keys():
		var flight: ActionFlight = _flights[key]
		var first := flight.action.definition.first_eligible_contact()
		var impact: ActionImpact
		var owner := _find(flight.action.source, combatants)
		if flight.action.definition.projectile_ends_with_source and (owner == null or not owner.is_alive()):
			impact = ActionImpact.create(flight.action, tick)
			impact.miss_reason = SOURCE_RETIRED
		elif flight.action.definition.projectile_contact_limit > 1:
			piercing[flight.action.sequence] = flight
			if not _advance_piercing(flight, tick, combatants, previous_centers, outcomes):
				continue
			_flights.erase(key)
			_first_contact_flight_count -= 1
			reserved_this_tick[key] = true
			continue
		else:
			impact = (_resolve_first_contact(flight, tick, combatants, previous_centers) if first
				else _resolve_flight(flight, tick, combatants))
		if impact == null:
			continue
		_flights.erase(key)
		if first:
			_first_contact_flight_count -= 1
		reserved_this_tick[key] = true
		outcomes.append(impact)
	for release: ActionInstance in releases:
		# V101-D62: a self-cast has no delivery; the host applies its statuses.
		if release.definition != null and release.definition.delivery_kind in [ActionDef.SELF, ActionDef.UTILITY]:
			continue
		if not _valid_release(release, tick):
			diagnostics.add(INVALID_RELEASE, "delivery", "release", "Invalid or stale scheduler release.")
			continue
		var source_id := release.source.actor_id
		var key: Variant = release.delivery_key()
		var mark: Variant = _released_by_source.get(source_id, 0)
		var last_cast: int = mark if mark is int else mark[0]
		var last_index: int = 0 if mark is int else mark[1]
		if (reserved_this_tick.has(key) or _flights.has(key) or release.sequence < last_cast
				or (release.sequence == last_cast and release.impact_index <= last_index)):
			diagnostics.add(DUPLICATE_RELEASE, "delivery", "sequence", "Release already consumed.")
			continue
		reserved_this_tick[key] = true
		var source := _find(release.source, combatants)
		if source != null and source.is_alive():
			if source.team == Combatant.Team.PLAYER and source.critical_chance_bps > 0:
				_player_critical_chances[source_id] = source.critical_chance_bps
			# Keep the old scalar storage when the consumed ordinal is zero.
			_released_by_source[source_id] = (release.sequence if release.impact_index == 0
				else PackedInt64Array([release.sequence, release.impact_index]))
		if release.definition.area_shape != null:
			if release.definition.area_collapse and _collapse == null and source != null and source.is_alive():
				_collapse = ArenaCollapse.new(release)
			if release.definition.area_signal_only or source == null or not source.is_alive():
				continue
			if release.definition.area_dash_first_contact:
				var victim := _find(release.target, combatants)
				var dash_hit := ActionImpact.create(release, tick)
				if victim == null or not victim.is_alive() or victim.team == source.team:
					dash_hit.miss_reason = IntentRejection.TARGET_MISSING
				else:
					dash_hit.contact_target = release.target.duplicate_ref()
					dash_hit.swept_target_center = release.release_target
					dash_hit.projectile_contact_point = release.release_origin
					dash_hit.projectile_travel_direction = release.area_telegraph.get_shape().facing
				outcomes.append(dash_hit)
				continue
			var area_targets := release.area_telegraph.query_targets(_area_candidates(combatants), int(source.team),
				release.area_max_targets, _generation, _attempt_id)
			if release.area_telegraph.impact_is_due_once(tick):
				# Admit the lingering schedule only with its accepted primary impact,
				# and retain detached state so callers cannot cancel/preconsume it.
				if release.area_zone != null:
					_zones[release.delivery_key()] = {"zone": release.area_zone.duplicate_zone(), "action": release.duplicate_instance(),
						"source_team": int(source.team)}
				if release.definition.coefficient_bps == 0:
					continue # Placement admits the zone without a strike or combat credit.
				for area_index: int in area_targets.size():
					var target: ActorRef = area_targets[area_index]
					var area_hit := ActionImpact.create(release, tick)
					area_hit.contact_target = target.duplicate_ref()
					area_hit.area_target_order = area_index
					outcomes.append(area_hit)
			continue
		var impact := ActionImpact.create(release, tick)
		impact.miss_reason = _target_status(release, combatants, false)
		if release.definition.delivery_kind == ActionDef.PROJECTILE and impact.miss_reason == &"":
			impact.miss_reason = _admit_projectiles(release, source.team)
			if impact.miss_reason == &"":
				continue
			if impact.miss_reason == FLIGHT_LIMIT:
				diagnostics.add(FLIGHT_LIMIT, "delivery", "flights", "Pilot flight limit reached.")
		outcomes.append(impact)
	_collect_detached(tick, combatants, outcomes)
	_collect_zone_pulses(tick, combatants, outcomes)
	_collect_collapse_pulse(tick, combatants, outcomes)
	# Stable order across due flights and new contact/instant releases. Every
	# eligibility check above completed before any HP write, preserving mutual kills.
	outcomes.sort_custom(func(a: ActionImpact, b: ActionImpact) -> bool:
		if ActionInstance.before(a.action, b.action):
			return true
		if ActionInstance.before(b.action, a.action):
			return false
		return a.area_target_order < b.area_target_order)
	# A capped area impact may splash once from its first ranked victim,
	# and only to a body outside that same impact's reserved targets.
	var reserved_targets: Dictionary = {}
	for impact: ActionImpact in outcomes:
		if ((impact.action.source_mastery != null or impact.action.definition.splash_limit > 0 or impact.action.definition.category == ActionDef.NORMAL)
				and impact.contact_target != null and impact.action.area_telegraph != null):
			var key: Variant = impact.action.delivery_key()
			if not reserved_targets.has(key):
				reserved_targets[key] = {}
			reserved_targets[key][impact.contact_target.actor_id] = true
	var secondary: Array[PendingSplash] = []
	for impact: ActionImpact in outcomes:
		if impact.miss_reason != &"":
			continue
		var action := impact.action
		var victim := impact.contact_target if impact.contact_target != null else action.target
		var target := _find(victim, combatants)
		if action.definition.area_collapse and not _find(action.source, combatants).is_alive():
			impact.miss_reason = SOURCE_RETIRED
			continue
		var request := _damage_request(action, victim, target, impact, combatants)
		var chance: int = _player_critical_chances.get(action.source.actor_id, 0)
		# The follow-up inherits the original base, before any direct-contact passive or crit.
		var base_attack := request.attack
		var base_coefficient := request.coefficient_bps
		var base_amount := request.pre_defense_amount
		if action.definition.category == ActionDef.NORMAL and action.impact_index == 0 and impact.area_target_order <= 0:
			var owner := _find(action.source, combatants)
			if owner != null and owner.charge_bps > 0 and tick <= owner.charge_until and action.start_tick > owner.blink_tick:
				request.coefficient_bps += owner.charge_bps
				owner.charge_bps = 0
		if not impact.zone_pulse:
			_apply_conditional_damage(action, request, target, statuses.get(victim.actor_id), tick)
		impact.critical = (chance > 0
			and critical_roll(_attempt_id, action.sequence, action.impact_index, victim.actor_id) < chance)
		if impact.critical:
			_apply_critical(request)
		impact.damage = target.state.apply_damage(request)
		if impact.damage.accepted and impact.damage.applied > 0 and piercing.has(action.sequence):
			var flight := piercing[action.sequence]
			impact.repeat_projectile_damage = flight.dealt_damage
			flight.dealt_damage = true
		request.attack = base_attack
		request.coefficient_bps = base_coefficient
		request.pre_defense_amount = base_amount
		if not impact.damage.accepted:
			diagnostics.merge(impact.damage.diagnostics)
		elif impact.damage.applied > 0 and impact.area_target_order <= 0:
			var excluded: Dictionary = reserved_targets.get(action.delivery_key(), {})
			var buffs: ActorStatuses = statuses.get(action.source.actor_id)
			if action.definition.category == ActionDef.NORMAL and buffs != null and buffs.forks_normal(tick):
				var caster := _find(action.source, combatants)
				if caster != null and caster.is_alive():
					var fork := _choose_splash(impact, target, request, combatants, excluded,
						INF, base_coefficient, caster)
					if fork != null:
						excluded[fork.request.target.actor_id] = true
						secondary.append(fork)
			# A fork follows each primary beat. Mastery and authored splash fire once.
			if action.impact_index != 0:
				continue
			for ordinal: int in action.definition.splash_limit:
				var splash := _choose_splash(impact, target, request, combatants, excluded,
					action.definition.splash_radius, action.definition.splash_coefficient_bps)
				if splash == null:
					break
				excluded[splash.request.target.actor_id] = true
				secondary.append(splash)
			if action.source_mastery != null and committed_family.is_valid():
				var queued := _choose_mastery_splash(impact, target, request, combatants, committed_family, excluded)
				if queued != null:
					secondary.append(queued)
	# Every primary HP write keeps its old order. Commit the already chosen
	# secondaries before the existing death phase. No fallback if a chosen
	# recipient died to a later primary or to an earlier secondary.
	for queued: PendingSplash in secondary:
		var target := _find(queued.request.target, combatants)
		if _eligible_target_status(target) != &"":
			continue
		var damage := target.state.apply_damage(queued.request)
		if not damage.accepted:
			diagnostics.merge(damage.diagnostics)
			continue
		queued.outcome.damage = damage
		outcomes.append(queued.outcome)
	_apply_lifesteal(outcomes, combatants)
	return outcomes


## V101-D53 Burn: one Magic damage write per due entry through the same HP authority and
## request path, from the caster stats captured when the applying action started.
@warning_ignore("integer_division")
func burn(tick: int, due: Array[ActorStatuses.Entry], combatants: Dictionary,
		diagnostics: ValidationResult) -> Array[ActionImpact]:
	var outcomes: Array[ActionImpact] = []
	for entry: ActorStatuses.Entry in due:
		var action := entry.action
		var target := _find(action.target, combatants)
		if _eligible_target_status(target) != &"":
			continue
		var request := DamageRequest.create_v101(action.source, action.target, action.source_stats,
			DamageRequest.MAGIC, StatRegistry.BPS)
		request.pre_defense_amount = action.source_stats.magic_atk * entry.magnitude_bps / StatRegistry.BPS
		# No incoming direction, so frontal reduction never applies.
		request.victim_position = target.position
		request.victim_facing = target.facing
		request.source_position = target.position
		_apply_damage_taken(request, target)
		var impact := ActionImpact.create(action, tick)
		impact.contact_target = action.target.duplicate_ref()
		impact.damage = target.state.apply_damage(request)
		if not impact.damage.accepted:
			diagnostics.merge(impact.damage.diagnostics)
			continue
		outcomes.append(impact)
	_apply_lifesteal(outcomes, combatants)
	return outcomes


## After every HP write of the batch, so a source that fell in it gets nothing back.
@warning_ignore("integer_division")
func _apply_lifesteal(outcomes: Array[ActionImpact], combatants: Dictionary) -> void:
	for impact: ActionImpact in outcomes:
		if impact.damage == null or not impact.damage.accepted:
			continue
		var source := _find(impact.action.source, combatants)
		if source == null or not source.is_alive():
			continue
		# Use the action snapshot so a later weapon swap cannot grant or remove healing.
		var rate := source.lifesteal_bps
		for effect: ConditionalSkillEffect in impact.action.source_damage_effects:
			if effect.kind == ConditionalSkillEffect.Kind.LIFE_STEAL:
				rate = effect.value_bps
		if rate > 0:
			source.state.heal(impact.damage.applied * rate / StatRegistry.BPS)


func admit_detached(action: ActionInstance, source_team: int) -> void:
	_detached[action.delivery_key()] = {"action": action.duplicate_instance(), "source_team": source_team}


func cancel_detached() -> void:
	_detached.clear()


func detached_count() -> int:
	return _detached.size()


func _collect_detached(tick: int, combatants: Dictionary, outcomes: Array[ActionImpact]) -> void:
	for key: Variant in _detached.keys():
		var action: ActionInstance = _detached[key]["action"]
		if tick < action.release_tick:
			continue
		var telegraph := action.area_telegraph
		if telegraph.matches_attempt(_attempt_id) and telegraph.impact_is_due_once(tick):
			var targets := telegraph.query_targets(_area_candidates(combatants),
				int(_detached[key]["source_team"]), action.area_max_targets, _generation, _attempt_id)
			for index: int in targets.size():
				var hit := ActionImpact.create(action, tick)
				hit.contact_target = targets[index].duplicate_ref()
				hit.area_target_order = index
				outcomes.append(hit)
		_detached.erase(key)


func _area_candidates(combatants: Dictionary) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var ids: Array[int] = []
	for id: int in combatants:
		ids.append(id)
	ids.sort()
	for id: int in ids:
		var body: Combatant = combatants[id]
		if not body.state.uses_typed_stats():
			continue
		candidates.append({"actor": body.actor(), "position": body.position, "team": int(body.team), "alive": body.is_alive()})
	return candidates


func _collect_zone_pulses(tick: int, combatants: Dictionary, outcomes: Array[ActionImpact]) -> void:
	if _zones.is_empty():
		return
	var candidates: Array[Dictionary] = []
	var candidates_ready := false
	for key: Variant in _zones.keys():
		var row: Dictionary = _zones[key]
		var zone: GroundZone = row["zone"]
		var parent: ActionInstance = row["action"]
		var source_team: int = int(row.get("source_team", -1))
		if not zone.matches_attempt(_attempt_id) or source_team < 0:
			_zones.erase(key)
			continue
		var expired := tick >= zone.get_start_tick() + zone.get_duration_ticks()
		var due := zone.pulse_due(tick, _attempt_id)
		if not due:
			if expired:
				_zones.erase(key)
			continue
		if not candidates_ready:
			candidates = _area_candidates(combatants)
			candidates_ready = true
		var targets := zone.pulse_targets(tick, candidates, source_team, parent.area_max_targets, _generation, _attempt_id)
		if not targets.is_empty():
			var pulse_index := zone.pulse_count()
			for target_index: int in targets.size():
				var target: ActorRef = targets[target_index]
				var pulse := parent.duplicate_instance()
				pulse.release_tick = tick
				pulse.impact_index = pulse_index
				pulse.released = true
				var area_hit := ActionImpact.create(pulse, tick)
				area_hit.contact_target = target.duplicate_ref()
				area_hit.area_target_order = target_index
				area_hit.zone_pulse = true
				outcomes.append(area_hit)
		if expired:
			_zones.erase(key)


## Reserve exactly one distinct living hostile using the same post-movement
## centers as the primary damage phase. A swept flight's aim/contact metadata
## does not replace the struck body's current center or move other actors.
func _choose_mastery_splash(primary: ActionImpact, victim: Combatant, request: DamageRequest,
		combatants: Dictionary, committed_family: Callable, excluded_targets: Dictionary) -> PendingSplash:
	var action := primary.action
	var stamp := action.source_mastery
	var caster := _find(action.source, combatants)
	var family := stamp.family_id()
	if (caster == null or not caster.is_alive() or caster.team != Combatant.Team.PLAYER
			or not stamp.qualifies_for(action.definition) or not caster.state.wears_mastery_family(family)
			or committed_family.call(action.source) != family):
		return null
	return _choose_splash(primary, victim, request, combatants, excluded_targets,
		V101WeaponMasteryRules.SPLASH_RADIUS_WORLD_UNITS)


func _choose_splash(primary: ActionImpact, victim: Combatant, request: DamageRequest,
		combatants: Dictionary, excluded_targets: Dictionary, distance_cap: float, coefficient: int = 0,
		fork_source: Combatant = null) -> PendingSplash:
	var action := primary.action
	var origin := victim.position if fork_source == null else fork_source.position
	var axis := origin.direction_to(victim.position)
	if fork_source != null and axis.is_zero_approx():
		axis = fork_source.facing
	var best := distance_cap * distance_cap
	var winner: ActorRef = null
	var center := Vector2.INF
	for id: int in combatants:
		var body: Combatant = combatants[id]
		if (id == request.target.actor_id or excluded_targets.has(id) or body.team != victim.team
				or _eligible_target_status(body) != &""):
			continue
		var ref := body.actor()
		if ref.generation != _generation:
			continue
		if fork_source != null and (not fork_source.in_reach_of(body)
				or axis.dot(origin.direction_to(body.position)) < cos(PI / 6.0) - CombatConstants.EPS):
			continue
		var d2 := body.position.distance_squared_to(origin)
		if d2 > best or (d2 == best and winner != null and ref.actor_id >= winner.actor_id):
			continue
		best = d2
		winner = ref
		center = body.position
	if winner == null:
		return null
	var queued := PendingSplash.new()
	queued.request = DamageRequest.create_v101(action.source, winner, action.source_stats,
		request.damage_channel, StatRegistry.BPS)
	if coefficient > 0:
		queued.request.coefficient_bps = coefficient
	else:
		var pre_defense := request.pre_defense_amount
		if pre_defense < 0:
			pre_defense = DamageFormula.pre_defense(request.attack, request.coefficient_bps)
		queued.request.pre_defense_amount = DamageFormula.pre_defense(pre_defense,
			V101WeaponMasteryRules.SPLASH_PRE_DEF_BPS)
	_apply_damage_taken(queued.request, _find(winner, combatants))
	var splash_target := _find(winner, combatants)
	# Splash geometry originates at the primary victim, per WORLD_AND_LOOT §2.2,
	# rather than from the caster or a second target lookup.
	queued.request.victim_position = splash_target.position
	queued.request.victim_facing = splash_target.facing
	queued.request.source_position = origin
	queued.request.incoming_travel_direction = Vector2.ZERO
	queued.outcome = ActionImpact.create(action, primary.tick)
	queued.outcome.mastery_secondary = true
	queued.outcome.frenzy_fork = fork_source != null
	queued.outcome.contact_target = winner.duplicate_ref()
	queued.outcome.swept_target_center = center
	return queued


func collapse_shape(tick: int) -> ImpactShape:
	return null if _collapse == null else _collapse.shape(tick)


func collapse_future_shape() -> ImpactShape:
	return null if _collapse == null else _collapse.future_shape()


func _collect_collapse_pulse(tick: int, combatants: Dictionary, out: Array[ActionImpact]) -> void:
	if _collapse == null or not _collapse.pulse_due(tick):
		return
	var parent := _collapse.action
	var source := _find(parent.source, combatants)
	if source == null or not source.is_alive():
		return
	var shape := _collapse.shape(tick)
	var targets := shape.select_targets(_area_candidates(combatants), source.team, combatants.size(), _generation)
	for index: int in targets.size():
		var impact := ActionImpact.create(parent, tick)
		impact.contact_target = targets[index]
		impact.zone_pulse = true
		@warning_ignore("integer_division")
		impact.action.impact_index = (tick - parent.release_tick) / ArenaCollapse.PULSE_INTERVAL
		impact.area_target_order = index
		out.append(impact)


func _admit_projectiles(release: ActionInstance, team: Combatant.Team) -> StringName:
	var count := maxi(1, release.definition.projectile_fan_degrees.size())
	if _flights.size() + count > MAX_FLIGHTS:
		return FLIGHT_LIMIT
	var contacts: Dictionary = {}
	for ordinal: int in count:
		var flight := ActionFlight.create(release, team, ordinal, contacts)
		if flight == null:
			return INVALID_RELEASE
		var key: Variant = release.delivery_key() if ordinal == 0 else "%d/fan/%d" % [release.sequence, ordinal]
		_flights[key] = flight
		if release.definition.first_eligible_contact():
			_first_contact_flight_count += 1
	return &""


## Reuse the same swept test and contact set for each remaining victim. This also
## resolves collinear bodies in a single tick without incrementing the release index.
## Returns true once the flight has reached its limit or its terminal tick.
func _advance_piercing(flight: ActionFlight, tick: int, combatants: Dictionary,
		previous_centers: Dictionary[int, Vector2], outcomes: Array[ActionImpact]) -> bool:
	var limit := flight.action.definition.projectile_contact_limit
	while flight.fan_contacts.size() < limit:
		var hit := _resolve_first_contact(flight, tick, combatants, previous_centers)
		if hit == null:
			return false
		if hit.miss_reason != &"":
			if flight.fan_contacts.is_empty():
				outcomes.append(hit)
			return true
		hit.area_target_order = flight.fan_contacts.size() - 1
		hit.projectile_continues = flight.fan_contacts.size() < limit and tick < flight.due_tick()
		outcomes.append(hit)
	return true


func _resolve_first_contact(flight: ActionFlight, tick: int, combatants: Dictionary,
		previous_centers: Dictionary[int, Vector2]) -> ActionImpact:
	var span := flight.first_contact_step_span(tick)
	if span > 0.0:
		var p0 := flight.position_at(tick - 1)
		var p1 := flight.position_at(tick)
		if flight.is_guided():
			var aim := _find(flight.action.target, combatants)
			flight.step_first_contact_guide(tick, aim.position if aim != null and aim.is_alive() else Vector2.INF, span)
			var segment := flight.guided_segment()
			p0 = segment[0]
			p1 = segment[1]
		var best := INF
		var winner: ActorRef = null
		var center := Vector2.INF
		for id: int in combatants:
			var body: Combatant = combatants[id]
			var ref := body.actor()
			if (ref.generation != _generation or body.team == flight.source_team
					or not previous_centers.has(id) or flight.fan_contacts.has(id) or _eligible_target_status(body) != &""):
				continue
			var t0: Vector2 = previous_centers[id]
			var t1 := t0.lerp(body.position, span)
			var radius := flight.action.definition.projectile_hit_radius + body.radius + CombatConstants.EPS
			var fraction := ActionFlight.first_contact_fraction(p0 - t0, p1 - t1, radius)
			if fraction < 0.0 or fraction > best:
				continue
			# All refs here share a generation. At the same exact contact time,
			# stable ActorRef order wins, not combatant dictionary order.
			if fraction == best and winner != null and ref.actor_id >= winner.actor_id:
				continue
			best = fraction
			winner = ref
			center = t0.lerp(t1, fraction)
		if winner != null:
			flight.fan_contacts[winner.actor_id] = true
			var hit := ActionImpact.create(flight.action, tick)
			hit.contact_target = winner.duplicate_ref()
			hit.swept_target_center = center
			hit.area_target_order = flight.fan_index
			hit.projectile_contact_point = p0.lerp(p1, best)
			hit.projectile_travel_direction = flight.travel_direction_at(tick)
			return hit
	if tick != flight.due_tick():
		return null
	var miss := ActionImpact.create(flight.action, tick)
	miss.miss_reason = FLIGHT_EXPIRED if flight.arrival_tick > flight.expiry_tick else FIRST_CONTACT_MISS
	return miss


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
				impact.projectile_travel_direction = flight.travel_direction_at(tick)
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
	outcome.projectile_travel_direction = flight.travel_direction_at(tick)
	outcome.miss_reason = (FLIGHT_EXPIRED if flight.arrival_tick > flight.expiry_tick
		else _target_status(flight.action, combatants, true))
	return outcome


## Detached flights normally survive retirement; opt-in hostile packets instead
## return their original identities for one terminal presentation event.
func forget_source(source: ActorRef) -> Array[ActionInstance]:
	var cancelled: Array[ActionInstance] = []
	if source == null or source.generation != _generation:
		return cancelled
	_released_by_source.erase(source.actor_id)
	if _collapse != null and _collapse.action.source.equals(source):
		_collapse = null
	for key: Variant in _flights.keys():
		var flight: ActionFlight = _flights[key]
		if flight.action.definition.projectile_ends_with_source and flight.action.source.equals(source):
			cancelled.append(flight.action.duplicate_instance())
			if flight.action.definition.first_eligible_contact():
				_first_contact_flight_count -= 1
			_flights.erase(key)
	for key: Variant in _zones.keys():
		var parent: ActionInstance = _zones[key]["action"]
		if parent.definition.area_zone_ends_with_source and parent.source.equals(source):
			_zones.erase(key)
	return cancelled


func retained_source_count() -> int:
	return _released_by_source.size()


## An already released shot can remove the selected target before a frozen area lands.
## Estimate from current defense without predicting a crit or assuming a frontal block.
func pending_shot_can_finish(source: Combatant, target: Combatant, statuses: ActorStatuses, tick: int) -> bool:
	if _first_contact_flight_count == 0 or target == null:
		return false
	for key: Variant in _flights:
		var flight: ActionFlight = _flights[key]
		if (flight.action.definition.first_eligible_contact() and flight.action.source.equals(source.actor())
				and flight.action.target.equals(target.actor())):
			var request := _damage_request(flight.action, target.actor(), target)
			request.source_position = source.position
			_apply_conditional_damage(flight.action, request, target, statuses, tick)
			var stats := target.state.combat_stats()
			var defense := stats.magic_def if request.damage_channel == DamageRequest.MAGIC else stats.physical_def
			var amount := request.pre_defense_amount if request.pre_defense_amount >= 0 else (
				DamageFormula.pre_defense(request.attack, request.coefficient_bps))
			if DamageFormula.compute(amount, defense) >= target.state.hp():
				return true
	return false


func flight_count() -> int:
	return _flights.size()


## Detached presentation data for guided flights only. No new combat events
## per tick; a view consumes the same segments used for contact.
func guided_segments() -> Dictionary[int, PackedVector2Array]:
	var segments: Dictionary[int, PackedVector2Array] = {}
	for key: Variant in _flights:
		var flight: ActionFlight = _flights[key]
		if flight.is_guided():
			segments[ActionInstance.guided_key(flight.action.presentation_sequence(), flight.action.impact_index)] = flight.guided_segment()
	segments.make_read_only()
	return segments


## On-demand delivery facts for a quiescent presentation restore. No gameplay calls,
## timers, event synthesis or history. Only detached copies cross to the host.
func current_visual_records(tick: int, area_limit: int, flight_limit: int) -> Dictionary:
	if _flights.size() > flight_limit or _zones.size() + _detached.size() > area_limit:
		return {"overflow": true}
	var flights: Array[Dictionary] = []
	var areas: Array[Dictionary] = []
	for flight: ActionFlight in _flights.values():
		# Membership is authoritative after a committed step; guided selected-target
		# flights may continue beyond their nominal straight-line arrival.
		if tick < flight.action.release_tick or tick >= flight.due_tick():
			continue
		var action := flight.action
		var segment := flight.guided_segment() if flight.is_guided() else PackedVector2Array([
			flight.position_at(maxi(action.release_tick, tick - 1)), flight.position_at(tick)])
		flights.append({"action": action.duplicate_instance(), "source_team": int(flight.source_team),
			"trajectory": admitted_trajectory(action, flight.fan_index), "due_tick": flight.due_tick(),
			"guided_segment": segment, "fan_index": flight.fan_index})
	for row: Dictionary in _detached.values():
		var action: ActionInstance = row["action"]
		if action.area_telegraph.matches_attempt(_attempt_id) and tick < action.release_tick:
			areas.append({"action": action.duplicate_instance(), "source_team": row["source_team"],
				"kind": &"detached_warning"})
	for row: Dictionary in _zones.values():
		var zone: GroundZone = row["zone"]
		var action: ActionInstance = row["action"]
		var finish := zone.get_start_tick() + zone.get_duration_ticks()
		if zone.matches_attempt(_attempt_id) and tick >= zone.get_start_tick() and tick < finish:
			areas.append({"action": action.duplicate_instance(), "source_team": row["source_team"],
				"kind": &"zone", "shape": zone.get_shape(), "zone_start_tick": zone.get_start_tick(),
				"zone_end_tick_inclusive": finish, "zone_duration_ticks": zone.get_duration_ticks(),
				"zone_pulse_interval_ticks": zone.get_pulse_interval_ticks(), "zone_pulse_count": zone.pulse_count()})
	return {"overflow": false, "areas": areas, "flights": flights}


## Read-only observation of the actual admitted flight, not a second path/timer.
func admitted_trajectory(release: ActionInstance, fan_index: int = 0) -> Dictionary:
	var key: Variant = release.delivery_key() if fan_index == 0 else "%d/fan/%d" % [release.sequence, fan_index]
	var flight: ActionFlight = _flights.get(key)
	if (flight == null or flight.action.release_tick != release.release_tick
			or flight.action.attempt_id != release.attempt_id or not flight.action.source.equals(release.source)
			or not flight.action.target.equals(release.target)):
		return {}
	var data := {"origin": flight.action.release_origin, "endpoint": flight.spatial_endpoint,
		"arrival_tick": flight.arrival_tick, "expiry_tick": flight.expiry_tick}
	if flight.is_guided():
		data["guidance"] = ActionDef.TRACK_LOCKED_TARGET
	if flight.action.definition.first_eligible_contact():
		data["contact_policy"] = ActionDef.FIRST_ELIGIBLE_CONTACT
		data["travel_ticks_exact"] = flight.travel_ticks_exact
	data.make_read_only()
	return data


func _valid_release(release: ActionInstance, tick: int) -> bool:
	if release == null or release.source == null or release.target == null or release.definition == null or release.source_stats == null:
		return false
	if not release.released or release.sequence <= 0 or release.attempt_id != _attempt_id or release.release_tick != tick:
		return false
	if release.start_tick < 0 or release.start_tick > tick or release.end_tick < tick:
		return false
	if release.definition.area_shape != null:
		if (release.area_telegraph == null or not release.area_telegraph.matches_attempt(_attempt_id)
				or not release.area_telegraph.get_source().equals(release.source)
				or (not release.definition.area_dash_first_contact and release.area_telegraph.get_impact_tick() != tick)
				or release.area_max_targets <= 0):
			return false
		if release.definition.area_dash_first_contact:
			var line := release.area_telegraph.get_shape()
			if not is_finite(release.definition.area_dash_speed) or release.definition.area_dash_speed <= 0.0:
				return false
			var launch := release.area_telegraph.get_impact_tick()
			var duration := ceili(line.range_units * CombatConstants.TICK_RATE / release.definition.area_dash_speed)
			if (tick < launch or tick >= launch + duration or not line.contains(release.release_origin)
					or not line.contains(release.release_target)
					or release.release_origin.distance_to(release.release_target) > line.width * 0.5 + CombatConstants.EPS * 2.0):
				return false
		if release.area_max_targets != release.definition.area_max_targets:
			return false
		if release.area_zone != null and (not release.area_zone.matches_attempt(_attempt_id)
				or not release.area_zone.get_source().equals(release.source)
				or release.area_zone.get_identity() != release.area_telegraph.get_identity()
				or release.area_zone.get_start_tick() != release.area_telegraph.get_impact_tick()
				or release.area_zone.get_duration_ticks() != release.definition.area_zone_duration_ticks
				or release.area_zone.get_pulse_interval_ticks() != release.definition.area_zone_pulse_interval_ticks
				or release.area_zone_coefficient_bps != release.definition.area_zone_coefficient_bps
				or not _same_shape(release.area_zone.get_shape(), release.area_telegraph.get_shape())):
			return false
	elif release.definition.projectile_warning_radius > 0.0:
		if (release.area_telegraph == null or not release.area_telegraph.matches_attempt(_attempt_id)
				or not release.area_telegraph.get_source().equals(release.source)
				or release.area_telegraph.get_impact_tick() != tick or release.area_zone != null):
			return false
	elif release.area_telegraph != null or release.area_zone != null:
		return false
	if (release.definition.area_zone_duration_ticks > 0) != (release.area_zone != null):
		return false
	if release.source.generation != _generation or release.target.generation != _generation or release.source.equals(release.target):
		return false
	if not release.release_origin.is_finite() or not release.release_target.is_finite() or not release.definition.validate().is_valid():
		return false
	if not release.matches_planned_release():
		return false
	if release.source_mastery != null and not release.source_mastery.qualifies_for(release.definition):
		return false
	if release.definition.freeze_projectile_heading:
		if not release.frozen_heading.is_finite() or not release.frozen_heading.is_normalized():
			return false
		if (release.carries_frozen_heading and release.impact_index <= 0
				or not release.carries_frozen_heading
				and release.frozen_heading != release.release_origin.direction_to(release.release_target)):
			return false
	elif release.carries_frozen_heading or release.frozen_heading != Vector2.ZERO:
		return false
	if release.definition.area_shape == null and release.definition.projectile_warning_radius == 0.0 \
			and not release.carries_frozen_heading and not TargetSelector.within_reach(
			release.release_origin, release.release_target, release.release_reach()):
		return false
	var speed: int = release.source_stats.projectile_speed
	if release.definition.delivery_kind == ActionDef.PROJECTILE and (speed < StatRegistry.MIN_SPEED_BPS or speed > StatRegistry.MAX_SPEED_BPS):
		return false
	if release.definition.uses_pre_defense_math():
		var expected := ActionDamageMath.capture_authoritative_total(
			release.definition, release.source_stats, release.source_effective_primary)
		if expected == ActionDamageMath.INVALID_TOTAL or release.pre_defense_total != expected:
			return false
	elif release.pre_defense_total != ActionDamageMath.INVALID_TOTAL or release.source_effective_primary != null:
		return false
	return _damage_request(release, release.target).validate().is_valid()


static func _same_shape(left: ImpactShape, right: ImpactShape) -> bool:
	return (left != null and right != null and left.kind == right.kind and left.center == right.center
		and left.facing == right.facing and left.radius == right.radius
		and left.inner_radius == right.inner_radius and left.range_units == right.range_units
		and left.offsets == right.offsets
		and left.width == right.width and left.half_angle_radians == right.half_angle_radians)

static func _damage_request(action: ActionInstance, victim: ActorRef, target: Combatant = null,
		impact: ActionImpact = null, combatants: Dictionary = {}) -> DamageRequest:
	var coefficient := action.definition.coefficient_bps
	if action.is_chain_hop():
		coefficient = action.definition.chain_coefficients[action.impact_index - 1]
	if (action.impact_index > 0 or coefficient == 0) and action.area_zone_coefficient_bps > 0:
		coefficient = action.area_zone_coefficient_bps
	var request := DamageRequest.create_v101(
		action.source, victim, action.source_stats,
		action.definition.damage_channel, coefficient
	)
	if action.definition.uses_pre_defense_math():
		# Unsent or missed ordinals do not redistribute their share.
		request.pre_defense_amount = (ActionDamageMath.impact_share(
			action.pre_defense_total, action.impact_ticks.size(), action.impact_index)
			if action.definition.split_total_pre_defense else action.pre_defense_total)
	var body := target if target != null else _find(victim, combatants)
	if action.definition.area_collapse:
		request.max_hp_fraction_bps = ArenaCollapse.DAMAGE_MAX_HP_BPS
	request.victim_position = body.position if body != null else action.release_target
	request.victim_facing = body.facing if body != null else ActorFacing.DEFAULT_HEADING
	var source := _find(action.source, combatants)
	request.source_position = source.position if source != null else action.release_origin
	if impact != null:
		request.incoming_travel_direction = impact.projectile_travel_direction
	_apply_damage_taken(request, body)
	return request


static func critical_roll(attempt: int, sequence: int, impact_index: int, victim_id: int) -> int:
	var x := ((attempt * 73856093) ^ (sequence * 19349663)
		^ (maxi(0, impact_index) * 83492791) ^ (victim_id * 50331653)) & 0x7fffffff
	for round_index: int in 3:
		x = (x * 48271 + 11) % 2147483647
	return x % StatRegistry.BPS


static func _apply_critical(request: DamageRequest) -> void:
	const CRITICAL_MULTIPLIER_BPS := 15000
	if request.pre_defense_amount >= 0:
		request.pre_defense_amount = DamageFormula.pre_defense(request.pre_defense_amount, CRITICAL_MULTIPLIER_BPS)
		return
	var coefficient := DamageFormula.pre_defense(request.coefficient_bps, CRITICAL_MULTIPLIER_BPS)
	if coefficient <= DamageRequest.MAX_COEFFICIENT_BPS:
		request.coefficient_bps = coefficient
	else:
		request.pre_defense_amount = DamageFormula.pre_defense(request.attack, coefficient)


static func _apply_conditional_damage(action: ActionInstance, request: DamageRequest,
		target: Combatant, statuses: ActorStatuses, tick: int) -> void:
	if action.source_damage_effects.is_empty() or action.detached:
		return
	if action.definition.category not in [ActionDef.NORMAL, ActionDef.WEAPON_ACTIVE, ActionDef.CLASS_ACTIVE]:
		return
	var rear := ActorFacing.from_behind(request.victim_position, request.victim_facing, request.source_position)
	var distance_squared := request.source_position.distance_squared_to(request.victim_position)
	var bonus := 0
	for effect: ConditionalSkillEffect in action.source_damage_effects:
		if effect.kind == ConditionalSkillEffect.Kind.FULL_HP_PHYSICAL_ATTACK:
			if request.damage_channel == DamageRequest.PHYSICAL and target.state.hp() == target.state.max_hp():
				request.attack = mini(StatRegistry.MAX_VALUE,
					DamageFormula.pre_defense(request.attack, StatRegistry.BPS + effect.value_bps))
			continue
		bonus += effect.bonus_bps(null, target.state, distance_squared, statuses, tick, target.large_or_boss, rear)
	if bonus == 0:
		return
	var multiplier := StatRegistry.BPS + mini(bonus, StatRegistry.MAX_PERCENT_BPS)
	if request.pre_defense_amount < 0:
		var coefficient := DamageFormula.pre_defense(request.coefficient_bps, multiplier)
		if coefficient <= DamageRequest.MAX_COEFFICIENT_BPS:
			request.coefficient_bps = coefficient
			return
		request.pre_defense_amount = DamageFormula.pre_defense(request.attack, coefficient)
	else:
		request.pre_defense_amount = DamageFormula.pre_defense(request.pre_defense_amount, multiplier)
	request.pre_defense_amount = mini(request.pre_defense_amount, DamageRequest.MAX_PRE_DEFENSE_AMOUNT)


@warning_ignore("integer_division")
static func _apply_damage_taken(request: DamageRequest, victim: Combatant) -> void:
	if victim == null or victim.damage_taken_bps == StatRegistry.BPS:
		return
	if request.pre_defense_amount >= 0:
		request.pre_defense_amount = request.pre_defense_amount * victim.damage_taken_bps / StatRegistry.BPS
	else:
		request.coefficient_bps = request.coefficient_bps * victim.damage_taken_bps / StatRegistry.BPS


## At release, verify both actors and current contact range. At projectile impact,
## the source may be dead/removed; its original family and attack snapshot remain.
## Team membership and actor ID non-reuse within an attempt are host invariants.
static func _target_status(release: ActionInstance, combatants: Dictionary, in_flight: bool) -> StringName:
	# An opted-in continuation uses the scheduler's original validated aim.
	# Only the caster's current post-movement origin needs validation; swept
	# first-contact resolution still selects an actual hostile victim per arrow.
	if release.carries_frozen_heading:
		var caster := _find(release.source, combatants)
		if caster == null or not caster.is_alive():
			return IntentRejection.ACTOR_DEAD
		if not caster.state.uses_typed_stats() or not caster.position.is_finite():
			return IntentRejection.INVALID_PAYLOAD
		return &"" if caster.position == release.release_origin else INVALID_RELEASE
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
	if release.definition.projectile_warning_radius == 0.0 and not TargetSelector.within_reach(release.release_origin, target.position, release.release_reach()):
		return IntentRejection.OUT_OF_REACH
	# Both phases consume the same post-movement position snapshot.
	if (not release.is_chain_hop() and source.position != release.release_origin) or target.position != release.release_target:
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
