class_name WaveFixture
extends RefCounted
## D08/D01/D04/D15-j fixture numbers for conquest waves, label fixture-v1-delegated-2026-12-13.
## TEMPORARY BALANCE as data; rules live in ConquestRun / WaveSchedule.

const FINAL_WAVE: int = 30
const FARM_WAVE: int = 20
const INTERMISSION_TICKS: int = 120
const FARM_INTERMISSION_TICKS: int = 180
const HEAL_PCT: int = 30
const BOSS_PROFILE: StringName = &"hollow_warden"
const BOSS_EDGE: int = 0
const BOSS_T: float = 0.5
const BOSS_ESCORT_COUNT: int = 6
const BOSS_ESCORT_SCALE_WAVE: int = 29
const ENRAGE_ADD_PROFILE: StringName = &"swarmer"
const ENRAGE_ADD_COUNT: int = 4


## Ordinary composition for wave w (1..29): x = grunts, y = swarmers, z = brutes (D08).
@warning_ignore("integer_division")
static func counts(wave: int) -> Vector3i:
	var grunts: int = 3 + wave / 2
	var swarmers: int = 0 if wave < 4 else (wave - 2) / 2
	var brutes: int = 0 if wave < 8 else 1 + (wave - 8) / 5
	return Vector3i(grunts, swarmers, brutes)
