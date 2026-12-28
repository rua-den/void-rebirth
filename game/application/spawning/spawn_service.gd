class_name SpawnService
extends RefCounted
## Application spawn service (D11-b phase 5(e), "scheduled spawns for the next tick"). Not part
## of the F03 host: the composition calls process() once after start() and after every
## host.step(). Fully deterministic: cadence is tick based, placement uses the `spawn` RNG stream
## (D11-d: edge = randi_range(0,3) then t = randf(), drawn for every placement).
##
## Cadence (D01): one normal spawn per `spawn_interval_ticks` while live < enemy_cap; the first
## is due at tick 0. A blocked spawn stays pending (one DEFERRED result on first block) and is
## placed on the first tick live < cap, after which the next one is due interval ticks later.
## bypass_cap requests (boss-wave adds) are placed immediately and consume no interval slot.

signal placed(result: SpawnResult)
signal deferred(result: SpawnResult)
## Host refused a due request (counted in failed_total); carries the spawn id and diagnostics.
signal failed(result: SpawnResult)

## P1-WP08 elite promotion on its own RNG stream; tests may disable it.
var elites := ElitePromotion.new()

const REASON_RETIRED_SCOPE: StringName = &"retired_scope"
const REASON_SCOPE_MISMATCH: StringName = &"scope_mismatch"
const REASON_MALFORMED_SCOPE_ID: StringName = &"malformed_scope_id"

var _arena: ArenaDefinition
var _enemy_builder: Callable
var _active: bool = false
var _generation: int = -1
var _attempt_id: int = 0
var _rng := RandomNumberGenerator.new()
var _pending: Array[SpawnRequest] = []
var _seen_ids: Dictionary = {}  # spawn_id -> true, every id accepted or rejected-as-duplicate-safe
var _deferred_ids: Dictionary = {}
var _spawn_to_actor: Dictionary = {}  # spawn_id -> ActorRef
var _actor_to_spawn: Dictionary = {}  # actor id -> spawn_id
var _next_due_tick: int = 0
var _cap_grace_until: Dictionary[int, int] = {}
var _acc := SpawnAccounting.new()
## F07 opts in to wave-scoped bookkeeping. Generic F04 callers retain attempt-wide history.
var _bounded_scopes_enabled: bool = false
var _active_scope_rank: int = -1
var _retired_scope_through: int = -1
var _scope_spawn_ids: Array[StringName] = []
var _reserved_capacity: int = 0
var _enemy_cap_override: int = 0  # 0: the arena's cap


func _init(arena: ArenaDefinition = null) -> void:
	_arena = arena if arena != null else ArenaDefinition.fixture()


func arena() -> ArenaDefinition:
	return _arena


## The attempt's D11-d spawn stream is shared with F07 schedule shuffling.
func spawn_rng() -> RandomNumberGenerator:
	return _rng


func is_active() -> bool:
	return _active


## Starts a generation: clears everything and seeds the spawn stream from run seed + attempt.
## Trusted typed builder: (profile_id, position, level) -> ActorSpawn or null.
func begin(generation: int, attempt_id: int, run_seed: int, enemy_builder: Callable = Callable()) -> void:
	_clear()
	_enemy_builder = enemy_builder
	_active_scope_rank = -1
	_retired_scope_through = -1
	_active = true
	_generation = generation
	_attempt_id = attempt_id
	_rng.seed = hash("%d|%d|%s" % [run_seed, attempt_id, "spawn"])
	_next_due_tick = 0
	elites.begin(run_seed, attempt_id)


## Enables the opt-in F07 bounded mode. When disabled, F04 keeps attempt-wide duplicate history.
func enable_bounded_scopes() -> void:
	_bounded_scopes_enabled = true


## Opens the one active wave/cycle scope. Rank is monotonic across conquest then farm cycles.
func begin_scope(rank: int) -> bool:
	if not _bounded_scopes_enabled or rank <= _retired_scope_through:
		return false
	if _active_scope_rank >= 0 and _active_scope_rank != rank:
		return false
	_active_scope_rank = rank
	return true


