extends "res://tests/integration/V101_LOOP_WARRIOR/skill_case.gd"

const MAELSTROM: StringName = &"warrior_maelstrom"
const WHIRL: StringName = &"warrior_whirl"
const VANGUARD: Dictionary = {"warrior_war_cry": 5, "warrior_whirl": 1}
const UPGRADES: Array[Array] = [
	[&"wizard", &"wand", &"wizard_grand_grimoire", &"wizard_glyph_of_binding", [], 34, 100.0],
	[&"archer", &"slingshot", &"archer_explosive_bolt", &"archer_heavy_bolt", [], 52, 0.0],
	[&"archer", &"slingshot", &"archer_barbed_trap", &"archer_trap", [], 28, 96.0],
	[&"brawler", &"gloves", &"brawler_iron_avalanche", &"brawler_meteor_fist", [22, 42], 54, 80.0],
	[&"warrior", &"sword", &"warrior_fault_line", &"warrior_earthsplitter", [], 40, 0.0],
	[&"wizard", &"wand", &"wizard_overcharge", &"wizard_arcane_barrage",
		[10, 16, 22, 28, 34, 40, 46, 52], 64, 300.0],
	[&"warrior", &"sword", MAELSTROM, WHIRL, [10, 20, 30, 40, 50], 62, 110.0],
	[&"archer", &"slingshot", &"archer_storm_of_arrows", &"archer_rain_of_arrows",
		[16, 40, 64, 88, 112, 136, 160, 184], 196, 108.0],
	[&"wizard", &"wand", &"wizard_meteor", &"wizard_fireball", [], 38, 100.0],
	[&"brawler", &"gloves", &"brawler_thousand_fists", &"brawler_hundred_fists",
		[6, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72, 78, 84, 90, 96, 102, 108], 120, 0.0],
	[&"assassin", &"dagger", &"assassin_lotus_bloom", &"assassin_death_lotus",
		[10, 20, 30, 40, 50, 60], 72, 110.0],
]


func test_live_capstones_change_only_the_learned_target() -> void:
	for row: Array in UPGRADES:
		var tree := V101SkillCatalog.for_class(row[0])
		var available := SkillLoadoutTransaction.available(tree)
		var node := V101SkillCatalog.find(row[2])
		assert_eq(node.min_character_level, 60)
		assert_eq(node.min_branch_sp, 10)
		assert_eq(node.learn_cost_sp, 3)
		assert_eq(node.books_required, 1)
		assert_true(available.has(String(row[2])))
		assert_eq(tree.filter(func(entry: SkillNodeDef) -> bool:
			return entry.kind == SkillNodeDef.CAPSTONE and available.has(String(entry.skill_id))).size(), 3)
		var standard := ClassSkillCompiler.compile(row[0], row[3], 5, row[1])
		var learned := {String(row[3]): 5, String(row[2]): 1}
		var diag := ValidationResult.new()
		var actions := SkillLoadoutTransaction.class_actions(tree, learned, [String(row[3])], row[1], diag)
		assert_true(standard.accepted, String(standard.reason))
		assert_true(diag.is_valid(), diag.summary())
		assert_eq(actions.size(), 1)
		if not standard.accepted or actions.is_empty():
			continue
		var action := actions[0]
		assert_eq(action.action_id, standard.action.action_id)
		assert_eq(action.cooldown_group, standard.action.cooldown_group)
		assert_eq(action.resource_cost, standard.action.resource_cost)
		assert_eq(Array(action.impact_offsets), row[4])
		assert_eq(action.windup_ticks + action.recovery_ticks, row[5])
		assert_eq(action.area_shape.radius, row[6])
		if row[2] == &"wizard_meteor":
			assert_eq(action.coefficient_bps * 2, standard.action.coefficient_bps * 3)
			assert_eq(action.cooldown_ticks, standard.action.cooldown_ticks + 120)
			assert_eq(action.statuses[0].status_id, StatusDef.BURN)
			assert_eq(action.statuses[0].magnitude_bps, standard.action.statuses[0].magnitude_bps)
			assert_eq(action.statuses[0].duration_ticks, standard.action.statuses[0].duration_ticks)
		else:
			assert_eq(action.coefficient_bps, standard.action.coefficient_bps)
			assert_eq(action.cooldown_ticks, standard.action.cooldown_ticks)
		if row[2] == &"brawler_thousand_fists":
			assert_eq(action.final_impact_statuses.size(), 1)
			assert_eq(action.final_impact_statuses[0].status_id, StatusDef.STUN)
			assert_eq(action.final_impact_statuses[0].duration_ticks, 18)
			assert_true(action.statuses.is_empty())
		else:
			assert_true(action.final_impact_statuses.is_empty())
		var fresh := ClassSkillCompiler.compile(row[0], row[3], 5, row[1]).action
		assert_eq(fresh.impact_offsets, standard.action.impact_offsets)
		assert_eq(fresh.area_shape.radius, standard.action.area_shape.radius)


