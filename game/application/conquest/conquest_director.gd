class_name ConquestDirector
extends RefCounted
## Drives a ConquestRun from a CombatSession (D11-b phase 5(d)/(e)). Connects once to
## session.phase5_pre_spawn; the owner starts the session and registers the player, then calls
## begin()/retry(). Publishes ConquestEvents through `conquest_event`.
##
## D01 wave healing, D15-j boss enrage and D11-d shuffle share the session's authoritative APIs.

signal conquest_event(event: ConquestEvent)

var run := ConquestRun.new()
var session: CombatSession
var player: ActorRef = ActorRef.none()
var run_seed: int = 0
var last_enrage_message: bool = false
var _generation: int = -1
var _character_id: StringName = &""
var _boss_id: StringName = &""
var _boss_ref: ActorRef = ActorRef.none()
var _scale_wave_by_spawn: Dictionary = {}  # spawn_id -> int wave
var _profile_by_spawn: Dictionary = {}  # spawn_id -> StringName
var _wave_spawn_ids: Array[StringName] = []
var _delivered: Dictionary = {}  # identity -> true (duplicate delivery guard)
var _wired: bool = false
## Data of the configured Area 02+; null runs the unchanged Area 01 route.
var _content: AreaRunContent
## Drives the data boss of Area 02+; idle on the stock route.
var boss_driver := AreaBossDriver.new()
## Test seam: when non-empty replaces the built schedule of the next wave start.
## Error sink (default push_error). Tests inject a recorder because the bootstrap check treats
## engine "ERROR:" log lines as failures.
var report_error: Callable = _default_report
var schedule_override: Array[WaveEntry] = []


func _init(p_session: CombatSession) -> void:
	session = p_session


## Selects the area of the following begin()/start_farm()/retry() calls. Null or Area 01
## restores the stock route. The session must have been started with the content's enemy_builder.
func configure_area(content: AreaRunContent) -> void:
	_content = null if content == null or content.is_stock() else content


func area_id() -> StringName:
	return &"area_01" if _content == null else _content.area.id


## Starts a fresh run (wave `start_wave`, attempt id from the already started session).
## For Area 02+ the authored final and farm waves apply and `final_wave` is ignored.
func begin(p_player: ActorRef, p_run_seed: int, start_wave: int = 1, final_wave: int = WaveFixture.FINAL_WAVE) -> void:
	_wire()
	_attach(p_player, p_run_seed)
	_delivered.clear()
	if _content == null:
		_handle(run.begin(session.attempt_id(), start_wave, final_wave))
	else:
		_handle(run.begin(session.attempt_id(), start_wave, _content.area.final_wave,
			_content.area.farm_wave, _content.area.id, _character_id, session.generation()))


## Retry after FAILED: the owner restarted the session with a new attempt id and re-registered
## the player. Same wave, new attempt. Returns false (nothing changes) if not retryable.
func retry(p_player: ActorRef) -> bool:
	_wire()
	if run.phase != ConquestRun.Phase.FAILED or session.attempt_id() <= run.attempt_id:
		return false
	_attach(p_player, run_seed)
	_handle(run.retry(session.attempt_id(), -1 if _content == null else session.generation()))
	return true


## Starts farm after persistence accepted the conquest event and the caller started a fresh attempt.
func start_farm(p_player: ActorRef, p_run_seed: int) -> void:
	_wire()
	_attach(p_player, p_run_seed)
	_delivered.clear()
	if _content == null:
		_handle(run.begin_farm(session.attempt_id()))
	else:
		_handle(run.begin_farm(session.attempt_id(), _content.area.farm_wave, _content.area.final_wave,
			_content.area.id, _character_id, session.generation()))


## F15 reads immutable enemy entitlement inputs after deaths (phase 4 removal, before cleanup).
func reward_metadata(actor: ActorRef) -> Dictionary:
	var spawn_id: StringName = session.spawner().spawn_id_of(actor)
	if spawn_id == &"":
		return {}
	var metadata := {
		"attempt_id": run.attempt_id,
		"spawn_id": spawn_id,
		"profile_id": _profile_by_spawn.get(spawn_id, &""),
		"scale_wave": _scale_wave_by_spawn.get(spawn_id, 1),
		"wave": run.wave,
		"cycle": run.cycle,
	}
	if _content != null:
		metadata["area_id"] = _content.area.id
	return metadata