## Retires an already-finished scope after rewards have been consumed and actors removed.
## A retired rank floor rejects any replayed old spawn ID without retaining per-ID tombstones.
func retire_scope(rank: int, host: SimulationHost) -> bool:
	if not _bounded_scopes_enabled or rank != _active_scope_rank or not _pending.is_empty():
		return false
	if host == null or not host.is_running() or host.generation() != _generation:
		return false
	var snapshot: SimulationSnapshot = host.snapshot()
	for spawn_id: StringName in _scope_spawn_ids:
		var actor: ActorRef = _spawn_to_actor.get(spawn_id)
		if actor != null and snapshot.find(actor) != null:
			return false
	for spawn_id: StringName in _scope_spawn_ids:
		var actor: ActorRef = _spawn_to_actor.get(spawn_id)
		if actor != null:
			_actor_to_spawn.erase(actor.actor_id)
		_spawn_to_actor.erase(spawn_id)
		_seen_ids.erase(spawn_id)
		_deferred_ids.erase(spawn_id)
		elites.forget(spawn_id)
	_scope_spawn_ids.clear()
	_cap_grace_until.clear()
	_active_scope_rank = -1
	_retired_scope_through = maxi(_retired_scope_through, rank)
	_acc.live = host.actor_count(Combatant.Team.ENEMY)
	return true


## The last scope has already been fully retired, with no successor opened.
## Allows the director to recognize terminal cleanup during an intermission.
## retire_scope itself remains strict about active scope and actor/pending ownership.
func is_last_retired_scope(rank: int) -> bool:
	return _active and _bounded_scopes_enabled and rank >= 0 and _active_scope_rank == -1 and _retired_scope_through == rank and _pending.is_empty()


func scope_bookkeeping_sizes() -> Dictionary:
	return {
		"active_scope_rank": _active_scope_rank,
		"retired_scope_through": _retired_scope_through,
		"scope_spawn_ids": _scope_spawn_ids.size(),
		"seen_ids": _seen_ids.size(),
		"spawn_to_actor": _spawn_to_actor.size(),
		"actor_to_spawn": _actor_to_spawn.size(),
	}


static func scope_rank_for_wave(wave: int, cycle: int) -> int:
	if wave < 1 or wave > 30 or cycle < 0:
		return -1
	return cycle * 31 + wave


## Authored area cap for this generation; 0 restores the arena's cap. Cleared by begin().
func set_enemy_cap(cap: int) -> void:
	_enemy_cap_override = maxi(0, cap)


func set_reserved_capacity(slots: int) -> void:
	_reserved_capacity = clampi(slots, 0, enemy_cap())


func enemy_cap() -> int:
	return _enemy_cap_override if _enemy_cap_override > 0 else _arena.enemy_cap


## Ends the generation. Pending requests are CANCELLED and returned (never silently dropped).
func stop() -> Array[SpawnResult]:
	var cancelled: Array[SpawnResult] = cancel_all_pending()
	_active = false
	_generation = -1
	_enemy_builder = Callable()
	_clear()
	return cancelled


## F07 hook: the next normal spawn is due at `tick` (for example a new wave's first tick).
func reset_cadence(tick: int) -> void:
	_next_due_tick = tick


func enqueue(request: SpawnRequest) -> SpawnResult:
	var result: SpawnResult = _validate(request)
	if result.outcome == SpawnResult.Outcome.REJECTED:
		_acc.rejected_total += 1
		return result
	_seen_ids[request.spawn_id] = true
	if _bounded_scopes_enabled:
		_scope_spawn_ids.append(request.spawn_id)
	_pending.append(request.duplicate_request())
	_acc.accepted_total += 1
	_acc.pending = _pending.size()
	return result


func enqueue_list(requests: Array[SpawnRequest]) -> Array[SpawnResult]:
	var results: Array[SpawnResult] = []
	for request: SpawnRequest in requests:
		results.append(enqueue(request))
	return results


func cancel(spawn_id: StringName) -> SpawnResult:
	for index: int in _pending.size():
		if _pending[index].spawn_id == spawn_id:
			_pending.remove_at(index)
			_deferred_ids.erase(spawn_id)
			_acc.cancelled_total += 1
			_acc.pending = _pending.size()
			return SpawnResult.create(spawn_id, SpawnResult.Outcome.CANCELLED, SpawnResult.REASON_CANCELLED)
	return SpawnResult.create(spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_NOT_PENDING)


