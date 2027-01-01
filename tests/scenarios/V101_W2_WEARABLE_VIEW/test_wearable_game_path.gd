extends GutTest
## W2_WEARABLE_VERTICAL_SLICE: the Pack cue, menu portrait and drop toast on the
## real MVP scene and a real runtime projection, in a disposable save directory.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const DIR := "user://saves_v101/w2_wearable_view_test/"

var _main: Control
var _quit_policy: bool
var _catalog: Dictionary
var _store: ProfileSaveStore
## Product save directory this test found empty and may therefore clean.
var _owned := ""


func before_each() -> void:
	ClassPreview.force_live = true
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIR)
	_clear()
	_catalog = V101W1BattleContent.item_catalog()
	# Test-only range so same-family copies can differ.
	var wand: V101ItemTemplate = _catalog[&"w1_starter_wand"]
	wand.main_roll_rules[0].minimum = 10
	wand.main_roll_rules[0].maximum = 33
	wand.affix_rules.append(ItemRollRule.create(&"bronze", &"test_vitality", StatRegistry.MAX_HP,
		StatRegistry.PERCENT_BPS, 350, 350))
	var diag := ValidationResult.new()
	_store = ProfileSaveStore.create_v101(_catalog, diag, DIR)
	assert_not_null(_store, diag.summary())


func after_each() -> void:
	ClassPreview.force_live = false
	if is_instance_valid(_main):
		_main.free()
	get_tree().auto_accept_quit = _quit_policy
	_clear()
	DirAccess.remove_absolute(DIR)
	if not _owned.is_empty():
		for name: String in [ProfileSaveStore.FILE_NAME, ProfileSaveStore.BACKUP_NAME, ProfileSaveStore.TEMP_NAME]:
			if FileAccess.file_exists(_owned + name):
				DirAccess.remove_absolute(_owned + name)
		_owned = ""


## Product save directories belong to the owner: take one only inside the runner's
## disposable root and only while no save exists anywhere (never delete a found file).
func _guard(directory: String) -> bool:
	var expected := OS.get_environment("VOID_BOOTSTRAP_ISOLATED_USER").simplify_path().trim_suffix("/")
	var actual := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var isolated := expected.is_absolute_path() and actual == expected \
		and actual.get_file().begins_with("void-rebirth-test-")
	assert_true(isolated, "Use only the pinned runner's disposable save namespace.")
	if not isolated:
		return false
	for path: String in [V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY, V101W2PlaytestPolicy.SAVE_DIRECTORY,
			ProfileSaveStore.V101_DIRECTORY, "user://saves/"]:
		var empty := not DirAccess.dir_exists_absolute(path) or DirAccess.get_files_at(path).is_empty()
		assert_true(empty, "Existing save: " + path)
		if not empty:
			return false
	_owned = directory
	return true


func _clear() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func _runtime() -> V101ProfileRuntime:
	var diag := ValidationResult.new()
	var pilot := V101ConquestRewards.create_representative_pilot(_catalog, diag)
	var runtime := V101ProfileRuntime.create(_store, _catalog, diag, pilot)
	assert_not_null(runtime, diag.summary())
	assert_true(runtime.initialize(539316520).has_profile())
	return runtime


## item_3 is better (33), item_4 worse (10) and item_5 the middle copy (20).
func _with_three_wands() -> V101ProfileRuntime:
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	for value: int in [33, 10, 20]:
		var rolls := V101W1BattleContent.starter_main_rolls(&"wand")
		rolls[0].value = value
		owner = owner.stage_admit(&"char_1", &"w1_starter_wand", &"bronze", rolls,
			[ItemRolledValue.create(&"test_vitality", StatRegistry.MAX_HP, StatRegistry.PERCENT_BPS, 350)], diag)
		assert_not_null(owner, diag.summary())
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _runtime()


func _open(runtime: V101ProfileRuntime) -> void:
	_main = MAIN.instantiate() as Control
	_main.set_script(Fixture)
	assert_true(bool(_main.call("inject_fixture", null, runtime)))
	add_child(_main)
	await get_tree().process_frame


func _press(id: String) -> void:
	var button := _main.find_child(id, true, false) as Button
	assert_not_null(button, id)
	if button != null:
		button.pressed.emit()
	await get_tree().process_frame


func test_pack_upgrade_cue_appears_from_real_runtime_rows() -> void:
	var runtime := _with_three_wands()
	for row: Dictionary in runtime.menu_projection()["inventory"]:
		assert_false(row.has("main_rolls"), "Production Pack rows carry no rolls.")
	await _open(runtime)
	await _press("MenuInventory")
	await _press("Item_item_5")
	await _press("Equip_item_5")
	assert_eq(String(runtime.menu_projection()["equipment"]["weapon"]["item_instance_id"]), "item_5")
	assert_not_null(_main.find_child("Upgrade_item_3", true, false), "The better wand is marked.")
	assert_null(_main.find_child("Upgrade_item_4", true, false), "The worse wand is not.")