## D11-b phase 5(a): F15 calls once per pre-spawn step before reward handling.
func regenerate_player_if_due(amount: int) -> int:
	if run.phase != ConquestRun.Phase.WAVE or amount <= 0 or (run.wave_tick + 1) % 60 != 0:
		return 0
	return session.host().heal_actor(player, amount)


func bookkeeping_sizes() -> Dictionary:
	return {
		"delivered": _delivered.size(),
		"wave_spawn_ids": _wave_spawn_ids.size(),
		"scale_wave_by_spawn": _scale_wave_by_spawn.size(),
		"profile_by_spawn": _profile_by_spawn.size(),
	}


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
	var player_snapshot: CombatantSnapshot = session.host().actor_snapshot(player)
	_character_id = &"" if player_snapshot == null else player_snapshot.actor.character_id
	_boss_id = &""
	_boss_ref = ActorRef.none()
	boss_driver.reset()
	_scale_wave_by_spawn.clear()
	_profile_by_spawn.clear()
	_wave_spawn_ids.clear()
	session.spawner().enable_bounded_scopes()
	session.spawner().set_enemy_cap(0 if _content == null else _content.area.enemy_cap)
	last_enrage_message = false


func _on_pre_spawn(result: StepResult) -> void:
	if result.generation != _generation or run.attempt_id != session.attempt_id():
		return  # stale generation: never alters the current attempt
	var host: SimulationHost = session.host()
	var player_alive: bool = host.actor_state(player) != null
	# Enrage can publish synchronously. Preserve the actor facts observed before its listeners run.
	var live: int = host.actor_count(Combatant.Team.ENEMY)
	var boss_dead: bool = false
	if _boss_id != &"":
		if _boss_ref.is_none():
			_boss_ref = session.spawner().actor_for(_boss_id)
		if not _boss_ref.is_none():
			var boss: ActorCombatState = host.actor_state(_boss_ref)
			boss_dead = boss == null
			if boss != null and player_alive and _content != null:
				_drive_boss(result)
			elif boss != null and player_alive:
				var enrage: Array[ConquestEvent] = run.check_enrage(boss.hp(), boss.max_hp())
				if not enrage.is_empty():
					_handle(enrage)
	_handle(run.step(player_alive, session.spawner().pending_count(), live, boss_dead))


func _drive_boss(result: StepResult) -> void:
	if not boss_driver.is_active():
		boss_driver.start(AreaBossContent.record(_content.area.boss_id), _boss_ref)
	var adds := boss_driver.step(session.host(), result, player, run.wave,
		func(spawn_id: StringName) -> ActorRef: return session.spawner().actor_for(spawn_id))
	if not adds.is_empty():
		_enqueue(adds)


func _handle(events: Array[ConquestEvent]) -> void:
	for event: ConquestEvent in events:
		if event.attempt_id != run.attempt_id or event.wave != run.wave or event.cycle != run.cycle:
			continue
		event.session_generation = session.generation()
		event.character_id = _character_id
		if _delivered.has(event.identity):
			continue
		_delivered[event.identity] = true
		match event.type:
			ConquestEvent.RUN_FAILED:
				session.spawner().cancel_all_pending()
				session.skip_spawn_pass()
				_clear_remaining_enemies()
				_retire_scope(event.wave, event.cycle)
			ConquestEvent.WAVE_COMPLETED:
				if run.is_boss_wave():
					_clear_remaining_enemies()
				_heal_player_for_wave()
				_retire_scope(event.wave, event.cycle)
				last_enrage_message = false
			ConquestEvent.BOSS_ENRAGED:
				last_enrage_message = true
				var boss: CombatantSnapshot = session.host().actor_snapshot(_boss_ref)
				if boss != null:
					var state := session.host().actor_state(_boss_ref)
					if state != null and state.uses_typed_stats():
						_queue_typed_enemy_phase(_boss_ref, boss.actor.definition_id,
							int(_scale_wave_by_spawn.get(_boss_id, 1)), true)
					else:
						session.host().set_actor_combat_params(
							_boss_ref,
							FixtureCombatTables.enraged_move_speed(boss.actor.definition_id),
							FixtureCombatTables.enraged_attack_interval_ticks(boss.actor.definition_id)
						)
				_enqueue(WaveSchedule.build_enrage_adds(run.wave))
			ConquestEvent.WAVE_STARTED:
				last_enrage_message = false
				_prune_delivered_for_wave(event.identity)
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
	session.spawner().refresh_live(session.host())


