extends GutTest
## F07-AC01: the canonical 30-wave conquest (boss at wave 30) with a strong debug player. The
## player strength is test scaffolding; the wave data/rules are the canonical fixtures.
## Not balance evidence. The short conquest_wave_count run below is labelled NON-ACCEPTANCE.

var _h: ConquestHarness


func before_each() -> void:
	_h = ConquestHarness.new()


func after_each() -> void:
	_h.dispose()


func test_canonical_30_waves_with_boss_then_farm_cycle_1() -> void:
	_h.start(1, 1, WaveFixture.FINAL_WAVE, 982, 10000000)
	var ticks: int = _h.step_until(60000, ConquestEvent.CONQUEST_COMPLETED)
	assert_gt(ticks, 0, "conquest completed within 60000 ticks")
	var started: Array[int] = []
	for event: ConquestEvent in _h.events:
		if event.type == ConquestEvent.WAVE_STARTED:
			started.append(event.wave)
	var expected: Array[int] = []
	for wave: int in range(1, 31):
		expected.append(wave)
	assert_eq(started, expected, "exactly waves 1..30 in order")
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 30)
	assert_eq(_h.count(ConquestEvent.CONQUEST_COMPLETED), 1)
	assert_eq(_h.count(ConquestEvent.RUN_FAILED), 0)
	assert_true(_h.placed_positions.has(&"w30c0boss"))
	assert_eq(_h.placed_positions[&"w30c0boss"], Vector2(0.0, -330.0))
	assert_true(_h.placed_positions.has(&"w29c0s34"), "wave 29 has 35 enemies")
	assert_false(_h.placed_positions.has(&"w29c0s35"))
	assert_eq(_h.director.hud_text().contains("CONQUERED"), true)
	# D04: 180 ticks later the farm cycle 1 (wave-20 composition) starts.
	for _i: int in 200:
		_h.session.step()
	assert_true(_h.director.run.farm)
	assert_eq([_h.director.run.wave, _h.director.run.cycle], [20, 1])
	assert_true(_h.placed_positions.has(&"w20c1s0"))


func test_short_run_conquest_wave_count_3_is_non_acceptance() -> void:
	_h.start(1, 1, 3, 982, 1000000)
	var ticks: int = _h.step_until(20000, ConquestEvent.CONQUEST_COMPLETED)
	assert_gt(ticks, 0)
	assert_eq(_h.count(ConquestEvent.WAVE_COMPLETED), 3)
	assert_true(_h.placed_positions.has(&"w3c0boss"))