func test_selected_base_card_portrait_shows_the_equipped_gear() -> void:
	var runtime := _with_three_wands()
	await _open(runtime)
	await _press("MenuInventory")
	await _press("Item_item_5")
	await _press("Equip_item_5")
	var card := _main.find_child("Select_char_1", true, false)
	assert_not_null(card)
	var previews := card.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node is ClassPreview)
	assert_eq(previews.size(), 1)
	var rig: PlayerRig = (previews[0] as ClassPreview).rig
	assert_eq(rig.gear_entry(&"weapon").template_id, &"w1_starter_wand")


func test_admitted_wearable_drop_toast_carries_art_and_name() -> void:
	await _open(_with_three_wands())
	_main.call("_toast_reward", {"type": "enemy_reward", "exp": 100, "exp_scale": 100,
		"loot_item_instance_id": "item_42", "loot_template_id": "w2_wear_t1_gloves"}, "admitted")
	var chips: RefCounted = _main.get("_toast_chips")
	var item: Dictionary = chips.get("_items")[0]
	assert_eq(item["name"], "Armor Gloves")
	assert_eq(item["family"], "", "Armor Gloves is never the weapon family.")
	assert_true(item["worn"])
	assert_same(item["icon"], Wearables.icon(&"w2_wear_t1_gloves", 1, &"gloves"))


func test_pack_toggle_keeps_the_menu_and_batch_rows_match_inspection() -> void:
	var runtime := _with_three_wands()
	await _open(runtime)
	var opener := _main.find_child("MenuInventory", true, false)
	await _press("MenuInventory")
	assert_same(_main.find_child("MenuInventory", true, false), opener, "Opening mounts only the Pack.")
	assert_not_null(_main.find_child("PackPopup", true, false))
	var batch := runtime.inspection_rows(["item_3", "item_4", "item_99"], &"char_1", true)
	assert_eq(batch.size(), 2, "Unowned ids are skipped.")
	for id: String in batch:
		assert_eq(batch[id], runtime.inspect_item(StringName(id), &"char_1", true), id)
	await _press("PackClose")
	assert_same(_main.find_child("MenuInventory", true, false), opener, "Closing frees only the Pack.")
	assert_null(_main.find_child("PackPopup", true, false))


func test_compare_marker_never_shares_space_with_a_long_roll_line() -> void:
	await _open(_with_three_wands())
	await _press("MenuInventory")
	var pack: Node = _main.find_child("PackPopup", true, false)
	var view: RefCounted = pack.get_meta("pack_view")
	# Mock rows: only their length matters here.
	var rolls := [{"affix_id": "", "stat_id": "max_hp", "kind": "flat", "value": 19},
		{"affix_id": "", "stat_id": "magic_def", "kind": "flat", "value": 4}]
	var affixes := [{"affix_id": "extraordinary_warding", "stat_id": "projectile_speed", "kind": "percent_bps", "value": 250}]
	var row := {"item_instance_id": "item_1", "template_id": "w2_wear_t1_necklace", "slot_id": "necklace",
		"tier": 1, "quality_id": "silver", "main_rolls": rolls, "affixes": affixes}
	view.call("present", {"selected": row, "equipped": {}})
	var column: Label = view.get("selected_rolls")
	assert_string_contains(column.text, "Max HP: +19")
	for scale: float in [0.67, 1.0]:
		column.call("fit", scale)
		column.custom_minimum_size.x = 0.0
		column.size = Vector2(175.0, 600.0)
		await get_tree().process_frame
		var left: float = column.get_theme_stylebox(&"normal").content_margin_left
		var font := column.get_theme_font(&"font", &"Label")
		var previous := -1.0
		for index: int in 3:
			var marker: Rect2 = column.call("marker_rect", index)
			var block: Rect2 = column.call("row_rect", index)
			var line: String = column.call("row_line", index)
			assert_between(marker.position.x, float(column.get("row_icon")), left - marker.size.x)
			assert_gte(block.position.x, left, "Text starts after the marker gutter.")
			assert_lte(block.end.x, column.size.x, "Text stays inside the column.")
			assert_gt(block.position.y, previous, "Wrapped rows stack without overlap.")
			previous = block.end.y
			var needed := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, block.size.x,
				int(column.get("row_px")), -1, int(column.get("ROW_BREAKS")))
			assert_lte(needed.x, block.size.x + 0.5, "No word is cut off.")
		assert_eq(column.call("row_line", 0), "Max HP: +19")
		assert_eq(column.call("row_line", 1), "Magic Def: +4")
		assert_string_contains(column.tooltip_text, "Max HP: +19")
		assert_string_contains(column.tooltip_text, "Magic Def: +4")
		assert_false(column.tooltip_text.contains("#"))
		assert_string_contains(column.call("row_line", 2), "Extraordinary Warding · Projectile Speed: +")


