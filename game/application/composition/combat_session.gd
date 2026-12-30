class_name CombatSession
extends RefCounted
## First composition root (F04-T05): wires SimulationHost + SpawnService + EnemyChaseSource +
## SimulationClockAdapter for one combat attempt at a time. Plain object, no autoloads.
##
## Later features plug in here: F05/F06 call register_player() with a Warrior/Mage spawn and
## their IntentSource; F07 calls enqueue_spawns() / spawner() for wave schedules; F15 extends
## this session rather than creating another run loop. The session's own `stepped` signal
## survives restarts (the host's connections are dropped by host.stop(), so the session
## re-subscribes after every start()).
##
## Per step, D11-b phase 5(e) runs after the host step: spawns due for the next tick.

signal stepped(result: StepResult)
## D11-b phase 5(a)-(d) seam. Emitted after every host step and BEFORE the spawn pass (5(e)),
## with the step result. F07 connects here to run regen/rewards/run-state evaluation and, for
## example, clear pending spawns (spawner().cancel_all_pending()) after player death (D02) or
## boss death. Call skip_spawn_pass() from a handler to suppress this step's spawn pass (no
## placement, no RNG draw). Handlers are connected by the owner and must be re-connected only
## once: the session signal survives restarts. Order per step: host phases 0-4, then
## phase5_pre_spawn, then spawn pass, then `stepped`.
signal phase5_pre_spawn(result: StepResult)

var _arena: ArenaDefinition
var _host := SimulationHost.new()
var _spawner: SpawnService
var _clock := SimulationClockAdapter.new()
var _generation_counter: int = 0
var _attempt_id: int = 0
var _skip_spawn_pass: bool = false
var _player_source_bound: bool = false
var _last_start_cancelled: Array[SpawnResult] = []
var _w2_origin_phase_step: StepResult
var _w2_origin_phase_proofs: Dictionary[int, W2LethalOriginStep] = {}


func _init(arena: ArenaDefinition = null) -> void:
	_arena = arena if arena != null else ArenaDefinition.fixture()
	_spawner = SpawnService.new(_arena)


## Starts a new generation (a strictly increasing host generation per start). Returns false and
## fills `diagnostics` on failure. Anything from a previous start is stopped/cancelled first.
## Supplying an enemy builder selects the typed contract for the entire attempt.
## Default callers keep the stock spawn fixture and the V1 host contract.
func start(attempt_id: int, run_seed: int, diagnostics: ValidationResult,
		character_id: StringName = &"", typed_enemy_builder: Callable = Callable()) -> bool:
	if _host.weapon_rebind_in_progress():
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "combat_session", "start", "A prepared weapon transaction holds this attempt.")
		return false
	_last_start_cancelled = stop()
	if not typed_enemy_builder.is_null() and not typed_enemy_builder.is_valid():
		diagnostics.add(IntentRejection.INVALID_PAYLOAD, "combat_session", "enemy_builder", "Invalid typed enemy builder.")
		return false
	_generation_counter += 1
	if not _host.start(_generation_counter, diagnostics, attempt_id, character_id, typed_enemy_builder.is_valid(), _arena.half_extents, run_seed):
		return false
	_attempt_id = attempt_id
	_spawner.begin(_generation_counter, attempt_id, run_seed, typed_enemy_builder)
	_host.stepped.connect(_on_host_stepped)
	_host.add_source(EnemyChaseSource.new())
	_clock.bind_host(_host)
	_spawner.process(_host)
	return true


## Cancels pending spawns (returned, never silently lost), stops the host and unbinds the clock.
func stop() -> Array[SpawnResult]:
	if _host.weapon_rebind_in_progress():
		return []
	_player_source_bound = false
	_w2_origin_phase_step = null
	_w2_origin_phase_proofs.clear()
	var cancelled: Array[SpawnResult] = _spawner.stop()
	_host.stop()
	if is_instance_valid(_clock):
		_clock.bind_host(null)
	return cancelled


