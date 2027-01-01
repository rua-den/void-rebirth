extends GutTest
## V101-D100 end to end: a Rank II Lv.80 warrior earns Tier IV gear by fighting in Area 08,
## wears it with its art, saves and reloads. Mockup fixture data only.

const Fixture := preload("res://tests/support/v101_rank_fixture.gd")
const Wearables := preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const DIRECTORY := V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY
const HERO: StringName = &"char_1"
## A fixed combat seed, so the drops of the run repeat.
const SEED: int = 4242
const STEP_LIMIT: int = 60000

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
	_close()
	if not _owns:
		return
	for name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY + name)
	_owns = false


func _close() -> void:
	for game: MvpGame in _games:
		game.session.dispose()
	_games.clear()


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


func _reopen() -> MvpGame:
	_close()
	return _open()


func _edit(game: MvpGame, change: Callable) -> MvpGame:
	var data := game._v101.snapshot()
	change.call(data["characters"]["char_1"])
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(data))
	assert_true(saved.succeeded(), saved.diagnostics.summary())
	return _reopen()


## A promoted Rank II warrior at exactly Lv.80 with every point placed.
func _rank_two() -> MvpGame:
	var diag := ValidationResult.new()
	assert_true(Fixture.write(_open(), &"lv80_ready", diag), diag.summary())
	var game := _edit(_reopen(), func(row: Dictionary) -> void: row["exp_reserve"] = 0)
	var offer := game.request_rank_up(HERO, game._v101.revision())
	assert_true(offer.get("accepted", false), str(offer))
	assert_true(game.confirm_rank_up(int(offer.get("action_id", 0))).accepted, game.last_message)
	return _edit(game, func(row: Dictionary) -> void:
		row["run_seed"] = SEED
		var points := int(row["unspent_attribute_points"])
		row["attribute_allocations"][&"str"] = points - int(points / 2.0)
		row["attribute_allocations"][&"vit"] = int(points / 2.0)
		row["unspent_attribute_points"] = 0)


## slot -> item id of the first Tier IV item of that slot in the Pack.
func _tier_four(game: MvpGame) -> Dictionary:
	var out := {}
	var items := game._v101._items
	for id: StringName in items.inventory(HERO):
		var template: V101ItemTemplate = game._v101._catalog[items.item(id).template_id()]
		if template.tier == 4 and template.class_eligibility.has(&"warrior") and not out.has(template.slot_id) \
				and (template.slot_id != &"weapon"
					or V101ItemTemplate.FAMILY_CLASSES[template.weapon_family_id] == &"warrior"):
			out[template.slot_id] = String(id)
	return out


func _enough(found: Dictionary) -> bool:
	return found.has(&"weapon") and found.size() >= 2


func _farm_area_eight(game: MvpGame) -> void:
	var steps := 0
	while steps < STEP_LIMIT and not _enough(_tier_four(game)):
		assert_true(game.select_area(&"area_08").accepted, game.last_message)
		var started := game.start_run(game._v101.revision())
		assert_true(started.accepted, "%s %s" % [started, game.last_message])
		if not started.accepted:
			return
		game.clock().set_process(false)
		while steps < STEP_LIMIT and game.step() != null:
			steps += 1
			if steps % 60 == 0 and _enough(_tier_four(game)):
				break
		assert_true(game.return_to_menu().accepted, game.last_message)
	gut.p("steps %d, pack %d" % [steps, game._v101._items.inventory(HERO).size()])


func test_rank_two_earns_wears_and_keeps_tier_four_gear() -> void:
	if not _guard():
		return
	var game := _rank_two()
	assert_eq([game._v101.selected_row()["rank_id"], int(game._v101.selected_row()["level"])], ["rank_2", 80])
	_farm_area_eight(game)
	var found := _tier_four(game)
	assert_true(_enough(found), "a Tier IV weapon and another Tier IV piece dropped: %s" % [found])
	if not _enough(found):
		return
	for id: StringName in game._v101._items.inventory(HERO):
		var template: V101ItemTemplate = game._v101._catalog[game._v101._items.item(id).template_id()]
		assert_ne(template.tier, 3, "Area 08 pays Rank II no Tier III: %s" % template.template_id)
	for slot: StringName in found:
		var worn := game.equip(found[slot], game._v101.revision())
		assert_true(worn.accepted, "%s %s %s" % [slot, worn, game.last_message])
	var equipment: Dictionary = game.get_read_model()["equipment"]
	var looks := GearDisplay.from_equipment(equipment)
	for slot: StringName in found:
		var row: Dictionary = equipment.get(String(slot), {})
		assert_eq([row.get("item_instance_id"), int(row.get("tier", 0))], [found[slot], 4], String(slot))
		var id := StringName(row.get("template_id", ""))
		assert_eq(looks[slot].template_id, id, "%s shows its own art, not the starter look" % slot)
		if slot == &"weapon":
			var art := V101TierArt.weapon(id)
			assert_not_null(V101TierArt.icon(art), String(id))
			assert_not_null(V101TierArt.atlas(art), String(id))
		else:
			assert_true(Wearables.matches_row(row, slot), String(id))
			assert_not_null(Wearables.icon(id, 4, slot), String(id))
	var accepted := game._v101.snapshot()
	var reopened := _reopen()
	assert_eq(reopened._v101.snapshot(), accepted)
	assert_eq(reopened.get_read_model()["equipment"], equipment)