func _retire_scope(wave: int, cycle: int) -> void:
	var rank: int = SpawnService.scope_rank_for_wave(wave, cycle)
	# WAVE_COMPLETED already retired this exact scope. A later terminal failure
	# in the intermission must not retire it twice or mask any live successor.
	if session.spawner().is_last_retired_scope(rank):
		return
	if not session.spawner().retire_scope(rank, session.host()):
		report_error.call("ConquestDirector: cannot retire completed spawn scope wave=%d cycle=%d" % [wave, cycle])
		return
	for spawn_id: StringName in _wave_spawn_ids:
		_scale_wave_by_spawn.erase(spawn_id)
		_profile_by_spawn.erase(spawn_id)
	_wave_spawn_ids.clear()


func _prune_delivered_for_wave(start_identity: StringName) -> void:
	var retained := {start_identity: true}
	var completed: ConquestEvent = run.completed_event()
	if completed != null:
		retained[completed.identity] = true
	_delivered = retained


func _heal_player_for_wave() -> void:
	var state: ActorCombatState = session.host().actor_state(player)
	if state == null or state.hp() <= 0:
		return
	var heal_pct: int = WaveFixture.HEAL_PCT if _content == null else _content.area.heal_pct
	var amount: int = state.max_hp() * heal_pct / 100
	session.host().heal_actor(player, amount)


func _start_wave() -> void:
	var scope_rank: int = SpawnService.scope_rank_for_wave(run.wave, run.cycle)
	if not session.spawner().begin_scope(scope_rank):
		report_error.call("ConquestDirector: cannot open spawn scope wave=%d cycle=%d" % [run.wave, run.cycle])
		_handle(run.fail(&"spawn_scope_failed"))
		return
	_wave_spawn_ids.clear()
	_scale_wave_by_spawn.clear()
	_profile_by_spawn.clear()
	var rng: RandomNumberGenerator = session.spawner().spawn_rng()
	var entries: Array[WaveEntry]
	boss_driver.reset()
	if run.is_boss_wave():
		entries = (WaveSchedule.build_boss(run.wave, rng) if _content == null
			else _content.boss_entries(run.wave))
		_boss_id = entries[0].spawn_id
		_boss_ref = ActorRef.none()
	else:
		if _content == null:
			entries = WaveSchedule.build_ordinary(WaveFixture.FARM_WAVE if run.farm else run.wave, run.cycle, rng)
		else:
			entries = _content.ordinary_entries(run.wave, run.cycle)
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
		_profile_by_spawn[entry.spawn_id] = entry.profile_id
		_wave_spawn_ids.append(entry.spawn_id)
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
	var snap: CombatantSnapshot = session.host().actor_snapshot(result.actor)
	if snap == null:
		return
	var state := session.host().actor_state(result.actor)
	if state != null and state.uses_typed_stats():
		_queue_typed_enemy_phase(result.actor, snap.actor.definition_id, wave, false)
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


func _queue_typed_enemy_phase(actor: ActorRef, definition_id: StringName, wave: int, enraged: bool) -> void:
	var state := session.host().actor_state(actor)
	if state == null:
		return
	var diag := ValidationResult.new()
	var rows: Array[TypedStatContribution] = (V101W1BattleContent.enemy_phase_rows(definition_id, wave, enraged, diag)
		if _content == null else EnemyArchetypeContent.phase_rows(_content.area.id, definition_id, wave, diag))
	if not diag.is_valid():
		report_error.call("ConquestDirector: invalid typed enemy phase: %s" % diag.summary())
		return
	var cadence: int = FixtureCombatTables.enraged_attack_interval_ticks(definition_id) if enraged else 0
	var code := session.host().queue_stat_change_v101(actor, state.level(), rows, cadence)
	if code != &"":
		report_error.call("ConquestDirector: typed enemy phase rejected: %s" % code)
