extends GutTest
## F07-T04: ConquestDirector against a real CombatSession (AC02/AC03/AC04).

var _h: ConquestHarness
var _errors: Array[String] = []


class RefusingSpawnService:
	extends SpawnService

	func _register(_host: SimulationHost, _spawn: ActorSpawn, diagnostics: ValidationResult) -> ActorRef:
		diagnostics.add(ValidationResult.CODE_NULL_VALUE, "test_double", "spawn", "Forced host refusal.")
		return null


class ObservedConquestRun:
	extends ConquestRun

	var observed_pending: int = -1
	var observed_live: int = -1
	var observed_boss_dead: bool = false

	func step(player_alive: bool, pending: int, live: int, boss_dead: bool) -> Array[ConquestEvent]:
		observed_pending = pending
		observed_live = live
		observed_boss_dead = boss_dead
		return super.step(player_alive, pending, live, boss_dead)


func before_each() -> void:
	_h = ConquestHarness.new()
	_errors = []


func after_each() -> void:
	_h.dispose()


func test_wave1_spawns_three_scaled_to_ids_and_completes_only_when_cleared() -> void:
	_h.start(1, 1, 30, 900, 100000)
	assert_eq(_h.session.spawner().accounting().accepted_total, 3)
	for tick: int in 3000:
		_h.session.step()
		if _h.count(ConquestEvent.WAVE_COMPLETED) > 0:
			break
	var acc: SpawnAccounting = _h.session.spawner().accounting()
	assert_eq([acc.placed_total, acc.pending, _h.live_enemies()], [3, 0, 0])
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 1)
	assert_true(acc.balanced())


func test_zero_live_between_deferred_spawns_does_not_complete() -> void:
	# A one-hit-kill player clears every spawn immediately: live hits 0 between 20-tick spawns.
	_h.start(1, 1, 30, 900, 100000)
	var completed_at: int = -1
	var placed_at_completion: int = -1
	for tick: int in 3000:
		_h.session.step()
		if _h.count(ConquestEvent.WAVE_COMPLETED) > 0:
			completed_at = tick
			placed_at_completion = _h.session.spawner().accounting().placed_total
			break
	assert_gt(completed_at, 40, "not before the third spawn (tick 40) resolved")
	assert_eq(placed_at_completion, 3)


func test_wave_scaling_applied_to_enemy_stats() -> void:
	_h.start(1, 10, 30, 0, 0)
	# Wave 10 grunt: hp 40*136/100 = 54; attack 8*127/100 = 10 (floor). Unhit, after phase 0.
	var checked: int = 0
	for _i: int in 400:
		_h.session.step()
		for entry: CombatantSnapshot in _h.session.snapshot().actors:
			if entry.actor.definition_id == &"grunt" and entry.actor.max_hp == 54:
				assert_eq(entry.actor.hp, 54)
				checked += 1
		if checked > 0:
			break
	assert_gt(checked, 0, "scaled grunt seen")
	var base := FixtureStatTables.profile(&"grunt").base
	var diag := ValidationResult.new()
	var scaled: StatBlock = StatCalculator.scale_for_wave(base, 10, 4, 3, diag)
	assert_eq([scaled.max_hp, scaled.attack], [54, 10])


func test_reward_metadata_survives_phase_four_actor_removal() -> void:
	_h.start(1, 10, 30, 0, 100000)
	var actor: ActorRef = _h.session.spawner().actor_for(&"w10c0s0")
	assert_false(actor.is_none())
	var metadata: Dictionary = _h.director.reward_metadata(actor)
	assert_eq(metadata["spawn_id"], &"w10c0s0")
	assert_true([&"grunt", &"swarmer", &"brute"].has(metadata["profile_id"]))
	assert_eq(metadata["scale_wave"], 10)
	assert_true(_h.session.host().remove_actor(actor))
	assert_eq(_h.director.reward_metadata(actor)["spawn_id"], &"w10c0s0")


