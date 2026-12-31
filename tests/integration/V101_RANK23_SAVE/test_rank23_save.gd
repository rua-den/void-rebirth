extends GutTest
## V101-D89/D100/D101: save v9 carries Rank II/III rows through the real codec and store.
## Mockup profile data only.

const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
const AREAS: Array[String] = ["area_01", "area_02", "area_03", "area_04", "area_05", "area_06",
	"area_07", "area_08"]

var _owns := false
var _games: Array[MvpGame] = []


func _guard() -> bool:
	var name := String(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var safe := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and name.begins_with("void-rebirth-test-") and expected.is_absolute_path() and actual == expected
	assert_true(safe, "Use only the pinned runner's disposable user root.")
	if not safe or (DirAccess.dir_exists_absolute(DIRECTORY) and not DirAccess.get_files_at(DIRECTORY).is_empty()):
		assert_false(safe, "Existing prepared profile directory.")
		return false
	_owns = true
	return true


func after_each() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()
	if not _owns:
		return
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


func _open() -> MvpGame:
	var diag := ValidationResult.new()
	var runtime := V101W2RewardComposer.create_rank1_candidate(diag)
	assert_not_null(runtime, diag.summary())
	var game := MvpGame.new(null, AreaCatalog.live(), null, Callable(), runtime)
	_games.append(game)
	game.host_loop()
	runtime.offline.utc_now = func(): return 1900000000
	var loaded := game.initialize()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	game.clock().set_process(false)
	return game


## A store of the same directory and catalogs, with nothing cached.
func _store(game: MvpGame) -> ProfileSaveStore:
	var source := game.profile_store
	return ProfileSaveStore.create_v101(source._v101_catalog, ValidationResult.new(), DIRECTORY,
		source._v101_skill_catalog)


func _read() -> String:
	return FileAccess.get_file_as_string(DIRECTORY + "profile.json")


func _write(profile: Dictionary) -> void:
	var file := FileAccess.open(DIRECTORY + "profile.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(profile))
	file.close()


## The real new profile, moved to `rank` at `level` with all eight areas cleared.
func _ranked(game: MvpGame, rank: String, level: int) -> Dictionary:
	var profile := game._v101.snapshot()
	var row: Dictionary = profile["characters"][String(HERO)]
	var earned := AttributeAllocation.earned_for(level, StringName(rank))
	row["class_id"] = "warrior"
	row["rank_id"] = rank
	row["level"] = level
	row["exp"] = 0
	row["earned_attribute_points"] = earned
	row["unspent_attribute_points"] = earned
	row["skill_points"] = SkillPointLedger.earned_for(level, StringName(rank), SkillPointLedger.BONUS_AREA_IDS)
	var world: Dictionary = row["world_progress"]
	for id: String in AREAS:
		world["areas"][id] = {"next_wave": 30 if id == "area_01" else 21, "cleared": true, "boss_clears": 1}
	world["area_unlocks"] = AREAS.duplicate()
	world["foundation_complete"] = true
	return profile


## Admits one Tier III sword and equips it through the item owner.
func _with_tier_three(game: MvpGame, profile: Dictionary, rank: StringName, level: int) -> Dictionary:
	var diag := ValidationResult.new()
	var catalog := game.profile_store._v101_catalog
	var items := V101ItemWireCodec.decode(game._v101.snapshot(), catalog, diag)
	var id := V101RustEquipmentContent.template_id(&"sword", false, 3)
	var template: V101ItemTemplate = catalog[id]
	var main: Array[ItemRolledValue] = []
	for rule: ItemRollRule in template.main_roll_rules:
		if rule.quality_id == &"bronze":
			main.append(ItemRolledValue.create(&"", rule.stat_id, rule.kind, rule.minimum))
	var instance := StringName("item_%d" % items.next_item_counter())
	items = items.stage_admit(HERO, id, &"bronze", main, [], diag)
	assert_true(diag.is_valid(), diag.summary())
	items = items.stage_equip(HERO, instance, &"warrior", rank, level, true, diag)
	assert_true(diag.is_valid(), diag.summary())
	if items == null:
		return profile
	profile.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	profile["characters"][String(HERO)].merge(V101ItemWireCodec.encode_location(items, HERO), true)
	return profile


## Learns in tree order until `count` actives are known; returns them.
func _learn_actives(row: Dictionary, count: int) -> Array:
	var tree := V101SkillCatalog.for_class(&"warrior")
	var diag := ValidationResult.new()
	var ledger := SkillPointLedger.restore(tree, &"warrior", StringName(row["rank_id"]), int(row["level"]),
		SkillPointLedger.BONUS_AREA_IDS, {}, int(row["skill_points"]), diag)
	var actives: Array = []
	var progressed := true
	while actives.size() < count and progressed:
		progressed = false
		for node: SkillNodeDef in tree:
			if actives.size() < count and node.kind != SkillNodeDef.CAPSTONE and ledger.learn(node.skill_id).accepted:
				progressed = true
				if node.kind == SkillNodeDef.ACTIVE:
					actives.append(String(node.skill_id))
		# Later rows need branch points, which ranks supply.
		if not progressed:
			for node: SkillNodeDef in tree:
				if ledger.rank_up(node.skill_id).accepted:
					progressed = true
					break
	row["learned_skills"] = ledger.learned()
	row["skill_points"] = ledger.unspent()
	return actives


func _save(game: MvpGame, profile: Dictionary) -> SaveResult:
	return _store(game).save_snapshot(SaveSnapshot.create(profile))


func test_rank_two_round_trips_with_tier_three_and_every_area() -> void:
	if not _guard():
		return
	var game := _open()
	var profile := _with_tier_three(game, _ranked(game, "rank_2", 80), &"rank_2", 80)
	var row: Dictionary = profile["characters"]["char_1"]
	var actives := _learn_actives(row, 3)
	assert_eq(actives.size(), 3)
	row["skill_loadout"] = actives
	var saved := _save(game, profile)
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var loaded := _store(game).load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	var data := loaded.snapshot.duplicate_data()
	var back: Dictionary = data["characters"]["char_1"]
	assert_eq([data["save_version"], back["rank_id"], back["level"], back["skill_loadout"]],
		[9, "rank_2", 80, actives])
	assert_eq(back["world_progress"]["area_unlocks"], AREAS)
	assert_eq(back["equipment"], row["equipment"])
	assert_true(String(data["item_instances"][back["equipment"]["weapon"]]["template_id"]).ends_with("t3_sword"))


func test_rank_three_and_level_200_round_trip() -> void:
	if not _guard():
		return
	var game := _open()
	var profile := _ranked(game, "rank_3", 200)
	var row: Dictionary = profile["characters"]["char_1"]
	var actives := _learn_actives(row, 4)
	row["skill_loadout"] = actives
	assert_eq(actives.size(), 4)
	var saved := _save(game, profile)
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	var back: Dictionary = _store(game).load_snapshot().snapshot.duplicate_data()["characters"]["char_1"]
	assert_eq([back["rank_id"], back["level"], back["skill_loadout"], back["earned_attribute_points"]],
		["rank_3", 200, actives, 1695])


func test_invalid_rank_level_and_loadout_are_rejected_and_nothing_is_written() -> void:
	if not _guard():
		return
	var game := _open()
	var good := _ranked(game, "rank_2", 80)
	var actives := _learn_actives(good["characters"]["char_1"], 4)
	assert_eq(actives.size(), 4)
	good["characters"]["char_1"]["skill_loadout"] = actives.slice(0, 3)
	assert_true(_save(game, good).succeeded())
	var bytes := _read()
	var cases := {
		"rank_2 below 80": func(row: Dictionary) -> void: row["level"] = 79,
		"rank_2 above 150": func(row: Dictionary) -> void: row["level"] = 151,
		"rank_3 below 150": func(row: Dictionary) -> void: row["rank_id"] = "rank_3",
		"rank_1 above 80": func(row: Dictionary) -> void:
			row["rank_id"] = "rank_1"
			row["level"] = 81,
		"unknown rank": func(row: Dictionary) -> void: row["rank_id"] = "rank_4",
		"base with a class": func(row: Dictionary) -> void: row["rank_id"] = "base",
		"four slots at rank_2": func(row: Dictionary) -> void: row["skill_loadout"] = actives,
		"progress at the cap": func(row: Dictionary) -> void:
			row["rank_id"] = "rank_1"
			row["exp"] = 1,
	}
	for name: String in cases:
		var bad := good.duplicate(true)
		cases[name].call(bad["characters"]["char_1"])
		assert_false(_save(game, bad).succeeded(), name)
		assert_eq(_read(), bytes, name)


func test_a_version_eight_file_loads_unchanged_and_is_not_rewritten() -> void:
	if not _guard():
		return
	var game := _open()
	var current := game._v101.snapshot()
	var old := current.duplicate(true)
	old["save_version"] = 8
	_write(old)
	var bytes := _read()
	var loaded := _store(game).load_snapshot()
	assert_true(loaded.has_profile(), loaded.diagnostics.summary())
	assert_eq(loaded.snapshot.duplicate_data(), current)
	assert_eq(current["save_version"], 9)
	assert_eq(_read(), bytes)
	# V101-D101: the first v9 write keeps the exact v8 bytes for rollback.
	var copy := DIRECTORY + ProfileSaveStore.V8_COPY_NAME
	if FileAccess.file_exists(copy):
		DirAccess.remove_absolute(copy)
	var store := _store(game)
	var profile := store.load_snapshot().snapshot.duplicate_data()
	for write: int in 2:
		var saved := store.save_snapshot(SaveSnapshot.create(profile))
		assert_true(saved.succeeded(), saved.diagnostics.summary())
		assert_eq(FileAccess.get_file_as_string(copy), bytes, str(write))


func test_a_version_eight_file_cannot_hold_rank_two() -> void:
	if not _guard():
		return
	var game := _open()
	var profile := _ranked(game, "rank_2", 80)
	profile["save_version"] = 8
	_write(profile)
	var bytes := _read()
	var loaded := _store(game).load_snapshot()
	assert_ne(loaded.status, SaveLoadResult.STATUS_LOADED)
	if loaded.has_profile():
		assert_ne(loaded.snapshot.duplicate_data()["characters"]["char_1"]["rank_id"], "rank_2")
	var kept: Array = Array(DirAccess.get_files_at(DIRECTORY)).map(
		func(file: String) -> String: return FileAccess.get_file_as_string(DIRECTORY + file))
	assert_has(kept, bytes, "Rejected bytes are retained.")


func test_item_and_area_rank_gates_compare_order() -> void:
	var diag := ValidationResult.new()
	var sword := V101ItemTemplate.new()
	var stock := {}
	for starter: V101W2TrialRewardContent.Starter in V101W2TrialRewardContent.compile(diag):
		stock[starter.template.template_id] = starter.template
	for template: V101ItemTemplate in V101W2WearableContent.compile(diag):
		stock[template.template_id] = template
	for item: V101ItemTemplate in V101TierTwoEquipmentContent.compile(stock, diag, "w2_fixture_t3_", 3):
		if item.weapon_family_id == &"saber":
			sword = item
	assert_true(diag.is_valid(), diag.summary())
	assert_true(sword.is_eligible(&"warrior", &"rank_2", 80))
	assert_true(sword.is_eligible(&"warrior", &"rank_3", 200))
	assert_false(sword.is_eligible(&"warrior", &"rank_2", 79))
	assert_false(sword.is_eligible(&"archer", &"rank_2", 80))
	for case: Array in [[4, 80, &"rank_2", &"rank_1"], [5, 150, &"rank_3", &"rank_2"]]:
		var high := sword.duplicate_template()
		high.tier = case[0]
		high.min_character_level = case[1]
		high.min_class_rank = case[2]
		assert_true(high.validate().is_valid(), high.validate().summary())
		assert_true(high.is_eligible(&"warrior", case[2], case[1]))
		assert_false(high.is_eligible(&"warrior", case[3], case[1] - 1), "one level and one rank short")
		high.min_character_level = case[1] - 1
		assert_false(high.validate().is_valid())
	var gate := AreaDefinition.new()
	gate.rank_gate = &"rank_1"
	assert_true(gate.meets_rank_gate(&"rank_2"))
	gate.rank_gate = &"rank_2"
	assert_false(gate.meets_rank_gate(&"rank_1"))
