extends GutTest
## DEMO1: drives FirstCombatRun (the scene's logic object) headlessly. Includes the real
## F06-T05 Warrior-vs-Mage comparison through the same feeder.

const TICKS: int = 1200
const TOL: float = 30.0  # asserted equal to MageClassContent.fixture().center_tolerance below

var _run: FirstCombatRun


func after_each() -> void:
	if _run != null:
		_run.stop()
		_run.session.dispose()
		_run = null


func _play(class_id: StringName, ticks: int) -> FirstCombatRun:
	_run = FirstCombatRun.new()
	assert_true(_run.begin(class_id))
	for _i: int in ticks:
		if _run.dead:
			break
		_run.step()
	return _run


func test_warrior_leaves_center_and_chains_kills() -> void:
	var run: FirstCombatRun = _play(&"warrior", TICKS)
	assert_gt(run.max_player_distance, TOL)
	assert_gt(run.kills, 2)


func test_mage_stays_in_tolerance_and_attacks() -> void:
	var run: FirstCombatRun = _play(&"mage", TICKS)
	assert_lte(run.max_player_distance, TOL + CombatConstants.EPS)
	assert_gt(run.player_hits, 0)


func test_comparison_mage_hits_from_farther_than_warrior() -> void:
	var warrior: FirstCombatRun = _play(&"warrior", TICKS)
	var w_max: float = warrior.max_player_distance
	var w_mean: float = warrior.mean_hit_distance()
	warrior.stop()
	warrior.session.dispose()
	var mage: FirstCombatRun = _play(&"mage", TICKS)
	assert_gt(w_max, TOL)
	assert_lte(mage.max_player_distance, TOL + CombatConstants.EPS)
	assert_gt(mage.mean_hit_distance(), w_mean)


func test_retry_after_death_gives_fresh_generation_and_full_hp() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"mage")
	for _i: int in 20000:
		if _run.dead:
			break
		_run.step()
	var old_generation: int = _run.session.generation()
	assert_true(_run.dead, "debug stream kills an idle Mage within the cap (D02: stays dead)")
	_run.begin(&"mage")
	assert_gt(_run.session.generation(), old_generation)
	assert_false(_run.dead)
	assert_eq(_run.kills, 0)
	var me: CombatantSnapshot = _run.player_snapshot()
	assert_not_null(me)
	assert_eq(me.actor.hp, me.actor.max_hp)


func test_paused_clock_yields_zero_steps() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"warrior")
	var clock: SimulationClockAdapter = _run.session.clock()
	clock.set_manual_pause(true)
	assert_eq(clock.advance_frame(1.0), 0)
	assert_eq(_run.session.snapshot().tick, 0)
	clock.set_manual_pause(false)
	assert_gt(clock.advance_frame(0.5), 0)


func _live_enemies(run: FirstCombatRun) -> int:
	var count: int = 0
	for entry: CombatantSnapshot in run.session.snapshot().actors:
		if entry.team == Combatant.Team.ENEMY:
			count += 1
	return count


func _run_until_dead(run: FirstCombatRun) -> void:
	for _i: int in 20000:
		if run.dead:
			return
		run.step()


func test_tolerance_constant_matches_content() -> void:
	assert_eq(TOL, MageClassContent.fixture().center_tolerance)


func test_no_spawning_after_player_death() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"warrior")
	_run_until_dead(_run)
	assert_true(_run.dead, "player died")
	var at_death: SpawnAccounting = _run.session.spawner().accounting()
	var accepted: int = at_death.accepted_total
	var placed: int = at_death.placed_total
	var enemies: int = _live_enemies(_run)
	assert_eq(at_death.pending, 0, "pending cancelled on death")
	for _i: int in 600:
		_run.step()
	var after: SpawnAccounting = _run.session.spawner().accounting()
	assert_eq(after.accepted_total, accepted, "feeder stopped")
	assert_eq(after.placed_total, placed, "no new placements")
	assert_eq(after.pending, 0)
	assert_lte(_live_enemies(_run), enemies)


func test_dead_overlay_line_and_zero_hp() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"mage")
	_run_until_dead(_run)
	assert_true(_run.dead)
	var text: String = _run.overlay_text(1, false)
	assert_string_contains(text, "DEAD - press R to retry / Esc to quit")
	assert_string_contains(text, "HP: 0/")


func test_retry_is_fresh_and_player_acts() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"warrior")
	var old_generation: int = _run.session.generation()
	_run_until_dead(_run)
	assert_true(_run.dead)
	var old_refs: Array[ActorRef] = []
	for entry: CombatantSnapshot in _run.session.snapshot().actors:
		old_refs.append(entry.actor.actor)
	assert_true(_run.begin(&"warrior"))
	assert_eq(_run.attempt_id, 2)
	assert_gt(_run.session.generation(), old_generation)
	for ref: ActorRef in old_refs:
		assert_null(_run.session.snapshot().find(ref), "old actor gone")
	for entry: CombatantSnapshot in _run.session.snapshot().actors:
		assert_eq(entry.actor.actor.generation, _run.session.generation())
	for _i: int in TICKS:
		if _run.dead:
			break
		_run.step()
	assert_gt(_run.max_player_distance, TOL, "retried Warrior controller acts")
	assert_gt(_run.kills, 0)


func test_switching_warrior_to_mage_uses_mage_controller() -> void:
	_run = FirstCombatRun.new()
	_run.begin(&"warrior")
	for _i: int in 100:
		_run.step()
	assert_true(_run.begin(&"mage"))
	for _i: int in TICKS:
		if _run.dead:
			break
		_run.step()
	assert_lte(_run.max_player_distance, TOL + CombatConstants.EPS)
	assert_gt(_run.player_hits, 0, "Mage attacks")
	assert_eq(_run.player_snapshot().actor.definition_id if _run.player_snapshot() != null else &"mage", &"mage")


func test_failed_overlay_line() -> void:
	_run = FirstCombatRun.new()
	_run.failed = true
	assert_string_contains(_run.overlay_text(1, false), "FAILED")
