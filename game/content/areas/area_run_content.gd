class_name AreaRunContent
extends RefCounted
## One area's run data for the live composition: the enemy builder for CombatSession.start(),
## the composition of each wave and the area row. Pure data lookup; no run state.

var area: AreaDefinition
## (profile_id, position, level) -> ActorSpawn or null; pass to CombatSession.start().
var enemy_builder: Callable
## Pass to apply_conquest_rewards(); Area 01 equals ExpFixtureData.w1_table().
var leveling_table: LevelingTable
var _catalog: AreaCatalog


## Null for an unknown or unpopulated area.
static func for_area(area_id: StringName) -> AreaRunContent:
	var catalog := AreaCatalog.production()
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
