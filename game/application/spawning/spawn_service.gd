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

var _arena: ArenaDefinition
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
var _acc := SpawnAccounting.new()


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
func begin(generation: int, attempt_id: int, run_seed: int) -> void:
	_clear()
	_active = true
	_generation = generation
	_attempt_id = attempt_id
	_rng.seed = hash("%d|%d|%s" % [run_seed, attempt_id, "spawn"])
	_next_due_tick = 0


## Ends the generation. Pending requests are CANCELLED and returned (never silently dropped).
func stop() -> Array[SpawnResult]:
	var cancelled: Array[SpawnResult] = cancel_all_pending()
	_active = false
	_generation = -1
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


## Reconciles accounting after an application-owned bulk removal that suppresses process().
func refresh_live(host: SimulationHost) -> void:
	if _active and host != null and host.is_running() and host.generation() == _generation:
		_acc.live = _count_live(host)


## D11-b phase 5(e). Reads the host's current tick (the next tick to run) and places what is due.
## Returns the placement results (ACCEPTED with actor, or REJECTED host failures).
func process(host: SimulationHost) -> Array[SpawnResult]:
	var outcomes: Array[SpawnResult] = []
	if not _active or host == null or not host.is_running() or host.generation() != _generation:
		return outcomes
	var tick: int = host.tick()
	var live: int = _count_live(host)
	var placed_normal: bool = false
	for request: SpawnRequest in _pending.duplicate():
		if not request.bypass_cap:
			if placed_normal or tick < _next_due_tick:
				continue
			if live >= _arena.enemy_cap:
				_defer_once(request)
				placed_normal = true  # the head normal request blocks the rest (FIFO)
				continue
		var result: SpawnResult = _place(host, request)
		_pending.erase(request)
		_deferred_ids.erase(request.spawn_id)
		outcomes.append(result)
		if result.is_placed():
			live += 1
			_acc.placed_total += 1
			placed.emit(result)
		else:
			_acc.failed_total += 1
			failed.emit(result)
		if not request.bypass_cap:
			placed_normal = true
			_next_due_tick = tick + _arena.spawn_interval_ticks
	_acc.pending = _pending.size()
	_acc.live = live
	return outcomes


func _place(host: SimulationHost, request: SpawnRequest) -> SpawnResult:
	var drawn_edge: int = _rng.randi_range(0, ArenaDefinition.EDGE_COUNT - 1)
	var drawn_t: float = _rng.randf()
	var edge: int = drawn_edge if request.edge == SpawnRequest.DRAW else request.edge
	var t: float = drawn_t if request.t == -1.0 else request.t
	var spawn: ActorSpawn = ActorSpawn.from_fixture(request.profile_id, Combatant.Team.ENEMY, _arena.edge_position(edge, t), request.level)
	var result: SpawnResult
	if spawn == null:
		result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_UNKNOWN_PROFILE)
		return result
	var diagnostics := ValidationResult.new()
	var ref: ActorRef = _register(host, spawn, diagnostics)
	if ref == null:
		result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_HOST_REJECTED)
		result.diagnostics = diagnostics
		return result
	result = SpawnResult.create(request.spawn_id, SpawnResult.Outcome.ACCEPTED)
	result.actor = ref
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
	if not FixtureStatTables.has_profile(request.profile_id) or not FixtureCombatTables.has_row(request.profile_id):
		return SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_UNKNOWN_PROFILE)
	var placement := ValidationResult.new()
	if request.edge != SpawnRequest.DRAW and not _arena.is_valid_edge(request.edge):
		placement.add(ValidationResult.CODE_OUT_OF_RANGE, "spawn_request", "edge", "Edge must be -1 (draw) or 0..3.")
	if request.t != -1.0 and not _arena.is_valid_t(request.t):
		placement.add(ValidationResult.CODE_OUT_OF_RANGE, "spawn_request", "t", "t must be exactly -1 (draw) or finite in [0,1).")
	if not placement.is_valid():
		var invalid: SpawnResult = SpawnResult.create(id, SpawnResult.Outcome.REJECTED, SpawnResult.REASON_INVALID_PLACEMENT)
		invalid.diagnostics = placement
		return invalid
	return SpawnResult.create(id, SpawnResult.Outcome.ACCEPTED)


func _count_live(host: SimulationHost) -> int:
	var count: int = 0
	for entry: CombatantSnapshot in host.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			count += 1
	return count


func _clear() -> void:
	_pending.clear()
	_seen_ids.clear()
	_deferred_ids.clear()
	_spawn_to_actor.clear()
	_actor_to_spawn.clear()
	_acc = SpawnAccounting.new()
