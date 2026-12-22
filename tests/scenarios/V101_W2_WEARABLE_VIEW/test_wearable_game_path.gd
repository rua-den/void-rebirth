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