func cancel_all_pending() -> Array[SpawnResult]:
	var results: Array[SpawnResult] = []
	for request: SpawnRequest in _pending:
		results.append(SpawnResult.create(request.spawn_id, SpawnResult.Outcome.CANCELLED, SpawnResult.REASON_CANCELLED))
	_acc.cancelled_total += _pending.size()
	_pending.clear()
	_deferred_ids.clear()
	_acc.pending = 0
	return results


func pending_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for request: SpawnRequest in _pending:
		ids.append(request.spawn_id)
	return ids


func pending_count() -> int:
	return _pending.size()


func accounting() -> SpawnAccounting:
	var copy := SpawnAccounting.new()
	copy.accepted_total = _acc.accepted_total
	copy.pending = _pending.size()
	copy.placed_total = _acc.placed_total
	copy.cancelled_total = _acc.cancelled_total
	copy.failed_total = _acc.failed_total
	copy.rejected_total = _acc.rejected_total
	copy.deferred_events = _acc.deferred_events
	copy.live = _acc.live
	return copy


func actor_for(spawn_id: StringName) -> ActorRef:
	var ref: ActorRef = _spawn_to_actor.get(spawn_id)
	return ActorRef.none() if ref == null else ref.duplicate_ref()


## Spawn identity of a placed actor (reward entitlement key input, D11-c); empty if unknown.
func spawn_id_of(actor: ActorRef) -> StringName:
	if actor == null or actor.generation != _generation:
		return &""
	return _actor_to_spawn.get(actor.actor_id, &"")


## Elite affix of a placed spawn (reward input); empty for an ordinary enemy.
func elite_affix_of(spawn_id: StringName) -> StringName:
	return elites.affix_of(spawn_id)


## Reconciles accounting after an application-owned bulk removal that suppresses process().
func refresh_live(host: SimulationHost) -> void:
	if _active and host != null and host.is_running() and host.generation() == _generation:
		_acc.live = host.actor_count(Combatant.Team.ENEMY)


## D11-b phase 5(e). Reads the host's current tick (the next tick to run) and places what is due.
## Returns the placement results (ACCEPTED with actor, or REJECTED host failures).
func process(host: SimulationHost) -> Array[SpawnResult]:
	var outcomes: Array[SpawnResult] = []
	if not _active or host == null or not host.is_running() or host.generation() != _generation:
		return outcomes
	var tick: int = host.tick()
	var live: int = host.actor_count(Combatant.Team.ENEMY)
	for actor_id: int in _cap_grace_until.keys():
		if _cap_grace_until[actor_id] <= tick or host.actor_state(ActorRef.create(_generation, actor_id)) == null:
			_cap_grace_until.erase(actor_id)
	var counted_live := live - _cap_grace_until.size()
	var placed_normal: bool = false
	for request: SpawnRequest in _pending.duplicate():
		# Signal listeners may cancel the remaining batch (for example, F07 fails the
		# run after a rejected enrage add). The duplicate is only an iteration snapshot;
		# honor cancellation before placing any later request from it.
		if not _pending.has(request) or tick < request.due_tick:
			continue
		if request.uses_reserved_capacity and counted_live >= enemy_cap():
			_defer_once(request)
			continue
		var normal := not request.uses_reserved_capacity and not request.bypass_cap and request.cap_grace_ticks == 0
		if normal:
			if placed_normal or tick < _next_due_tick:
				continue
			if counted_live >= enemy_cap() - _reserved_capacity:
				_defer_once(request)
				placed_normal = true  # the head normal request blocks the rest (FIFO)
				continue
		var result: SpawnResult = _place(host, request)
		_pending.erase(request)
		_deferred_ids.erase(request.spawn_id)
		outcomes.append(result)
		if result.is_placed():
			live += 1
			if request.cap_grace_ticks > 0:
				_cap_grace_until[result.actor.actor_id] = tick + request.cap_grace_ticks
			else:
				counted_live += 1
			_acc.placed_total += 1
			placed.emit(result)
		else:
			_acc.failed_total += 1
			failed.emit(result)
		if normal:
			placed_normal = true
			_next_due_tick = tick + _arena.spawn_interval_ticks
	_acc.pending = _pending.size()
	_acc.live = live
	return outcomes


