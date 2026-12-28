class_name AreaRunContent
extends RefCounted
## One area's run data for the live composition: the enemy builder for CombatSession.start(),
## the composition of each wave and the area row. Pure data lookup; no run state.

var repeating_chapters := false
var area: AreaDefinition
## (profile_id, position, level) -> ActorSpawn or null; pass to CombatSession.start().
var enemy_builder: Callable
## Pass to apply_conquest_rewards(); Area 01 equals ExpFixtureData.w1_table().
var leveling_table: LevelingTable
var _catalog: AreaCatalog


## Null for an unknown or unpopulated area.
static func for_area(area_id: StringName) -> AreaRunContent:
	var catalog := AreaCatalog.shared()
	var definition: AreaDefinition = null if catalog == null else catalog.find(area_id)
	if definition == null or not definition.populated:
		return null
	var content := AreaRunContent.new()
	content._catalog = catalog
	content.area = definition
	content.leveling_table = ExpFixtureData.area_table(area_id)
	content.enemy_builder = (V101W1BattleContent.enemy_spawn if area_id == &"area_01"
		else EnemyArchetypeContent.enemy_builder(area_id))
	return content


## Area 01 keeps the stock schedule, scaling and Warden route.
func is_stock() -> bool:
	return area.id == &"area_01"


## Area 01 keeps the caller's terminal wave; later areas use their row.
func final_wave(requested: int) -> int:
	return requested if is_stock() else area.final_wave


## 0 keeps the spawner's own cap.
func enemy_cap_override() -> int:
	return 0 if is_stock() else area.enemy_cap


func heal_pct() -> int:
	return WaveFixture.HEAL_PCT if is_stock() else area.heal_pct


## Entries of the run's current wave: boss, ordinary or farm.
func entries(run: ConquestRun, rng: RandomNumberGenerator) -> Array[WaveEntry]:
	if run.is_boss_wave():
		return WaveSchedule.build_boss(run.wave, rng) if is_stock() else boss_entries(run.wave)
	if is_stock():
		return WaveSchedule.build_ordinary(area.farm_wave if run.farm else run.wave, run.cycle, rng)
	return ordinary_entries(area.farm_wave if run.farm else run.wave, run.cycle)


## Typed stat rows of a wave-scaled or enraged enemy.
func phase_rows(definition_id: StringName, wave: int, enraged: bool,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	if is_stock():
		return V101W1BattleContent.enemy_phase_rows(definition_id, wave, enraged, diag)
	return EnemyArchetypeContent.phase_rows(area.id, definition_id, wave, diag)


## Boss wave of Area 02+: the boss alone at top center; adds are scripted by its record.
func boss_entries(wave: int) -> Array[WaveEntry]:
	var entry := WaveEntry.create(StringName("w%dc0boss" % wave), area.boss_id, 0)
	entry.edge = WaveFixture.BOSS_EDGE
	entry.t = WaveFixture.BOSS_T
	return [entry]


## Ordinary or farm wave entries for Area 02+.
func ordinary_entries(wave: int, cycle: int) -> Array[WaveEntry]:
	return WaveSchedule.build_interleaved(_catalog.wave_counts(area.id, wave),
		_catalog.wave_order(area.id), wave, cycle)
