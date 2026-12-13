class_name ConquestDirector
extends RefCounted
## Drives a ConquestRun from a CombatSession (D11-b phase 5(d)/(e)). Connects once to
## session.phase5_pre_spawn; the owner starts the session and registers the player, then calls
## begin()/retry(). Publishes ConquestEvents through `conquest_event`.
##
## Known gaps (documented, no rule invented): the wave-complete heal (D01) has no host heal API,
## so only the wave_completed event is published (F15 applies the heal); boss enraged
## speed/interval cannot be switched through existing F03/F04 APIs, so only the event and the
## 4 adds happen; the schedule shuffle uses a director-owned stream seeded
## hash("run_seed|attempt|schedule|wave|cycle") because the spawner's RNG is private (F04).

signal conquest_event(event: ConquestEvent)

var run := ConquestRun.new()
var session: CombatSession
var player: ActorRef = ActorRef.none()
var run_seed: int = 0
var last_enrage_message: bool = false
var _generation: int = -1
var _boss_id: StringName = &""
var _boss_ref: ActorRef = ActorRef.none()
var _scale_wave_by_spawn: Dictionary = {}  # spawn_id -> int wave
var _delivered: Dictionary = {}  # identity -> true (duplicate delivery guard)
var _wired: bool = false
## Test seam: when non-empty replaces the built schedule of the next wave start.
## Error sink (default push_error). Tests inject a recorder because the bootstrap check treats
## engine "ERROR:" log lines as failures.
var report_error: Callable = _default_report
var schedule_override: Array[WaveEntry] = []


func _init(p_session: CombatSession) -> void:
	session = p_session


## Starts a fresh run (wave `start_wave`, attempt id from the already started session).
func begin(p_player: ActorRef, p_run_seed: int, start_wave: int = 1, final_wave: int = WaveFixture.FINAL_WAVE) -> void:
	_wire()
	_attach(p_player, p_run_seed)
	_delivered.clear()
	_handle(run.begin(session.attempt_id(), start_wave, final_wave))


## Retry after FAILED: the owner restarted the session with a new attempt id and re-registered
## the player. Same wave, new attempt. Returns false (nothing changes) if not retryable.
func retry(p_player: ActorRef) -> bool:
	_wire()
	if run.phase != ConquestRun.Phase.FAILED or session.attempt_id() <= run.attempt_id:
		return false
	_attach(p_player, run_seed)
	_handle(run.retry(session.attempt_id()))
	return true


## Breaks the session <-> director reference cycle. Call before dropping the director; a later
## begin()/retry() re-wires.
func detach() -> void:
	if _wired:
		_wired = false
		session.phase5_pre_spawn.disconnect(_on_pre_spawn)
		session.spawner().placed.disconnect(_on_placed)
		session.spawner().failed.disconnect(_on_spawn_failed)


func is_failed() -> bool:
	return run.phase == ConquestRun.Phase.FAILED


func hud_text() -> String:
	if run.phase == ConquestRun.Phase.FAILED:
		return "FAILED - R retry"
	var label: String = "Farm cycle %d" % run.cycle if run.farm else "Wave %d/%d" % [run.wave, run.final_wave]
	var lines: Array[String] = []
	if run.phase == ConquestRun.Phase.INTERMISSION:
		lines.append("%s done - next in %.1fs" % [label, run.intermission_left / 60.0])
	else:
		lines.append(label)
	if run.conquered():
		lines.append("CONQUERED")
	if last_enrage_message and run.phase == ConquestRun.Phase.WAVE:
		lines.append("The Hollow Warden ENRAGES!")
	return "\n".join(lines)


static func _default_report(message: String) -> void:
	push_error(message)


func _wire() -> void:
	if not _wired:
		_wired = true
		session.phase5_pre_spawn.connect(_on_pre_spawn)
		session.spawner().placed.connect(_on_placed)
		session.spawner().failed.connect(_on_spawn_failed)


func _attach(p_player: ActorRef, p_run_seed: int) -> void:
	player = p_player.duplicate_ref()
	run_seed = p_run_seed
	_generation = session.generation()
	_boss_id = &""
	_boss_ref = ActorRef.none()
	_scale_wave_by_spawn.clear()
	last_enrage_message = false


func _on_pre_spawn(result: StepResult) -> void:
	if result.generation != _generation or run.attempt_id != session.attempt_id():
		return  # stale generation: never alters the current attempt
	var snap: SimulationSnapshot = session.snapshot()
	var player_alive: bool = snap.find(player) != null
	var boss_dead: bool = false
	if _boss_id != &"":
		if _boss_ref.is_none():
			_boss_ref = session.spawner().actor_for(_boss_id)
		if not _boss_ref.is_none():
			var boss: CombatantSnapshot = snap.find(_boss_ref)
			boss_dead = boss == null
			if boss != null and player_alive:
				var enrage: Array[ConquestEvent] = run.check_enrage(boss.actor.hp, boss.actor.max_hp)
				if not enrage.is_empty():
					_handle(enrage)
	var live: int = 0
	for entry: CombatantSnapshot in snap.actors:
		if entry.team == Combatant.Team.ENEMY:
			live += 1
	_handle(run.step(player_alive, session.spawner().pending_count(), live, boss_dead))


