class_name ExpFixtureData
extends RefCounted
## D10/D08 fixture data, label fixture-v1-delegated-2026-12-13. TEMPORARY BALANCE: numbers live
## here as data; the leveling rules read them through LevelingTable and embed none.

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"

const MAX_LEVEL: int = 30
## exp_to_next(L) = 15 + 8*L + 1*L*L (D10).
const THRESHOLD_CONSTANT: int = 15
const THRESHOLD_LINEAR: int = 8
const THRESHOLD_QUADRATIC: int = 1
## exp_scale_pct = 100 + 4*(wave-1) (D10).
const EXP_SCALE_PCT_PER_WAVE: int = 4
const W1_MASTERY_RATIO_BPS: int = 1000

# D08 enemy base EXP (scaled per wave) and boss EXP (fixed, never scaled).
const _BASE_EXP: Dictionary = {&"grunt": 6, &"swarmer": 3, &"brute": 20}
const _BOSS_EXP: Dictionary = {&"hollow_warden": 500}


static func table() -> LevelingTable:
	return LevelingTable.create(
		FIXTURE_LABEL,
		MAX_LEVEL,
		THRESHOLD_CONSTANT,
		THRESHOLD_LINEAR,
		THRESHOLD_QUADRATIC,
		EXP_SCALE_PCT_PER_WAVE,
		_BASE_EXP,
		_BOSS_EXP
	)


## Owner-confirmed W1 test tuning only. Same shared curve/cap; no per-wave
## multiplier and no changes to V1's independently authored fixture.
static func w1_table() -> LevelingTable:
	var units := ProgressionRecord.POINTS_X100_SCALE
	return LevelingTable.create(
		&"fixture-v101-w1-points-x100",
		MAX_LEVEL,
		THRESHOLD_CONSTANT * units,
		THRESHOLD_LINEAR * units,
		THRESHOLD_QUADRATIC * units,
		0,
		{&"grunt": 100, &"swarmer": 100, &"brute": 150},
		{&"hollow_warden": 400}
	)