func test_schedule_shuffle_consumes_authoritative_spawn_rng_before_placement() -> void:
	_h.start(1, 10, 30, 0, 100000)
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = hash("%d|%d|%s" % [_h.seed_value, 1, "spawn"])
	WaveSchedule.build_ordinary(10, 0, expected_rng)
	var edge: int = expected_rng.randi_range(0, ArenaDefinition.EDGE_COUNT - 1)
	var t: float = expected_rng.randf()
	assert_eq(_h.placed_positions[&"w10c0s0"], _h.session.arena().edge_position(edge, t))


func _bad_entry(id: StringName) -> WaveEntry:
	return WaveEntry.create(id, &"no_such_profile", 0)


func test_rejected_ordinary_spawn_fails_run_never_completes() -> void:
	_h.director.report_error = func(m: String) -> void: _errors.append(m)
	_h.director.schedule_override = [_bad_entry(&"w1c0s0")]
	_h.start(1, 1, 30, 900, 100000)
	assert_true(_h.director.is_failed())
	for _i: int in 200:
		_h.session.step()
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 0)
	assert_eq(_h.count(ConquestEvent.RUN_FAILED), 1)
	assert_eq(_h.events[_h.events.size() - 1].reason, &"spawn_failed")
	assert_eq(_errors.size(), 1)
	assert_string_contains(_errors[0], "w1c0s0")


func test_rejected_boss_spawn_fails_run_no_permanent_wait() -> void:
	var boss: WaveEntry = _bad_entry(&"w30c0boss")
	_h.director.report_error = func(m: String) -> void: _errors.append(m)
	_h.director.schedule_override = [boss]
	_h.start(1, 30, 30, 900, 100000)
	assert_true(_h.director.is_failed())
	for _i: int in 200:
		_h.session.step()
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 0)
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 0)
	assert_eq(_h.events[_h.events.size() - 1].reason, &"spawn_failed")
	assert_eq(_errors.size(), 1)
	assert_string_contains(_errors[0], "w30c0boss")


func test_failed_enrage_add_cancellation_skips_later_bypass_requests_in_same_pass() -> void:
	var host := SimulationHost.new()
	assert_true(host.start(1, ValidationResult.new()))
	var spawner: SpawnService = RefusingSpawnService.new()
	spawner.begin(1, 1, 11)
	spawner.enable_bounded_scopes()
	assert_true(spawner.begin_scope(SpawnService.scope_rank_for_wave(30, 0)))
	var cancel_on_failure := func(_result: SpawnResult) -> void: spawner.cancel_all_pending()
	assert_eq(spawner.failed.connect(cancel_on_failure, CONNECT_ONE_SHOT), OK)
	for index: int in 4:
		var request := SpawnRequest.create(1, StringName("w30c0add%d" % index), &"grunt")
		request.bypass_cap = true
		assert_eq(spawner.enqueue(request).outcome, SpawnResult.Outcome.ACCEPTED)
	var outcomes: Array[SpawnResult] = spawner.process(host)
	assert_eq(outcomes.size(), 1, "later copied requests were cancelled by the failure callback")
	assert_eq(outcomes[0].reason, SpawnResult.REASON_HOST_REJECTED)
	assert_eq(spawner.pending_count(), 0)
	assert_eq(spawner.accounting().cancelled_total, 3)
	assert_eq(host.snapshot().actors.size(), 0)
	assert_false(spawner.failed.is_connected(cancel_on_failure), "one-shot callback must auto-disconnect after failure")
	if spawner.failed.is_connected(cancel_on_failure):
		spawner.failed.disconnect(cancel_on_failure)
	host.stop()


func test_player_death_fails_clears_pending_and_stops_spawning() -> void:
	_h.start(1, 30, 30, 0, 0)
	var ticks: int = _h.step_until(6000, ConquestEvent.RUN_FAILED)
	assert_gt(ticks, 0, "plain warrior loses to the boss")
	assert_eq(_h.session.spawner().pending_count(), 0)
	assert_true(_h.director.is_failed())
	var placed: int = _h.session.spawner().accounting().placed_total
	for _i: int in 300:
		_h.session.step()
	assert_eq(_h.session.spawner().accounting().placed_total, placed)
	assert_eq(_h.count(ConquestEvent.RUN_FAILED), 1)
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 0)
	assert_eq(_h.director.hud_text(), "FAILED - R retry")


