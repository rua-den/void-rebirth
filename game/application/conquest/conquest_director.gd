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
var _rewardless_spawns: Dictionary[StringName, bool] = {}
var _scripted_enemies: Dictionary[StringName, AreaBossDriver] = {}
var _next_extra_spawn: int = 0

const SPLIT_DELAY_TICKS: int = 20
const SPLIT_CAP_GRACE_TICKS: int = 60
const SPLIT_OFFSET: float = 16.0
var _delivered: Dictionary = {}  # identity -> true (duplicate delivery guard)
var _wired: bool = false
var _area := AreaRunBinding.new()
## Drives the data boss of Area 02+; idle on the stock route.
var boss_driver := AreaBossDriver.new()
## Test seam: when non-empty replaces the built schedule of the next wave start.
## Error sink (default push_error). Tests inject a recorder because the bootstrap check treats
## engine "ERROR:" log lines as failures.
var report_error: Callable = _default_report
var schedule_override: Array[WaveEntry] = []


func _init(p_session: CombatSession) -> void:
	session = p_session


## Selects the area of the following begin()/start_farm()/retry() calls that name no area.
## Null restores Area 01. The session must have been started with the content's enemy_builder.
func configure_area(content: AreaRunContent) -> void:
	_area.use(content)


func area_id() -> StringName:
	return _area.content.area.id


## Starts a fresh run (wave `start_wave`, attempt id from the already started session).
## Naming `p_area_id` selects that area's data and records the id, character and session on the
## run, so its clears can be persisted. For Area 02+ `final_wave` comes from the area row.
func begin(p_player: ActorRef, p_run_seed: int, start_wave: int = 1,
		final_wave: int = WaveFixture.FINAL_WAVE, p_area_id: StringName = &"") -> void:
	if not _area.select(p_area_id):
		report_error.call("ConquestDirector: area %s has no run content" % p_area_id)
		return
	_wire()
	_attach(p_player, p_run_seed)
	_delivered.clear()
	_handle(run.begin(session.attempt_id(), start_wave, _area.content.final_wave(final_wave),
		_area.content.area.farm_wave, _area.recorded_id,
		_area.character(_character_id), _area.generation(session.generation())))


## Retry after FAILED: the owner restarted the session with a new attempt id and re-registered
## the player. Same wave, new attempt. Returns false (nothing changes) if not retryable.
func retry(p_player: ActorRef) -> bool:
	_wire()
	if run.phase != ConquestRun.Phase.FAILED or session.attempt_id() <= run.attempt_id:
		return false
	_attach(p_player, run_seed)
	_handle(run.retry(session.attempt_id(), _area.retry_generation(session.generation())))
	return true


## Starts farm after persistence accepted the conquest event and the caller started a fresh attempt.
func start_farm(p_player: ActorRef, p_run_seed: int, p_area_id: StringName = &"") -> void:
	if not _area.select(p_area_id):
		report_error.call("ConquestDirector: area %s has no run content" % p_area_id)
		return
	_wire()
	_attach(p_player, p_run_seed)
	_delivered.clear()
	_handle(run.begin_farm(session.attempt_id(), _area.content.area.farm_wave,
		_area.content.final_wave(WaveFixture.FINAL_WAVE), _area.recorded_id,
		_area.character(_character_id), _area.generation(session.generation())))