## Releases the clock Node when the session owns the tree attachment (call after stop()).
func dispose() -> void:
	if _host.weapon_rebind_in_progress():
		return
	stop()
	if is_instance_valid(_clock):
		if _clock.get_parent() != null:
			_clock.get_parent().remove_child(_clock)
		_clock.free()


func is_running() -> bool:
	return _host.is_running()


func generation() -> int:
	return _generation_counter


func attempt_id() -> int:
	return _attempt_id


func host() -> SimulationHost:
	return _host


func spawner() -> SpawnService:
	return _spawner


func arena() -> ArenaDefinition:
	return _arena


## Add to the scene tree to run the session from frames (SimulationClockAdapter._process).
func clock() -> SimulationClockAdapter:
	return _clock


func snapshot(include_projectile_visuals: bool = false) -> SimulationSnapshot:
	return _host.snapshot(include_projectile_visuals)


func snapshot_visual_state() -> Dictionary:
	return _host.snapshot_visual_state()


## One explicit step (headless tests/tools). Same path as the clock adapter.
func step() -> StepResult:
	return _host.step()


## Registers a player-team actor (first registered = actor 1) and optionally its controller
## (F05/F06). Returns ActorRef.none() with diagnostics on failure. Controllers must be
## order-independent; they are dropped by stop().
func register_player(spawn: ActorSpawn, source: IntentSource, diagnostics: ValidationResult) -> ActorRef:
	var ref: ActorRef = _host.register_actor(spawn, diagnostics)
	if ref == null:
		return ActorRef.none()
	if source != null and not bind_player_source(source):
		_host.remove_actor(ref)
		return ActorRef.none()
	return ref


## One player source per attempt. Enemy and fixture sources are separate.
func bind_player_source(source: IntentSource) -> bool:
	if not is_running() or source == null or _player_source_bound:
		return false
	_player_source_bound = true
	_host.add_source(source)
	return true


## Feeds spawn requests (F07 schedules or a temporary debug list) and places anything due now.
func enqueue_spawns(requests: Array[SpawnRequest]) -> Array[SpawnResult]:
	var results: Array[SpawnResult] = _spawner.enqueue_list(requests)
	_spawner.process(_host)
	return results


## Convenience: a request scoped to the current generation.
func make_request(spawn_id: StringName, profile_id: StringName, level: int = 1) -> SpawnRequest:
	return SpawnRequest.create(_generation_counter, spawn_id, profile_id, level)


## CANCELLED results of the implicit stop() performed by the last start().
func last_start_cancelled() -> Array[SpawnResult]:
	return _last_start_cancelled


## Suppresses the spawn pass of the step currently being finished (call from phase5_pre_spawn).
func skip_spawn_pass() -> void:
	_skip_spawn_pass = true


## Available only to the synchronous pre-spawn application callback for this
## exact step. Never accept unregistered targets or reconstituted history.
func w2_lethal_origin_for_step(step_result: StepResult, player: ActorRef,
		victim: ActorRef) -> W2LethalOriginStep:
	if (step_result == null or step_result != _w2_origin_phase_step or victim == null
			or step_result.generation != _generation_counter or step_result.attempt_id != _attempt_id
			or not _host.is_running() or _host.is_quiescent() or step_result.tick + 1 != _host.tick()):
		return null
	var proof: W2LethalOriginStep = _w2_origin_phase_proofs.get(victim.actor_id)
	if proof == null or not proof.matches(step_result, player, victim):
		return null
	return proof.detached_for_spawn(_spawner.spawn_id_of(victim))


func _on_host_stepped(result: StepResult) -> void:
	_skip_spawn_pass = false
	var outer := _w2_origin_phase_step == null
	if outer:
		_w2_origin_phase_step = result
		_w2_origin_phase_proofs = _host._take_w2_lethal_origins(result)
	phase5_pre_spawn.emit(result)
	if outer:
		_w2_origin_phase_step = null
		_w2_origin_phase_proofs.clear()
	if not _skip_spawn_pass:
		_spawner.process(_host)
	stepped.emit(result)
