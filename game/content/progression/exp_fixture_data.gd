class_name ExpFixtureData
extends RefCounted
## D10/D08 fixture data, label fixture-v1-delegated-2026-12-13. TEMPORARY BALANCE: numbers live
## here as data; the leveling rules read them through LevelingTable and embed none.

const FIXTURE_LABEL: StringName = &"fixture-v1-delegated-2026-12-13"

const MAX_LEVEL: int = 30
## V101-D49: Rank I shares the curve and awards of a table; only the level cap differs.
const RANK_1_MAX_LEVEL: int = 80
const _RANK_MAX_LEVELS: Dictionary = {&"base": MAX_LEVEL, &"rank_1": RANK_1_MAX_LEVEL}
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


## Detached copy of `table` with the level cap of `rank_id` (V101-D49). The label stays, so the
## area-label check of the reward producer still holds. Null for no table or an unknown rank.
static func for_rank(table: LevelingTable, rank_id: StringName) -> LevelingTable:
	if table == null or not _RANK_MAX_LEVELS.has(rank_id):
		return null
	return LevelingTable.create(
		table.label,
		_RANK_MAX_LEVELS[rank_id],
		table.threshold_constant,
		table.threshold_linear,
		table.threshold_quadratic,
		table.exp_scale_pct_per_wave,
		table.base_exp,
		table.boss_exp
	)


const AREA_BOSS_XP_X100: int = 4000  # EXT-49: boss XP = 40 x area XP multiplier


## Label of an Area 02+ kill-award table; the reward producer refuses a mismatched table.
static func area_label(area_id: StringName) -> StringName:
	return StringName("fixture-v101-w1-points-x100/" + String(area_id))


## Kill awards of one area on the shared x100 curve: archetype XP x area multiplier,
## rounded half up once. Area 01 is exactly w1_table(). Null for an unpopulated area.
@warning_ignore("integer_division")
static func area_table(area_id: StringName) -> LevelingTable:
	if area_id == &"area_01":
		return w1_table()
	var area := AreaCatalog.shared().find(area_id)
	if area == null or not area.populated:
		return null
	var identities := area.roster.duplicate()
	if area.roster.has(&"splitter"):
		identities.append(&"splitter_child")
	if area.miniboss_id != &"":
		identities.append(area.miniboss_id)
	var base_awards: Dictionary = {}
	for archetype_id: StringName in identities:
		var xp: int = EnemyArchetypeContent.base_row(archetype_id)["xp_x100"]
		base_awards[archetype_id] = (xp * area.xp_mult_bps + StatRegistry.BPS / 2) / StatRegistry.BPS
	var table := w1_table()
	table.label = area_label(area_id)
	table.base_exp = base_awards
	table.boss_exp = {area.boss_id: (AREA_BOSS_XP_X100 * area.xp_mult_bps + StatRegistry.BPS / 2)
		/ StatRegistry.BPS}
	return table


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