func test_failure_removes_all_live_enemies_without_death_events() -> void:
	_h.start(1, 1, 30, 0, 100000)
	assert_gt(_h.live_enemies(), 0)
	var run_failed_before: int = _h.count(ConquestEvent.RUN_FAILED)
	_h.director._handle(_h.director.run.fail(&"test_failure"))
	assert_eq(_h.live_enemies(), 0)
	assert_eq(_h.session.spawner().pending_count(), 0)
	assert_eq(_h.session.spawner().accounting().live, 0)
	assert_eq(_h.count(ConquestEvent.RUN_FAILED), run_failed_before + 1)
	assert_eq(_h.session.step().events.size(), 0, "cleanup emits no actor death/reward event")


func test_retry_restarts_same_wave_with_new_attempt_and_ignores_stale_events() -> void:
	_h.start(1, 30, 30, 0, 0)
	_h.step_until(6000, ConquestEvent.RUN_FAILED)
	_h.events.clear()
	_h.start(2, 30, 30, 0, 0, true)
	assert_eq(_h.director.run.attempt_id, 2)
	assert_eq(_h.director.run.wave, 30)
	assert_eq(_h.types(), [ConquestEvent.WAVE_STARTED])
	assert_eq(_h.events[0].attempt_id, 2)
	assert_eq(_h.events[0].event_id, 1)
	assert_eq(_h.live_enemies(), 1, "boss only (tick 0), schedule fresh")
	assert_false(_h.director.retry(_h.player), "not failed anymore: no second retry")


func test_boss_wave_pinned_enrage_once_with_four_adds_and_single_conquest() -> void:
	# 996 damage per hit: boss 3000 -> 2004 -> 1008 (enrage) -> dead on the third hit.
	var enrage_observation := {"speed": -1.0, "interval": -1}
	_h.director.conquest_event.connect(func(event: ConquestEvent) -> void:
		if event.type == ConquestEvent.BOSS_ENRAGED:
			var snapshot: CombatantSnapshot = _h.session.snapshot().find(_h.director._boss_ref)
			enrage_observation["speed"] = snapshot.actor.move_speed_units_per_second
			enrage_observation["interval"] = snapshot.attack_interval_ticks
	)
	_h.start(1, 30, 30, 982, 1000000)
	var ticks: int = _h.step_until(6000, ConquestEvent.CONQUEST_COMPLETED)
	assert_gt(ticks, 0)
	assert_eq(_h.placed_positions[&"w30c0boss"], Vector2(0.0, -330.0))
	assert_eq(_h.count(ConquestEvent.BOSS_ENRAGED), 1)
	assert_eq(enrage_observation["speed"], 70.0)
	assert_eq(enrage_observation["interval"], 50)
	for index: int in 4:
		assert_true(_h.placed_positions.has(StringName("w30c0add%d" % index)), "add%d" % index)
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 1)
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 1)
	assert_eq(_h.live_enemies(), 0, "adds/escort removed without rewards")
	assert_eq(_h.session.spawner().pending_count(), 0)
	var order: Array[StringName] = _h.types()
	assert_lt(order.find(ConquestEvent.BOSS_ENRAGED), order.find(ConquestEvent.WAVE_COMPLETED))
	assert_lt(order.find(ConquestEvent.WAVE_COMPLETED), order.find(ConquestEvent.CONQUEST_COMPLETED))
	for _i: int in 500:
		_h.session.step()
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 1, "one terminal identity")
	assert_eq(_h.director.run.completed_event().identity, &"conquest_completed|a1|w30")


