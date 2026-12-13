extends GutTest
## DEMO1: drives FirstCombatRun (the scene's logic object) headlessly. Includes the real
## F06-T05 Warrior-vs-Mage comparison through the same feeder.

const TICKS: int = 1200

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
	assert_gt(run.max_player_distance, 30.0)
	assert_gt(run.kills, 2)


func test_mage_stays_in_tolerance_and_attacks() -> void:
	var run: FirstCombatRun = _play(&"mage", TICKS)
	assert_lte(run.max_player_distance, 30.0 + CombatConstants.EPS)
	assert_gt(run.player_hits, 0)


func test_comparison_mage_hits_from_farther_than_warrior() -> void:
	var warrior: FirstCombatRun = _play(&"warrior", TICKS)
	var w_max: float = warrior.max_player_distance
	var w_mean: float = warrior.mean_hit_distance()
	warrior.stop()
	warrior.session.dispose()
	var mage: FirstCombatRun = _play(&"mage", TICKS)
	assert_gt(w_max, 30.0)
	assert_lte(mage.max_player_distance, 30.0 + CombatConstants.EPS)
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