func _handle(events: Array[ConquestEvent]) -> void:
	for event: ConquestEvent in events:
		if _delivered.has(event.identity) and event.type != ConquestEvent.WAVE_STARTED:
			continue
		_delivered[event.identity] = true
		match event.type:
			ConquestEvent.RUN_FAILED:
				session.spawner().cancel_all_pending()
				session.skip_spawn_pass()
			ConquestEvent.WAVE_COMPLETED:
				if run.is_boss_wave():
					_clear_remaining_enemies()
				last_enrage_message = false
			ConquestEvent.BOSS_ENRAGED:
				last_enrage_message = true
				_enqueue(WaveSchedule.build_enrage_adds(run.wave))
			ConquestEvent.WAVE_STARTED:
				last_enrage_message = false
				conquest_event.emit(event)
				_start_wave()
				continue
		conquest_event.emit(event)


## D01: boss wave completion removes remaining adds/enemies without rewards (no death events).
func _clear_remaining_enemies() -> void:
	session.spawner().cancel_all_pending()
	for entry: CombatantSnapshot in session.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			session.host().remove_actor(entry.actor.actor)


func _start_wave() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|schedule|%d|%d" % [run_seed, run.attempt_id, run.wave, run.cycle])
	var entries: Array[WaveEntry]
	if run.is_boss_wave():
		entries = WaveSchedule.build_boss(run.wave, rng)
		_boss_id = entries[0].spawn_id
		_boss_ref = ActorRef.none()
	else:
		entries = WaveSchedule.build_ordinary(WaveFixture.FARM_WAVE if run.farm else run.wave, run.cycle, rng)
		_boss_id = &""
	if not schedule_override.is_empty():
		entries = schedule_override.duplicate()
	session.spawner().reset_cadence(session.host().tick())
	_enqueue(entries)


func _enqueue(entries: Array[WaveEntry]) -> void:
	var requests: Array[SpawnRequest] = []
	for entry: WaveEntry in entries:
		var request: SpawnRequest = session.make_request(entry.spawn_id, entry.profile_id)
		request.edge = entry.edge
		request.t = entry.t
		request.bypass_cap = entry.bypass_cap
		if entry.scale_wave > 1:
			_scale_wave_by_spawn[entry.spawn_id] = entry.scale_wave
		requests.append(request)
	var results: Array[SpawnResult] = session.enqueue_spawns(requests)
	for result: SpawnResult in results:
		if result.outcome == SpawnResult.Outcome.REJECTED:
			_fail_spawn(result)
			return


## No policy exists for a scheduled spawn that cannot be placed: fail loudly, never complete.
func _on_spawn_failed(result: SpawnResult) -> void:
	_fail_spawn(result)


func _fail_spawn(result: SpawnResult) -> void:
	if run.phase == ConquestRun.Phase.FAILED or session.generation() != _generation:
		return
	report_error.call("ConquestDirector: spawn %s failed (%s): wave cannot complete; run FAILED" % [result.spawn_id, result.reason])
	_handle(run.fail(&"spawn_failed"))


## D08 wave scaling via the existing phase-0 stat-change path (flat contribution = scaled - base);
## applied before the enemy's first tick of combat. A scaling failure (null from
## StatCalculator.scale_for_wave) is reported with push_error and that enemy is left unscaled.
func _on_placed(result: SpawnResult) -> void:
	var wave: int = _scale_wave_by_spawn.get(result.spawn_id, 0)
	if wave <= 1:
		return
	var snap: CombatantSnapshot = session.snapshot().find(result.actor)
	if snap == null:
		return
	var profile: ClassStatProfile = FixtureStatTables.profile(snap.actor.definition_id)
	var diagnostics := ValidationResult.new()
	var scaled: StatBlock = StatCalculator.scale_for_wave(
		profile.base, wave, FixtureStatTables.ENEMY_HP_PCT_PER_WAVE, FixtureStatTables.ENEMY_ATTACK_PCT_PER_WAVE, diagnostics
	)
	if scaled == null:
		report_error.call("ConquestDirector: wave scaling failed: %s" % diagnostics.summary())
		return
	var flat := StatBlock.create(scaled.max_hp - profile.base.max_hp, scaled.attack - profile.base.attack, 0)
	var contribution := StatContribution.create(&"wave_scaling", flat, StatBlock.new())
	var contributions: Array[StatContribution] = [contribution]
	session.host().queue_stat_change(result.actor, 1, contributions)
