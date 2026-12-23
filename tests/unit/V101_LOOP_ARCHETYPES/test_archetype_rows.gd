extends GutTest
## P1-WP04 row oracles: WORLD_AND_LOOT 1.3 computed wave-1 rows.

# area, archetype, HP, PATK, MATK, PDEF, MDEF
const ORACLES: Array = [
	[&"area_02", &"grunt", 88, 14, 0, 2, 2], [&"area_02", &"swarmer", 44, 9, 0, 2, 2],
	[&"area_02", &"brute", 308, 36, 0, 4, 2], [&"area_02", &"spitter", 66, 0, 16, 2, 3],
	[&"area_03", &"grunt", 160, 22, 0, 5, 5], [&"area_03", &"swarmer", 80, 14, 0, 5, 5],
	[&"area_03", &"brute", 560, 56, 0, 7, 5], [&"area_03", &"shieldbearer", 440, 28, 0, 9, 6],
	[&"area_03", &"spitter", 120, 0, 25, 5, 6],
]


func test_wave_one_rows_reach_the_host_stats() -> void:
	var host := SimulationHost.new()
	var diag := ValidationResult.new()
	assert_true(host.start(1, diag, 1, &"rows", true))
	for row: Array in ORACLES:
		var spawn := EnemyArchetypeContent.spawn(row[0], row[1], Vector2.ZERO, 1)
		assert_not_null(spawn, str(row))
		var ref := host.register_actor(spawn, diag)
		assert_not_null(ref, diag.summary())
		var stats := host.actor_state(ref).final_stats()
		assert_eq([row[0], row[1], stats.max_hp, stats.physical_atk, stats.magic_atk,
			stats.physical_def, stats.magic_def], row)
	host.stop()


func test_loot_group_and_base_experience() -> void:
	for row: Array in [[&"grunt", &"small", 100], [&"swarmer", &"small", 100], [&"brute", &"large", 150],
			[&"spitter", &"small", 120], [&"shieldbearer", &"large", 150]]:
		var data := EnemyArchetypeContent.base_row(row[0])
		assert_eq([row[0], data["group"], data["xp_x100"]], row)


func test_every_area_roster_entry_has_a_spawn() -> void:
	var catalog := AreaCatalog.production()
	for area_id: StringName in EnemyArchetypeContent.AREA_IDS:
		var builder := EnemyArchetypeContent.enemy_builder(area_id)
		for archetype_id: StringName in catalog.find(area_id).roster:
			assert_true(builder.call(archetype_id, Vector2.ZERO, 1) is ActorSpawn, String(archetype_id))


func test_outside_roster_or_area_is_refused() -> void:
	assert_null(EnemyArchetypeContent.spawn(&"area_01", &"grunt", Vector2.ZERO, 1))
	assert_null(EnemyArchetypeContent.spawn(&"area_02", &"shieldbearer", Vector2.ZERO, 1))
	assert_null(EnemyArchetypeContent.spawn(&"area_02", &"mire_matron", Vector2.ZERO, 1))


func test_per_wave_scaling_applies_to_both_channels() -> void:
	var diag := ValidationResult.new()
	var values: Dictionary = {}
	for row: TypedStatContribution in EnemyArchetypeContent.phase_rows(&"area_03", &"spitter", 11, diag):
		values[row.stat_id] = row.value
	assert_true(diag.is_valid(), diag.summary())
	# Wave 11: HP 120 * 140% = 168, MATK floor(25 * 130%) = 32.
	assert_eq(values, {StatRegistry.MAX_HP: 48, StatRegistry.PHYSICAL_ATK: 0, StatRegistry.MAGIC_ATK: 7})
	assert_eq(EnemyArchetypeContent.phase_rows(&"area_03", &"spitter", 1, diag).size(), 0)
	assert_true(diag.is_valid())
	EnemyArchetypeContent.phase_rows(&"area_03", &"spitter", 21, diag)
	assert_false(diag.is_valid())