func test_empty_comparison_side_shows_the_slot_glyph_not_a_weapon() -> void:
	await _open(_with_three_wands())
	await _press("MenuInventory")
	var view: RefCounted = _main.find_child("PackPopup", true, false).get_meta("pack_view")
	view.call("present", {"selected": {"item_instance_id": "item_1", "template_id": "w2_wear_t1_boots",
		"slot_id": "boots", "tier": 1, "quality_id": "bronze", "main_rolls": [], "affixes": []}, "equipped": {}})
	var column: Label = view.get("equipped_header")
	assert_eq(String(column.get("empty_slot")), "boots")
	assert_false((column.get("icon_node") as Control).visible, "No item icon stands in for an empty slot.")
	assert_true((view.get("selected_header").get("icon_node") as Control).visible)


func test_skill_rejection_is_written_for_the_player() -> void:
	await _open(_with_three_wands())
	_main.call("_on_rejected", 1, &"w2_weapon_active", ActionScheduler.QUEUE_FULL)
	var shown := String(_main.get("_feedback"))
	assert_string_contains(shown, "skill not added: another action is already queued.")
	assert_false(shown.contains("REJECTED"))
	_main.call("_on_rejected", 2, &"w2_weapon_active", &"stale_weapon_view")
	assert_string_contains(String(_main.get("_feedback")), "cannot be used right now.")


func test_equip_weapon_notice_is_gone_once_a_weapon_is_worn() -> void:
	const NOTICE := "equip a supplied Base trial weapon"
	if not _guard(V101W2PlaytestPolicy.SAVE_DIRECTORY):
		return
	var diag := ValidationResult.new()
	var runtime: V101ProfileRuntime = Fixture.make_legacy_w2(null, diag)
	assert_not_null(runtime, diag.summary())
	await _open(runtime)
	# The first launch reports the new save; the menu notice is what a relaunch shows.
	_main.free()
	runtime = Fixture.make_legacy_w2(null, diag)
	await _open(runtime)
	assert_string_contains((_main.get("_status") as Label).text, NOTICE)
	await _press("MenuInventory")
	var weapons: Array = runtime.menu_projection()["inventory"].filter(
		func(row: Dictionary) -> bool: return row["slot_id"] == "weapon")
	assert_false(weapons.is_empty())
	var id := String(weapons[0]["item_instance_id"])
	await _press("Item_" + id)
	await _press("Equip_" + id)
	_main.free()
	await _open(Fixture.make_legacy_w2(null, diag))
	assert_false((_main.get("_status") as Label).text.contains(NOTICE))


class ProductMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()


func test_rank_button_survives_every_pack_change_and_in_place_close() -> void:
	if not _guard(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		return
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	add_child(_main)
	await _settle()
	var runtime: V101ProfileRuntime = _main.get("v101_profile_runtime")
	var weapons: Array = runtime.menu_projection()["inventory"].filter(
		func(row: Dictionary) -> bool: return row["slot_id"] == "weapon").map(
		func(row: Dictionary) -> String: return String(row["item_instance_id"]))
	assert_gte(weapons.size(), 2)

	await _press("MenuInventory")
	await _press("Item_" + weapons[0])
	await _press("Equip_" + weapons[0])
	await _settle()
	assert_false(_rank_button().is_visible_in_tree(), "Unavailable while the Pack is open.")
	await _close_and_compare("equip")

	await _press("MenuInventory")
	await _press("Item_" + weapons[1])
	await _press("OpenPackSalvage")  # Bronze: one click.
	await _settle()
	assert_false(runtime.inventory_ids().has(StringName(weapons[1])), "Salvaged.")
	await _close_and_compare("salvage")

	await _press("MenuInventory")
	await _press("Slot_weapon")
	await _press("Unequip_weapon")
	await _settle()
	await _close_and_compare("unequip")


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _rank_button() -> Button:
	for node: Node in _main.find_children("OpenFirstAdvancement", "Button", true, false):
		if not node.is_queued_for_deletion():
			return node as Button
	return null


func _buttons() -> Array:
	var found: Array = []
	for node: Node in _main.find_children("*", "Button", true, false):
		var button := node as Button
		if (not button.is_queued_for_deletion() and button.is_visible_in_tree()
				and not String(button.name).begins_with("@")):
			found.append("%s:%s" % [button.name, button.disabled])
	found.sort()
	return found


func _close_and_compare(step: String) -> void:
	await _press("PackClose")
	await _settle()
	var button := _rank_button()
	assert_true(button != null and button.is_visible_in_tree() and not button.disabled,
		"Rank I is usable after %s." % step)
	var kept := _buttons()
	_main.call("_refresh", _main.call("_current_read_model"), true)
	await _settle()
	assert_eq(kept, _buttons(), "The kept menu matches a fresh one after %s." % step)
