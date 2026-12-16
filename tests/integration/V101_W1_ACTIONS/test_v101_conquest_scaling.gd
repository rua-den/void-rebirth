extends GutTest
## The same ConquestDirector and scheduled SpawnService run typed and stock attempts.


func _session(typed: bool = true) -> CombatSession:
	var arena := ArenaDefinition.fixture()
	arena.half_extents = Vector2(100.0, 30.0)
	var session := CombatSession.new(arena)
	var diag := ValidationResult.new()
	var enemy_builder: Callable = V101W1BattleContent.enemy_spawn if typed else Callable()
	assert_true(session.start(17, 123, diag, &"char_1", enemy_builder), diag.summary())
	return session


func _player(session: CombatSession, typed: bool = true) -> ActorRef:
	var diag := ValidationResult.new()
	var rows: Array[TypedStatContribution] = []
	var spawn := V101W1BattleContent.player_spawn(&"char_1", &"sword", 1, Vector2.ZERO, rows) if typed else (
		ActorSpawn.from_fixture(&"warrior", Combatant.Team.PLAYER, Vector2.ZERO))
	spawn.character_id = &"char_1"
	var actor := session.register_player(spawn, null, diag)
	assert_false(actor.is_none(), diag.summary())
	return actor


func _normal_start(result: StepResult, actor: ActorRef) -> SimEvent:
	for event: SimEvent in result.events:
		if event.type == SimEvent.ACTION_STARTED and event.actor.equals(actor):
			return event
	return null


func test_real_director_scales_typed_and_legacy_wave_three_grunt_before_combat() -> void:
	for typed: bool in [true, false]:
		var session := _session(typed)
		var hero := _player(session, typed)
		var director := ConquestDirector.new(session)
		director.begin(hero, 123, 3, WaveFixture.FINAL_WAVE)
		var grunt := session.spawner().actor_for(&"w3c0s0")
		assert_false(grunt.is_none())
		if grunt.is_none():
			director.detach()
			session.dispose()
			continue
		var state := session.host().actor_state(grunt)
		assert_eq(state.uses_typed_stats(), typed)
		assert_eq(state.hp(), 40, "Spawn holds authored base HP before phase 0.")
		session.step()
		assert_eq(state.max_hp(), 43)
		assert_eq(state.hp(), 43)
		assert_eq(state.final_stats().physical_atk, 8)
		director.detach()
		session.dispose()


func test_real_warden_enrage_preserves_existing_action_and_changes_future_normal() -> void:
	var session := _session()
	var hero := _player(session)
	var director := ConquestDirector.new(session)
	director.begin(hero, 123, WaveFixture.FINAL_WAVE, WaveFixture.FINAL_WAVE)
	var boss := session.spawner().actor_for(&"w30c0boss")
	assert_false(boss.is_none())
	if boss.is_none():
		director.detach()
		session.dispose()
		return
	var state := session.host().actor_state(boss)
	assert_eq(state.max_hp(), 2100, "Warden is unscaled in the stock schedule.")
	var first := _normal_start(session.step(), boss)
	assert_not_null(first)
	if first != null:
		assert_eq(first.tick, 0)
		assert_eq(first.end_tick, 70)
	# Seed only the enrage threshold through the real typed HP authority; the
	# director signals, phase change, spawn adds and subsequent actions are real.
	var hit := state.apply_damage(DamageRequest.create_v101(hero, boss,
		StatBlock.create(220, 1500, 0), DamageRequest.PHYSICAL, StatRegistry.BPS))
	assert_true(hit.accepted)
	assert_eq(state.hp(), 604)
	session.step()
	assert_true(director.run.enraged)
	assert_eq(state.final_stats().move_speed, 50.0, "Enrage applies at the next phase 0.")
	session.step()
	assert_eq(state.final_stats().move_speed, 70.0)
	assert_eq(state.max_hp(), 2100)
	assert_eq(state.hp(), 604, "No heal, second owner or rescale at enrage.")
	var add := session.spawner().actor_for(&"w30c0add0")
	assert_false(add.is_none())
	if not add.is_none():
		assert_eq(session.host().actor_state(add).max_hp(), 20, "Enrage adds also stay unscaled.")
	var next: SimEvent
	for i: int in 80:
		next = _normal_start(session.step(), boss)
		if next != null:
			break
	assert_not_null(next)
	if next != null:
		assert_eq(next.tick, 70, "Existing cooldown and recovery did not change.")
		assert_eq(next.end_tick, 120, "New normal uses stock enraged 50-tick cadence.")
	if first != null:
		assert_eq(first.end_tick, 70, "Previously emitted action data remained detached.")
	director.detach()
	session.dispose()


func test_invalid_typed_phase_change_cannot_partially_replace_enemy_cadence_or_stats() -> void:
	var session := _session()
	var hero := _player(session)
	assert_false(hero.is_none())
	var request := session.make_request(&"w1c0s0", &"grunt")
	request.edge = ArenaDefinition.EDGE_TOP
	request.t = 0.5
	session.enqueue_spawns([request])
	var grunt := session.spawner().actor_for(request.spawn_id)
	assert_false(grunt.is_none())
	if grunt.is_none():
		session.dispose()
		return
	var host := session.host()
	var speed: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"fixture_speed", StatRegistry.MOVE_SPEED, StatRegistry.FLAT, 20)]
	assert_eq(host.queue_stat_change_v101(grunt, 1, speed, ActionTiming.MAX_BASE_TICKS + 1),
		IntentRejection.INVALID_PAYLOAD)
	var invalid: Array[TypedStatContribution] = [TypedStatContribution.create(
		&"bad_speed", StatRegistry.MOVE_SPEED, StatRegistry.PERCENT_BPS, 100)]
	assert_eq(host.queue_stat_change_v101(grunt, 1, invalid, 20), &"")
	var rejected := false
	for rejection: IntentRejection in session.step().rejections:
		if rejection.actor.equals(grunt) and rejection.code == IntentRejection.INVALID_PAYLOAD:
			rejected = true
	assert_true(rejected)
	assert_eq(host.actor_state(grunt).final_stats().move_speed, 60.0)
	assert_eq(host.actor_state(grunt).hp(), 40)
	var first: SimEvent
	for i: int in 15:
		first = _normal_start(session.step(), grunt)
		if first != null:
			break
	assert_not_null(first)
	if first != null:
		assert_eq(first.end_tick - first.tick, 60, "Rejected stat update did not change cadence.")
	session.dispose()