## N10: stationary supports never spawn beyond the melee patrol disc. Choose the
## nearest of a bounded set of points to the seeded/preferred spot, at least the
## authored distance from the actual player. Earlier spawn RNG is unchanged.
static func support_position(player_position: Vector2, preferred: Vector2,
		minimum_distance: float, placement_radius: float, occupied: Array[Vector2] = []) -> Vector2:
	var best := Vector2.INF
	var best_distance := INF
	var angle := preferred.angle()
	for index: int in 32:
		var candidate := Vector2.from_angle(angle + TAU * float(index) / 32.0) * placement_radius
		if candidate.distance_to(player_position) + CombatConstants.EPS < minimum_distance:
			continue
		var crowded := false
		for other: Vector2 in occupied:
			if candidate.distance_to(other) < 24.0:
				crowded = true
				break
		if crowded:
			continue
		var score := candidate.distance_squared_to(preferred)
		if score < best_distance:
			best = candidate
			best_distance = score
	if best.is_finite():
		return best
	return (-player_position.normalized() if not player_position.is_zero_approx() else Vector2.RIGHT) * placement_radius


func _place(host: SimulationHost, request: SpawnRequest) -> SpawnResult:
	var position := request.position
	if position == Vector2.INF:
		var drawn_edge: int = _rng.randi_range(0, ArenaDefinition.EDGE_COUNT - 1)
		var drawn_t: float = _rng.randf()
		var edge: int = drawn_edge if request.edge == SpawnRequest.DRAW else request.edge
		var t: float = drawn_t if request.t == -1.0 else request.t
		position = _arena.edge_position(edge, t)
	var support := AreaBossContent.support_placement(request.profile_id)
	var stationary := EnemyArchetypeContent.is_stationary_active(request.profile_id)
	if stationary:
		support = EnemyArchetypeContent.stationary_placement(request.profile_id)
	# Explicit ordinary fixture positions remain exact. Scheduled ordinary and
	# rewardless support placements are legal and reachable at actual spawn time.
	if support.x > 0.0 and (request.position == Vector2.INF or request.rewardless):
		var subjects := host.snapshot().actors
		var occupied: Array[Vector2] = []
		if stationary:
			for actor: CombatantSnapshot in subjects:
				if actor.team == Combatant.Team.ENEMY and actor.actor.hp > 0 and actor.actor.definition_id == request.profile_id:
					occupied.append(actor.actor.position)
		for actor: CombatantSnapshot in subjects:
			if actor.team == Combatant.Team.PLAYER and actor.actor.hp > 0:
				position = support_position(actor.actor.position, position, support.x, support.y, occupied)
				break
	var spawn: ActorSpawn
	if _enemy_builder.is_null():
		spawn = ActorSpawn.from_fixture(request.profile_id, Combatant.Team.ENEMY, position, request.level)
	elif _enemy_builder.is_valid():
		var built: Variant = _enemy_builder.call(request.profile_id, position, request.level)
		if built is ActorSpawn:
			spawn = built
	var result: SpawnResult
	if spawn == null:
		result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_UNKNOWN_PROFILE)
		return result
	var diagnostics := ValidationResult.new()
	var ref: ActorRef
	if (spawn.team != Combatant.Team.ENEMY or spawn.definition_id != request.profile_id
			or spawn.position != position or spawn.level != request.level):
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "spawn_service", "enemy_builder",
			"Built spawn differs from the scheduled scope.")
	else:
		elites.promote(spawn, request, elites.alive_count(host, _spawn_to_actor))
		ref = _register(host, spawn, diagnostics)
	if ref == null:
		result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_HOST_REJECTED)
		result.diagnostics = diagnostics
		return result
	result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.ACCEPTED)
	result.actor = ref
	elites.record(request.spawn_id, spawn.elite_affix)
	_spawn_to_actor[request.spawn_id] = ref.duplicate_ref()
	_actor_to_spawn[ref.actor_id] = request.spawn_id
	return result


## Host registration seam (overridable by test doubles to force a host refusal).
func _register(host: SimulationHost, spawn: ActorSpawn, diagnostics: ValidationResult) -> ActorRef:
	return host.register_actor(spawn, diagnostics)