func test_enrage_callback_keeps_prepublication_actor_facts_and_samples_pending_afterward() -> void:
	var run := ObservedConquestRun.new()
	_h.director.run = run
	_h.start(1, 30, 30, 0, 100000)
	var host: SimulationHost = _h.session.host()
	var boss: ActorRef = _h.session.spawner().actor_for(&"w30c0boss")
	var boss_state: ActorCombatState = host.actor_state(boss)
	assert_not_null(boss_state)
	if boss_state == null:
		return
	var enrage_attack: int = boss_state.max_hp() / 2 + boss_state.final_stats().physical_def
	assert_true(boss_state.apply_damage(
		DamageRequest.create(_h.player, boss, enrage_attack)
	).accepted)
	assert_eq(boss_state.hp(), boss_state.max_hp() / 2)
	var spawner: SpawnService = _h.session.spawner()
	assert_gt(spawner.pending_count(), 0)
	var placed_before: int = spawner.accounting().placed_total
	var removed: Array[bool] = []
	var extra_placements: Array[int] = []
	var remove_on_enrage := func(event: ConquestEvent) -> void:
		if event.type == ConquestEvent.BOSS_ENRAGED:
			extra_placements.append(spawner.accounting().placed_total - placed_before)
			removed.append(host.remove_actor(boss))
			spawner.cancel_all_pending()
	assert_eq(_h.director.conquest_event.connect(remove_on_enrage, CONNECT_ONE_SHOT), OK)

	_h.session.step()
	assert_eq(removed, [true], "enrage listeners run before the wave step")
	assert_eq(extra_placements, [WaveFixture.ENRAGE_ADD_COUNT], "bypass adds place before publishing enrage")
	assert_eq(run.observed_live, 1, "the pre-enrage boss was part of the observed enemy count")
	assert_false(run.observed_boss_dead)
	assert_eq(run.observed_pending, 0, "pending escorts were cancelled by the enrage listener")
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 0)

	_h.session.step()
	assert_true(run.observed_boss_dead)
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 1)


func test_scoped_actor_reads_preserve_snapshot_values_and_generation_scope() -> void:
	_h.start(1, 1, 30, 0, 0)
	var host: SimulationHost = _h.session.host()
	var enemy: ActorRef = _h.session.spawner().actor_for(&"w1c0s0")
	var scoped: CombatantSnapshot = host.actor_snapshot(enemy)
	assert_not_null(scoped)
	if scoped == null:
		return
	assert_true(scoped.actor.equals(_h.session.snapshot().find(enemy).actor))
	assert_eq(host.actor_count(Combatant.Team.PLAYER), 1)
	assert_eq(host.actor_count(Combatant.Team.ENEMY), _h.live_enemies())
	assert_null(host.actor_snapshot(ActorRef.create(enemy.generation + 1, enemy.actor_id)))
	scoped.actor.hp = 0
	assert_gt(host.actor_state(enemy).hp(), 0)
	assert_true(host.remove_actor(enemy))
	assert_null(host.actor_snapshot(enemy))
	assert_eq(host.actor_count(Combatant.Team.ENEMY), 0)


func test_failed_wave_applies_d01_heal_before_intermission() -> void:
	_h.start(1, 1, 30, 900, 100000)
	var player: Combatant = _h.session.host()._find(_h.player)
	var damage: DamageResult = player.state.apply_damage(DamageRequest.create(_h.player, _h.player, 100))
	assert_true(damage.accepted)
	var wounded_hp: int = player.state.hp()
	var expected: int = mini(player.state.max_hp(), wounded_hp + player.state.max_hp() * WaveFixture.HEAL_PCT / 100)
	for _i: int in 3000:
		_h.session.step()
		if _h.count(ConquestEvent.WAVE_COMPLETED) > 0:
			break
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 1)
	assert_eq(player.state.hp(), expected)


func test_phase5_regeneration_api_fires_on_upcoming_sixtieth_wave_tick() -> void:
	_h.start(1, 5, 30, 0, 100000)
	var player: ActorCombatState = _h.session.host()._find(_h.player).state
	player.apply_damage(DamageRequest.create(_h.player, _h.player, 50))
	_h.director.run.wave_tick = 58
	assert_eq(_h.director.regenerate_player_if_due(4), 0)
	_h.director.run.wave_tick = 59
	assert_eq(_h.director.regenerate_player_if_due(4), 4)