func test_first_clear_learn_save_retry_respec_and_relearn() -> void:
	if not _guard():
		return
	var game := _at_gearwright()
	assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 0)
	assert_eq(_command(game, &"learn", MAELSTROM).reason, SkillPointLedger.NO_SKILL_BOOK)
	var runtime := game._v101
	assert_eq(_clear_gearwright(runtime), Vector2i(3000, 600))
	assert_true(runtime.checkpoint_current().succeeded())
	game = _reopen()
	assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 1)
	var before := _durable(game)
	var scope := _scope(game)
	game.profile_store.fault_hook = func(phase: String) -> bool: return phase == "after_temp_verify"
	assert_false(_command(game, &"learn", MAELSTROM).accepted)
	assert_eq(_durable(game), before)
	game.profile_store.fault_hook = Callable()
	assert_true(game.skill_command(&"learn", MAELSTROM, -1, scope).accepted)
	assert_false(game.skill_command(&"learn", MAELSTROM, -1, scope).accepted)
	game = _reopen()
	assert_eq(game._v101.selected_row()["known_capstones"], [String(MAELSTROM)])
	assert_eq(game._v101.selected_row()["skill_points"], 20)
	assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 0)
	assert_eq(_command(game, &"set_slot", MAELSTROM, 1).reason, SkillLoadoutRules.NOT_ACTIVE)
	var diag := ValidationResult.new()
	var binding := game._v101.playtest_binding(diag)
	assert_not_null(binding, diag.summary())
	assert_eq(binding.class_actions.size(), 1)
	assert_eq(binding.class_actions[0].impact_offsets.size(), 5)
	assert_eq(binding.class_actions[0].action_id, WHIRL)
	assert_eq(_clear_gearwright(game._v101), Vector2i.ZERO, "rematch pays no additional clear bonus")
	assert_true(game._v101.checkpoint_current().succeeded())
	game = _reopen()
	assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 0)
	var gold_before := int(game._v101.selected_row()["wallet"]["gold"])
	_ok(game, &"respec")
	game = _reopen()
	var reset := game._v101.selected_row()
	assert_eq(reset["known_capstones"], [String(MAELSTROM)])
	assert_eq(reset["learned_skills"], {})
	assert_eq(reset["skill_points"], 33)
	assert_eq(int(reset["wallet"]["gold"]), gold_before - 3000)
	assert_true(game._v101.playtest_binding(ValidationResult.new()).class_actions.is_empty())
	_ok(game, &"learn", &"warrior_war_cry")
	for ignored: int in 4:
		_ok(game, &"rank_up", &"warrior_war_cry")
	_ok(game, &"learn", WHIRL)
	_ok(game, &"learn", MAELSTROM)
	assert_eq(game._v101.selected_row()["skill_points"], 20)


func test_every_profession_can_learn_its_capstone_at_sixty() -> void:
	if not _guard():
		return
	var game := _at_gearwright()
	assert_eq(_clear_gearwright(game._v101), Vector2i(3000, 600))
	for capstone: Array in UPGRADES:
		var row := game._v101._stored_row()
		var tree := V101SkillCatalog.for_class(capstone[0])
		var cap := V101SkillCatalog.find(capstone[2])
		var learned := {}
		for node: SkillNodeDef in tree:
			if node.branch_id == cap.branch_id and node.kind == SkillNodeDef.ACTIVE:
				learned[String(node.skill_id)] = 5 if node.row == 1 else 1
		row["class_id"] = String(capstone[0])
		row["learned_skills"] = learned
		row["skill_loadout"] = [String(capstone[3])]
		var staged := SkillLoadoutTransaction.stage(row, &"learn", capstone[2])
		assert_true(staged.accepted, String(staged.reason))
		if staged.accepted:
			assert_eq(staged.row["known_capstones"], [String(capstone[2])])
			assert_eq(staged.row["skill_points"], 20)