func _defer_once(request: SpawnRequest) -> void:
	if _deferred_ids.has(request.spawn_id):
		return
	_deferred_ids[request.spawn_id] = true
	_acc.deferred_events += 1
	deferred.emit(SpawnResult.create(request.spawn_id, SpawnResult.Outcome.DEFERRED, SpawnResult.REASON_CAP_REACHED))


func _validate(request: SpawnRequest) -> SpawnResult:
	if request == null or request.spawn_id == &"" or request.level < 1:
		return SpawnResult.create(&"" if request == null else request.spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_INVALID_REQUEST)
	var id: StringName = request.spawn_id
	if not _active:
		return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_NOT_ACTIVE)
	if request.generation != _generation:
		return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_STALE_GENERATION)
	if _seen_ids.has(id):
		return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_DUPLICATE_SPAWN_ID)
	if _bounded_scopes_enabled:
		var scope_rank: int = _scope_rank_from_id(id)
		if scope_rank < 0:
			return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, REASON_MALFORMED_SCOPE_ID)
		if scope_rank <= _retired_scope_through:
			return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, REASON_RETIRED_SCOPE)
		if scope_rank != _active_scope_rank:
			return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, REASON_SCOPE_MISMATCH)
	if not _is_known_profile(request.profile_id):
		return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_UNKNOWN_PROFILE)
	var placement := ValidationResult.new()
	if (request.due_tick < 0 or request.cap_grace_ticks < 0
			or (request.position != Vector2.INF and not request.position.is_finite())
			or (request.cap_grace_ticks > 0 and (request.position == Vector2.INF or request.bypass_cap))):
		placement.add(ValidationResult.CODE_OUT_OF_RANGE, "spawn_request", "schedule", "Invalid local spawn schedule.")
	if request.edge != SpawnRequest.DRAW and not _arena.is_valid_edge(request.edge):
		placement.add(ValidationResult.CODE_OUT_OF_RANGE, "spawn_request", "edge", "Edge must be -1 (draw) or 0..3.")
	if request.t != -1.0 and not _arena.is_valid_t(request.t):
		placement.add(ValidationResult.CODE_OUT_OF_RANGE, "spawn_request", "t", "t must be exactly -1 (draw) or finite in [0,1).")
	if not placement.is_valid():
		var invalid: SpawnResult = SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_INVALID_PLACEMENT)
		invalid.diagnostics = placement
		return invalid
	return SpawnResult.create(id, SpawnResult.Outcome.ACCEPTED)


## Stock fixture profiles always; data archetypes only when a typed builder can construct them.
func _is_known_profile(profile_id: StringName) -> bool:
	if FixtureStatTables.has_profile(profile_id) and FixtureCombatTables.has_row(profile_id):
		return true
	return _enemy_builder.is_valid() and (EnemyArchetypeContent.has_archetype(profile_id)
		or AreaBossContent.has_boss(profile_id))


static func _scope_rank_from_id(spawn_id: StringName) -> int:
	var value: String = String(spawn_id)
	var cycle_separator: int = value.find("c")
	if cycle_separator < 2 or not value.begins_with("w"):
		return -1
	var wave_text: String = value.substr(1, cycle_separator - 1)
	if not wave_text.is_valid_int():
		return -1
	var tail: String = value.substr(cycle_separator + 1)
	var digits: String = ""
	for index: int in tail.length():
		var character: String = tail.substr(index, 1)
		if character < "0" or character > "9":
			break
		digits += character
	if digits.is_empty() or not digits.is_valid_int():
		return -1
	var suffix: String = tail.substr(digits.length())
	var suffix_valid: bool = (
		suffix == "boss"
		or (suffix.begins_with("s") and suffix.substr(1).is_valid_int())
		or (suffix.begins_with("add") and suffix.substr(3).is_valid_int())
		or (suffix.begins_with("extra") and suffix.substr(5).is_valid_int())
	)
	if not suffix_valid:
		return -1
	return scope_rank_for_wave(wave_text.to_int(), digits.to_int())


func _clear() -> void:
	_pending.clear()
	_seen_ids.clear()
	_deferred_ids.clear()
	_spawn_to_actor.clear()
	_actor_to_spawn.clear()
	_scope_spawn_ids.clear()
	_enemy_cap_override = 0
	_reserved_capacity = 0
	_cap_grace_until.clear()
	elites.clear()
	_acc = SpawnAccounting.new()
