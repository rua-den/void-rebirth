extends GutTest
## Seams of the live area route: retry rebinding, the shared read-only catalog, reward table
## scope and the first-clear amounts.

const Rig = preload("res://tests/integration/V101_LOOP_AREA_RUNTIME/live_rig.gd")
const DIRECTORY := "user://saves_v101/area_live_seam_test/"


func test_service_follows_a_retry_so_the_retried_run_records_its_clear() -> void:
	var block := WorldProgressionState.initial_wire()
	block["area_unlocks"] = ["area_01", "area_02"]
	block["areas"]["area_01"] = {"next_wave": 30, "cleared": true, "boss_clears": 1}
	block["foundation_complete"] = true
	var rig := Rig.new(block)
	rig.level = 20
	assert_eq(rig.enter(&"area_02"), WorldSelectionService.Result.OK)
	assert_true(rig.run(func() -> bool: return rig.cleared_waves.size() == 2))
	rig.kill_player()
	rig.restart()
	assert_eq(rig.service.active_attempt_id, rig.director.run.attempt_id)
	assert_true(rig.run(func() -> bool: return rig.state.is_cleared(&"area_02")))
	assert_eq(rig.conquests, [&"area_02"] as Array[StringName])
	assert_true(rig.state.contains(&"area_03"), "Area 03 opens after a clear that followed a retry.")
	assert_eq(rig.errors, PackedStringArray())
	rig.leave()


func test_read_only_catalog_is_shared_and_live_is_a_private_copy() -> void:
	assert_same(AreaCatalog.shared(), AreaCatalog.shared())
	assert_same(WorldProgressionState.durable_catalog(), AreaCatalog.shared())
	var live := AreaCatalog.live()
	assert_not_same(live, AreaCatalog.shared())
	assert_true(live.find(&"area_02").playable)
	assert_false(AreaCatalog.shared().find(&"area_02").playable)
	assert_same(AreaRunContent.for_area(&"area_02").area, AreaCatalog.shared().find(&"area_02"))


func test_first_clear_currency_matches_the_spec() -> void:
	assert_eq(AreaCatalog.first_clear_currency(&"area_01"), Vector2i.ZERO)
	assert_eq(AreaCatalog.first_clear_currency(&"area_02"), Vector2i(300, 60))
	assert_eq(AreaCatalog.first_clear_currency(&"area_03"), Vector2i(600, 120))


func test_a_claim_paid_from_another_areas_table_is_refused_both_ways() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	_clear()
	var diag := ValidationResult.new()
	var catalog := V101W1BattleContent.item_catalog()
	var store := ProfileSaveStore.create_v101(catalog, diag, DIRECTORY, {})
	var content := LootContent.fixture()
	for table: StringName in content.tables:
		content.tables[table] = {"ids": [&"w1_starter_wand"], "weights": [1]}
	content.drop_pct_by_enemy = {&"grunt": 100, &"swarmer": 100, &"brute": 100}
	var pilot := V101ConquestRewards.create_pilot(content, ExpFixtureData.W1_MASTERY_RATIO_BPS, catalog, diag)
	var runtime := V101ProfileRuntime.create(store, catalog, diag, pilot)
	assert_true(runtime.initialize(123).has_profile())
	var profile := runtime.snapshot()
	var items := V101ItemWireCodec.decode(profile, catalog, diag)
	var character := StringName(profile["last_character_id"])
	var attempt := 1
	profile["characters"][String(character)]["attempt_counter"] = attempt
	assert_true(diag.is_valid(), diag.summary())
	for case: Array in [[&"area_01", &"area_02", false], [&"area_02", &"area_01", false],
			[&"area_03", &"area_02", false], [&"area_01", &"area_01", true], [&"area_02", &"area_02", true]]:
		var claim := {"actor_id": 1, "character_id": character, "attempt_id": attempt, "spawn_id": &"w1c0s0",
			"profile_id": &"grunt", "scale_wave": 1, "farm": false, "origin_family": &"", "area_id": case[0]}
		var claims: Array[Dictionary] = [claim]
		var result := ValidationResult.new()
		var rng := RandomNumberGenerator.new()
		var staged := V101ConquestRewards.stage(profile, items, claims, ExpFixtureData.area_table(case[1]),
			pilot, rng, result)
		assert_eq(not staged.is_empty(), case[2], "claim %s paid from %s %s" % [case[0], case[1], result.summary()])
	_clear()
	DirAccess.remove_absolute(DIRECTORY)


func _clear() -> void:
	for file: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + file)