## F15 reads immutable enemy entitlement inputs after deaths (phase 4 removal, before cleanup).
func reward_metadata(actor: ActorRef) -> Dictionary:
	var spawn_id: StringName = session.spawner().spawn_id_of(actor)
	if spawn_id == &"" or _rewardless_spawns.has(spawn_id):
		return {}
	var metadata := {
		"attempt_id": run.attempt_id,
		"spawn_id": spawn_id,
		"profile_id": _profile_by_spawn.get(spawn_id, &""),
		"scale_wave": _scale_wave_by_spawn.get(spawn_id, 1),
		"wave": run.wave,
		"cycle": run.cycle,
	}
	if not _area.content.is_stock():
		metadata["area_id"] = _area.content.area.id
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
	boss_driver.reset()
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
	_rewardless_spawns.clear()
	_scripted_enemies.clear()
	_scale_wave_by_spawn.clear()
	_profile_by_spawn.clear()
	_wave_spawn_ids.clear()
	session.spawner().enable_bounded_scopes()
	session.spawner().set_enemy_cap(_area.content.enemy_cap_override())
	run.repeating_chapters = _area.content.repeating_chapters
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
			if boss_dead:
				boss_driver.retire_rifts(host, session.spawner())
			if boss != null and player_alive and not _area.content.is_stock():
				var adds := boss_driver.drive(_area.content.area.boss_id, _boss_ref, session, result,
					player, run.wave, _reserve_extra_id)
				if not adds.is_empty():
					_enqueue(adds)
			elif boss != null and player_alive:
				var enrage: Array[ConquestEvent] = run.check_enrage(boss.hp(), boss.max_hp())
				if not enrage.is_empty():
					_handle(enrage)
	if player_alive and not boss_dead and run.phase == ConquestRun.Phase.WAVE:
		_schedule_enemy_followups(result)
	if _area.content.area.id == &"area_08":
		live = host.actor_count(Combatant.Team.ENEMY)
	_handle(run.step(player_alive, session.spawner().pending_count(), live, boss_dead))


## Authored enemy releases and deaths are observed once in the completed host step.
## Queue all local follow-ups before wave completion reads the pending count.
func _schedule_enemy_followups(result: StepResult) -> void:
	var splits := _area.content.area.roster.has(&"splitter")
	if not splits and _scripted_enemies.is_empty():
		return
	var extras: Array[WaveEntry] = []
	if splits:
		for event: SimEvent in result.events:
			if event.type != SimEvent.ACTOR_DIED:
				continue
			var source_id := session.spawner().spawn_id_of(event.actor)
			if _profile_by_spawn.get(source_id) != &"splitter":
				continue
			for offset: float in [-SPLIT_OFFSET, SPLIT_OFFSET]:
				var child := WaveEntry.create(&"", &"splitter_child", _scale_wave_by_spawn.get(source_id, 1))
				child.position = event.death_position + Vector2(offset, 0.0)
				child.due_tick = result.tick + SPLIT_DELAY_TICKS
				child.cap_grace_ticks = SPLIT_CAP_GRACE_TICKS
				child.rewardless = _rewardless_spawns.has(source_id)
				extras.append(child)
	for spawn_id: StringName in _scripted_enemies.keys():
		var script: AreaBossDriver = _scripted_enemies[spawn_id]
		if session.host().actor_state(script.boss) == null:
			script.retire_rifts(session.host(), session.spawner())
			_scripted_enemies.erase(spawn_id)
			continue
		extras.append_array(script.step(session.host(), result, player, run.wave, session.spawner().actor_for,
			session.spawner().pending_ids(), _reserve_extra_id, session.spawner()))
	for entry: WaveEntry in extras:
		if entry.spawn_id == &"":
			entry.spawn_id = _reserve_extra_id()
	if not extras.is_empty():
		_enqueue(extras, false)


func _reserve_extra_id() -> StringName:
	var id := StringName("w%dc%dextra%d" % [run.wave, run.cycle, _next_extra_spawn])
	_next_extra_spawn += 1
	return id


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
				var adds := WaveSchedule.build_enrage_adds(run.wave)
				if run.repeating_chapters:
					for entry: WaveEntry in adds:
						entry.spawn_id = _reserve_extra_id()
				_enqueue(adds)
			ConquestEvent.WAVE_STARTED:
				last_enrage_message = false
				_prune_delivered_for_wave(event.identity)
				conquest_event.emit(event)
				_start_wave()
				continue
		conquest_event.emit(event)