func test_v4_prior_clear_is_read_only_until_normal_v6_write() -> void:
	if not _guard():
		return
	var game := _at_gearwright()
	assert_eq(_clear_gearwright(game._v101), Vector2i(3000, 600))
	var previous := game._v101.snapshot()
	previous["save_version"] = 4

	previous.erase("offline_clock")
	for owner_row: Dictionary in previous.characters.values():
		owner_row.erase("economy")
		owner_row.erase("offline")
		owner_row.erase("rift")
	for record: Dictionary in previous["item_instances"].values():
		for key: String in V101ItemWireCodec.GEAR_FIELDS:
			record.erase(key)
	for id: String in ["area_07", "area_08"]:
		previous["characters"]["char_1"]["world_progress"]["areas"].erase(id)
	previous["characters"]["char_1"].erase("known_capstones")
	_close()
	var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
	var backup := DIRECTORY + ProfileSaveStore.BACKUP_NAME
	var file := FileAccess.open(primary, FileAccess.WRITE)
	file.store_string(JSON.stringify(previous))
	file.close()
	var prior_primary := FileAccess.get_file_as_bytes(primary)
	var prior_backup := FileAccess.get_file_as_bytes(backup)
	game = _open()
	assert_eq(game._v101.snapshot()["save_version"], V101ProfileSaveCodec.SAVE_VERSION)
	assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 1)
	assert_eq(FileAccess.get_file_as_bytes(primary), prior_primary)
	assert_eq(FileAccess.get_file_as_bytes(backup), prior_backup)
	_ok(game, &"learn", MAELSTROM)
	assert_eq(FileAccess.get_file_as_bytes(backup), prior_primary)
	assert_eq(_reopen()._v101.selected_row()["known_capstones"], [String(MAELSTROM)])


func test_codec_rejects_invalid_or_unearned_knowledge_and_duplicate_skill_keys() -> void:
	if not _guard():
		return
	var game := _at_gearwright()
	var runtime := game._v101
	var catalog: Dictionary = runtime._catalog
	var skills := V101SkillCatalog.save_projection()
	var known_without_clear := runtime.snapshot()
	known_without_clear["characters"]["char_1"]["known_capstones"] = [String(MAELSTROM)]
	assert_false(V101ProfileSaveCodec.validate(known_without_clear, catalog, skills).is_valid())
	assert_eq(_clear_gearwright(runtime), Vector2i(3000, 600))
	var cleared := runtime.snapshot()
	for known: Variant in [true, {}, [true], ["bad"], ["archer_storm_of_arrows"],
			["warrior_rampage"], [String(MAELSTROM), String(MAELSTROM)]]:
		var tampered := cleared.duplicate(true)
		tampered["characters"]["char_1"]["known_capstones"] = known
		assert_false(V101ProfileSaveCodec.validate(tampered, catalog, skills).is_valid(), str(known))
	var wire := JSON.stringify(cleared)
	for duplicate: String in [
		wire.replace('"known_capstones":[]', '"known_capstones":0,"known_capstones":[]'),
		wire.replace('"warrior_whirl":1', '"warrior_whirl":0,"warrior_whirl":1'),
	]:
		assert_ne(wire, duplicate)
		assert_false(V101ProfileSaveCodec.decode(duplicate, catalog, skills)["diagnostics"].is_valid())


func _at_gearwright(level: int = 60) -> MvpGame:
	var game := _build(level, VANGUARD.duplicate(), [String(WHIRL)])
	return _edit(game, func(row: Dictionary) -> void:
		var catalog := WorldProgressionState.durable_catalog()
		var world := WorldProgressionState.from_wire_snapshot(row["world_progress"], catalog)
		for id: StringName in [&"area_04", &"area_05"]:
			world.unlock(id, catalog)
			assert_true(world.record_boss_clear(id, catalog.find(id).boss_wave, catalog))
		world.unlock(&"area_06", catalog)
		world.areas[&"area_06"]["next_wave"] = catalog.find(&"area_06").boss_wave
		row["world_progress"] = world.wire_snapshot(catalog)
		row["skill_points"] += 2)


func _clear_gearwright(runtime: V101ProfileRuntime) -> Vector2i:
	var wave := WorldProgressionState.durable_catalog().find(&"area_06").boss_wave
	return runtime.note_conquest_completion(runtime.selected_attempt_counter(), wave, [&"area_06"], &"area_06")


func test_three_book_bosses_pay_once_each_across_checkpoints() -> void:
	if not _guard():
		return
	var game := _at_gearwright(70)
	var books := 0
	for entry: Array in [[&"area_06", Vector2i(3000, 600)], [&"area_07", Vector2i(4000, 800)],
			[&"area_08", Vector2i(6000, 1200)]]:
		var id: StringName = entry[0]
		game = _edit(game, func(row: Dictionary) -> void:
			var world: Dictionary = row["world_progress"]
			if not world["area_unlocks"].has(String(id)):
				world["area_unlocks"].append(String(id))
			world["areas"][String(id)]["next_wave"] = 21)
		var runtime := game._v101
		var attempt := runtime.selected_attempt_counter()
		assert_eq(runtime.note_conquest_completion(attempt, 21, [id], id), entry[1])
		books += 1
		assert_true(runtime.checkpoint_current().succeeded())
		game = _reopen()
		assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), books)
		runtime = game._v101
		assert_eq(runtime.note_conquest_completion(runtime.selected_attempt_counter(), 21, [id], id), Vector2i.ZERO)
		assert_true(runtime.checkpoint_current().succeeded())
		game = _reopen()
		assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), books)
		assert_eq(game._v101._stored_row()["world_progress"]["areas"][String(id)]["boss_clears"], 2)