func test_farm_cycles_retire_scope_history_and_reject_old_replay() -> void:
	# Final wave 1 makes this a short state-machine fixture; later farm cycles stay canonical wave 20.
	_h.start(1, 1, 1, 900, 1000000)
	var completed_waves: int = 0
	var previous_completed: int = 0
	var max_spawn_history: int = 0
	var max_director_history: int = 0
	for _tick: int in 10000:
		_h.session.step()
		var spawn_sizes: Dictionary = _h.session.spawner().scope_bookkeeping_sizes()
		var director_sizes: Dictionary = _h.director.bookkeeping_sizes()
		max_spawn_history = maxi(max_spawn_history, int(spawn_sizes["seen_ids"]))
		max_director_history = maxi(max_director_history, int(director_sizes["profile_by_spawn"]))
		completed_waves = _h.count(ConquestEvent.WAVE_COMPLETED)
		if completed_waves > previous_completed:
			previous_completed = completed_waves
			assert_eq(spawn_sizes["active_scope_rank"], -1, "completed scope retired after rewards and cleanup")
			assert_eq(spawn_sizes["seen_ids"], 0)
			assert_eq(spawn_sizes["spawn_to_actor"], 0)
			assert_eq(director_sizes["profile_by_spawn"], 0)
			assert_eq(director_sizes["scale_wave_by_spawn"], 0)
			assert_eq(director_sizes["wave_spawn_ids"], 0)
		if _h.director.run.farm and _h.director.run.cycle >= 4 and _h.director.run.phase == ConquestRun.Phase.WAVE:
			break
	assert_true(_h.director.run.farm)
	assert_gte(completed_waves, 4, "boss completion and three farm waves exercised")
	assert_lt(max_spawn_history, 30, "only the active wave IDs remain in SpawnService")
	assert_lt(max_director_history, 30, "only the active wave metadata remains in director")
	var old_request: SpawnRequest = _h.session.make_request(&"w1c0boss", &"hollow_warden")
	var pending_before: int = _h.session.spawner().pending_count()
	var replay: SpawnResult = _h.session.spawner().enqueue(old_request)
	assert_eq(replay.outcome, SpawnResult.Outcome.REJECTED)
	assert_eq(replay.reason, SpawnService.REASON_RETIRED_SCOPE)
	assert_eq(_h.session.spawner().pending_count(), pending_before, "late replay cannot become a fresh spawn")
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 1, "one logical conquest event across farm")


func test_intermission_gap_between_wave_completed_and_next_wave_started() -> void:
	_h.start(1, 1, 30, 900, 100000)
	var completed_tick: int = -1
	for _i: int in 3000:
		var result: StepResult = _h.session.step()
		if completed_tick < 0 and _h.count(ConquestEvent.WAVE_COMPLETED) > 0:
			completed_tick = result.tick
		if _h.count(ConquestEvent.WAVE_STARTED) > 1:
			assert_eq(result.tick - completed_tick, 120)
			assert_eq(_h.director.run.wave, 2)
			return
	fail_test("wave 2 never started")


func test_stale_generation_result_is_ignored() -> void:
	_h.start(1, 1, 30, 900, 100000)
	var stale := StepResult.new()
	stale.generation = _h.session.generation() - 1
	var before: int = _h.events.size()
	_h.director._on_pre_spawn(stale)
	assert_eq(_h.events.size(), before)


func test_terminal_failure_after_wave_completion_does_not_retire_scope_twice() -> void:
	_h.director.report_error = func(message: String) -> void: _errors.append(message)
	_h.start(1, 1, 30, 900, 100000)
	assert_gt(_h.step_until(3000, ConquestEvent.WAVE_COMPLETED), 0)
	assert_eq(_h.director.run.phase, ConquestRun.Phase.INTERMISSION)
	var spawner: SpawnService = _h.session.spawner()
	var rank: int = SpawnService.scope_rank_for_wave(1, 0)
	assert_true(spawner.is_last_retired_scope(rank))
	assert_false(spawner.retire_scope(rank, _h.session.host()), "strict service API still rejects repeated retirement")
	_h.session.host().actor_state(_h.player)._hp = 0
	_h.session.step()
	assert_true(_h.director.is_failed())
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 1)
	assert_eq(_h.count(ConquestEvent.RUN_FAILED), 1)
	assert_true(spawner.is_last_retired_scope(rank))
	assert_eq(spawner.pending_count(), 0)
	assert_true(_errors.is_empty(), "director recognizes an already closed scope without hiding real scope mismatches")