## D01: boss wave completion removes remaining adds/enemies without rewards (no death events).
func _clear_remaining_enemies() -> void:
	boss_driver.clear_exposure_bonus()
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
	_rewardless_spawns.clear()
	_scripted_enemies.clear()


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
	var amount: int = state.max_hp() * _area.content.heal_pct() / 100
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
	boss_driver.reset()
	_next_extra_spawn = 0
	if run.repeating_chapters:
		boss_driver.reset()
		boss_driver.spawn_cycle = run.cycle
	var entries: Array[WaveEntry] = _area.content.entries(run, rng)
	var reserve := 2 if _area.content.area.id == &"area_08" and run.wave == 10 else 0
	session.spawner().set_reserved_capacity(reserve)
	_boss_id = &""
	if run.is_boss_wave():
		_boss_id = entries[0].spawn_id
		_boss_ref = ActorRef.none()
	if not schedule_override.is_empty():
		entries = schedule_override.duplicate()
	session.spawner().reset_cadence(session.host().tick())
	_enqueue(entries)


func _enqueue(entries: Array[WaveEntry], place_now: bool = true) -> void:
	var requests: Array[SpawnRequest] = []
	for entry: WaveEntry in entries:
		var request: SpawnRequest = session.make_request(entry.spawn_id, entry.profile_id)
		request.area_id = _area.content.area.id
		request.edge = entry.edge
		request.t = entry.t
		request.bypass_cap = entry.bypass_cap
		request.uses_reserved_capacity = entry.uses_reserved_capacity
		request.position = entry.position
		request.due_tick = entry.due_tick
		request.cap_grace_ticks = entry.cap_grace_ticks
		request.rewardless = entry.rewardless
		if entry.rewardless:
			_rewardless_spawns[entry.spawn_id] = true
		if entry.scale_wave > 1 and not run.repeating_chapters:
			_scale_wave_by_spawn[entry.spawn_id] = entry.scale_wave
		_profile_by_spawn[entry.spawn_id] = entry.profile_id
		_wave_spawn_ids.append(entry.spawn_id)
		requests.append(request)
	var results: Array[SpawnResult] = (session.enqueue_spawns(requests) if place_now
		else session.spawner().enqueue_list(requests))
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
	var script := AreaBossContent.encounter_record(_profile_by_spawn.get(result.spawn_id, &""))
	if not script.is_empty() and (not _rewardless_spawns.has(result.spawn_id) or script.has("support_pulse")
			or (script.get("allow_rewardless_actions", false) and _rewardless_script_safe(script))):
		var driver := AreaBossDriver.new()
		driver.start(script, result.actor, session.host().tick())
		_scripted_enemies[result.spawn_id] = driver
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


## A boss may create genuine combatants with scripted attacks, but never
## a new summon chain. Only explicitly whitelisted summon-free records enter.
static func _rewardless_script_safe(record: Dictionary) -> bool:
	for action: Dictionary in record.get("actions", {}).values():
		if action.has("summon"):
			return false
	for phase: Dictionary in record.get("phases", []):
		if phase.has("adds"):
			return false
	return true


func _queue_typed_enemy_phase(actor: ActorRef, definition_id: StringName, wave: int, enraged: bool) -> void:
	var state := session.host().actor_state(actor)
	if state == null:
		return
	var diag := ValidationResult.new()
	var rows: Array[TypedStatContribution] = _area.content.phase_rows(definition_id, wave, enraged, diag)
	if not diag.is_valid():
		report_error.call("ConquestDirector: invalid typed enemy phase: %s" % diag.summary())
		return
	var cadence: int = FixtureCombatTables.enraged_attack_interval_ticks(definition_id) if enraged else 0
	var code := session.host().queue_stat_change_v101(actor, state.level(), rows, cadence)
	if code != &"":
		report_error.call("ConquestDirector: typed enemy phase rejected: %s" % code)