func test_migrate_spent_and_unspent() -> void:
	if not _guard():
		return
	for spent: bool in [false, true]:
		var game := _at_gearwright()
		assert_eq(_clear_gearwright(game._v101), Vector2i(3000, 600))
		assert_true(game._v101.checkpoint_current().succeeded())
		if spent:
			_ok(game, &"learn", MAELSTROM)
		var previous := game._v101.snapshot()
		previous["save_version"] = 5

		previous.erase("offline_clock")
		for owner_row: Dictionary in previous.characters.values():
			owner_row.erase("economy")
			owner_row.erase("offline")
			owner_row.erase("rift")
		for record: Dictionary in previous["item_instances"].values():
			for key: String in V101ItemWireCodec.GEAR_FIELDS:
				record.erase(key)
		for id: String in ["area_07", "area_08"]:
			previous["characters"]["char_1"]["world_progress"]["areas"].erase(id)
		var old_world: Dictionary = previous["characters"]["char_1"]["world_progress"]
		old_world["area_unlocks"].erase("area_07")
		old_world["area_unlocks"].erase("area_08")
		var decoded := V101ProfileSaveCodec.decode(JSON.stringify(previous), game._v101._catalog, V101SkillCatalog.save_projection())
		assert_true(decoded["diagnostics"].is_valid())
		_close()
		var primary := DIRECTORY + ProfileSaveStore.FILE_NAME
		var file := FileAccess.open(primary, FileAccess.WRITE)
		file.store_string(JSON.stringify(previous))
		file.close()
		var prior_primary := FileAccess.get_file_as_bytes(primary)
		game = _open()
		assert_eq(FileAccess.get_file_as_bytes(primary), prior_primary)
		assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 1 - int(spent))
		game = _edit(game, func(row: Dictionary) -> void:
			var catalog := WorldProgressionState.durable_catalog()
			var world := WorldProgressionState.from_wire_snapshot(row["world_progress"], catalog)
			if &"area_07" not in world.unlocked_area_ids:
				world.unlock(&"area_07", catalog)
			world.areas[&"area_07"]["next_wave"] = catalog.find(&"area_07").boss_wave
			row["world_progress"] = world.wire_snapshot(catalog))
		assert_eq(FileAccess.get_file_as_bytes(DIRECTORY + ProfileSaveStore.BACKUP_NAME), prior_primary)
		for attempt in 2:
			var runtime := game._v101
			var paid := runtime.note_conquest_completion(runtime.selected_attempt_counter(), 21, [&"area_07"], &"area_07")
			assert_eq(paid, Vector2i(4000, 800) if attempt == 0 else Vector2i.ZERO)
			assert_true(runtime.checkpoint_current().succeeded())
			game = _reopen()
			assert_eq(SkillLoadoutTransaction.skill_books(game._v101._stored_row()), 2 - int(spent))
		_close()
		_wipe()


func test_upgraded_zones_keep_placement_and_scheduled_pulses_separate() -> void:
	for entry: Array in UPGRADES:
		if entry[2] not in [&"wizard_grand_grimoire", &"archer_barbed_trap"]:
			continue
		var learned := {String(entry[2]): 1, String(entry[3]): 5}
		var compiled := ClassSkillCompiler.compile(entry[0], entry[3], 5, entry[1], learned)
		assert_true(compiled.accepted)
		var action := compiled.action.duplicate_def()
		assert_eq(action.statuses.size(), 1)
		assert_eq(action.statuses[0].status_id, StatusDef.SLOW)
		assert_eq(action.pulse_statuses(1).size(), 2)
		if entry[0] == &"wizard":
			assert_eq(action.pulse_statuses(1)[1].status_id, StatusDef.STUN)
			assert_eq(action.pulse_statuses(1)[1].duration_ticks, 18)
			assert_eq(action.pulse_statuses(2).size(), 1)
			assert_eq(action.pulse_statuses(8)[0].duration_ticks, 45)
		else:
			for index in range(1, 6):
				var debuff := action.pulse_statuses(index)[1]
				assert_eq([debuff.status_id, debuff.magnitude_bps, debuff.duration_ticks],
					[StatusDef.ARMOR_BREAK, 1500, 120])
				assert_eq(action.pulse_statuses(index)[0].duration_ticks, 75)
		action.first_pulse_statuses.append(action.area_zone_statuses[0])
		assert_false(action.validate().is_valid(), "reject duplicate effects")
