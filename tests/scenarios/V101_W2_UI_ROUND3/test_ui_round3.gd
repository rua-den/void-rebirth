extends GutTest
## Rendered-playtest UI defects, round 3: player-facing names, keyboard walk of the Pack,
## loadout rejections, the found-item card, locked Rank I, debug captions and message expiry.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const Fixture = preload("res://tests/support/v101_mvp_scene_fixture.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const Chips = preload("res://game/presentation/hud/toast_chips.gd")
const Strip = preload("res://game/presentation/hud/toast_strip.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const ClassPicker = preload("res://game/presentation/screens/classes/class_picker.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const LoopPanel = preload("res://game/presentation/hud/loop_panel.gd")
const UiMotion = preload("res://game/presentation/ui/shared/ui_motion.gd")
const DIR := "user://saves_v101/w2_ui_round3_test/"
const ARROWS: Array[Key] = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]

var _main: Control
var _view: SubViewport
var _quit_policy: bool
var _catalog: Dictionary
var _store: ProfileSaveStore
## Product save directory this test found empty and may therefore clean.
var _owned := ""


class DebugMain extends "res://tests/support/v101_mvp_scene_fixture.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray(["--debug-hud"])


class ProductMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()


func before_each() -> void:
	_quit_policy = get_tree().auto_accept_quit
	DirAccess.make_dir_recursive_absolute(DIR)
	_clear()
	_catalog = V101W1BattleContent.item_catalog()
	# Test-only affix, as in the wearable view tests: an admitted bronze wand needs one.
	var wand: V101ItemTemplate = _catalog[&"w1_starter_wand"]
	wand.affix_rules.append(ItemRollRule.create(&"bronze", &"test_vitality", StatRegistry.MAX_HP,
		StatRegistry.PERCENT_BPS, 350, 350))
	var diag := ValidationResult.new()
	_store = ProfileSaveStore.create_v101(_catalog, diag, DIR)
	assert_not_null(_store, diag.summary())


func after_each() -> void:
	if is_instance_valid(_main):
		_main.free()
	if is_instance_valid(_view):
		_view.free()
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


## Adds `count` test wands to the Pack of the disposable profile and reopens it.
func _with_wands(count: int) -> V101ProfileRuntime:
	var runtime := _runtime()
	var diag := ValidationResult.new()
	var profile := runtime.snapshot()
	var owner := V101ItemWireCodec.decode(profile, _catalog, diag)
	for index: int in count:
		owner = owner.stage_admit(&"char_1", &"w1_starter_wand", &"bronze",
			V101W1BattleContent.starter_main_rolls(&"wand"),
			[ItemRolledValue.create(&"test_vitality", StatRegistry.MAX_HP, StatRegistry.PERCENT_BPS, 350)], diag)
		assert_not_null(owner, diag.summary())
	profile.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	profile["characters"]["char_1"].merge(V101ItemWireCodec.encode_location(owner, &"char_1"), true)
	assert_true(_store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	return _runtime()


func _open(runtime: V101ProfileRuntime, script: Script = Fixture) -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	add_child(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(script)
	assert_true(bool(_main.call("inject_fixture", null, runtime)))
	_view.add_child(_main)
	await _settle()


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _node(id: String) -> Control:
	for node: Node in _main.find_children(id, "Control", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _press(id: String) -> void:
	var button := _node(id) as Button
	assert_not_null(button, id)
	if button != null:
		button.pressed.emit()
	await _settle()


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_view.push_input(event)
	await get_tree().process_frame


func _focused() -> String:
	var focus := _view.gui_get_focus_owner()
	return String(focus.name) if focus != null else ""


func _walk(from: String, keys: Array) -> String:
	_node(from).grab_focus()
	await get_tree().process_frame
	for code: Key in keys:
		await _key(code)
	return _focused()


func test_every_live_template_has_a_player_name() -> void:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var expected := String(family).capitalize()
		assert_eq(ItemNames.of(String(V101W2TrialWeaponDefinitions.schema2_template_id(family))), expected)
		assert_eq(ItemNames.of("w2_trial_" + String(family)), expected)
		assert_eq(FxLayer.humanize(String(V101W2TrialWeaponDefinitions.schema2_template_id(family))), expected)
	for slot: StringName in V101W2WearableVisuals.SLOTS:
		assert_eq(ItemNames.of(String(V101W2WearableVisuals.template_id(slot))), V101W2WearableVisuals.NAMES[slot])
	var catalog := V101W1BattleContent.item_catalog()
	for id: StringName in catalog:
		var shown := ItemNames.of(String(id))
		assert_false(shown.contains("W1") or shown.contains("W2") or shown.contains("_"), shown)
	assert_eq(ItemNames.of("patched_hide"), "Patched Hide")
	assert_eq(ItemNames.of(""), "Item")


func test_arrow_keys_walk_the_grid_and_reach_every_control() -> void:
	await _open(_with_wands(14))
	await _press("MenuInventory")
	var cells: Array = _node("PackGrid").get_children().map(func(c: Node) -> String: return String(c.name))
	assert_gt(cells.size(), 12, "Three rows are needed.")
	assert_eq(await _walk(cells[0], [KEY_RIGHT]), cells[1])
	assert_eq(await _walk(cells[1], [KEY_LEFT]), cells[0])
	assert_eq(await _walk(cells[0], [KEY_LEFT]), cells[0], "The left edge keeps the focus.")
	assert_eq(await _walk(cells[1], [KEY_DOWN]), cells[7])
	assert_eq(await _walk(cells[7], [KEY_UP]), cells[1])
	assert_eq(await _walk(cells[0], [KEY_UP]), "PackClose")
	assert_eq(await _walk(cells[11], [KEY_DOWN]), cells[cells.size() - 1], "A short last row is still reached.")
	assert_true((await _walk(cells[5], [KEY_RIGHT])).begins_with("Equip_"), "Right edge leads to the actions.")
	_node(cells[3]).grab_focus()
	await _key(KEY_ENTER)
	var view: RefCounted = _node("PackPopup").get_meta("pack_view")
	assert_eq(view.get("selected_id"), String(cells[3]).trim_prefix("Item_"), "Enter selects.")

	# Breadth-first over real key events: everything must be reachable from one cell.
	var seen := {cells[0]: true}
	var queue: Array = [cells[0]]
	while not queue.is_empty():
		var from: String = queue.pop_front()
		for code: Key in ARROWS:
			if _node(from) == null:
				break
			var to: String = await _walk(from, [code])
			assert_ne(to, "", "%s + %d lost the focus" % [from, code])
			if not to.is_empty() and not seen.has(to):
				seen[to] = true
				queue.append(to)
	for id: String in cells:
		assert_true(seen.has(id), "reachable: " + id)
	for id: String in ["PackClose", "Inspect_item_1", "Unequip_weapon"]:
		if _node(id) != null:
			assert_true(seen.has(id), "reachable: " + id)
	assert_true(seen.keys().any(func(id: String) -> bool: return id.begins_with("Deposit_")), "Item actions.")


func test_full_pack_disables_unequip_with_a_reason() -> void:
	var runtime := _with_wands(1)
	await _open(runtime)
	await _press("MenuInventory")
	var first := String(_node("PackGrid").get_child(0).name)
	await _press(first)
	await _press("Equip_" + first.trim_prefix("Item_"))
	assert_false((_node("Unequip_weapon") as Button).disabled)
	_main.free()
	_view.free()
	await _open(_with_wands(V101ProfileItems.PACK_CAPACITY - _runtime().inventory_ids().size()))
	await _press("MenuInventory")
	var unequip := _node("Unequip_weapon") as Button
	assert_true(unequip.disabled)
	assert_eq(unequip.tooltip_text, "Pack is full. Free a slot to unequip.")
	assert_eq((_node("UnequipFullHint") as Label).text, "Pack is full. Free a slot to unequip.")


func test_loadout_stash_and_salvage_rejections_are_sentences() -> void:
	await _open(_runtime())
	for row: Array in [[&"equip", &"inventory_full"], [&"unequip", &"inventory_full"],
			[&"deposit", &"inventory_full"], [&"withdraw", &"loadout_scope_mismatch"],
			[&"equip", &"ineligible_item"], [&"unequip", &"profile_command_failed"],
			[&"request_pack_salvage", &"salvage_stale"], [&"confirm_pack_salvage", &"salvage_not_saved"]]:
		_main.call("_on_rejected", 1, row[0], row[1])
		var shown := String(_main.get("_feedback"))
		assert_false(shown.contains("REJECTED") or shown.contains("_") or shown.contains(String(row[0]).to_upper()), shown)
		assert_true(shown.ends_with("."), shown)


func test_found_and_lost_items_get_a_readable_card() -> void:
	var strip: Control = add_child_autofree(Strip.new())
	var size_before := strip.get_combined_minimum_size()
	var model := Chips.new()
	model.push_reward(0, 100, 100, {"id": "item_9", "family": "sword", "name": "Sword"}, 0, 0)
	model.resolve_qualities([{"item_instance_id": "item_9", "quality_id": "silver"}])
	strip.call("show_chips", model.view(1), model.plain_text(), 1.0)
	var card: Control = strip.find_child("ItemCard", false, false)
	assert_true(card.visible)
	assert_eq((card.find_children("*", "Label", true, false)[0] as Label).text, "Sword")
	assert_eq((card.find_children("*", "Label", true, false)[1] as Label).text, "Found · Silver")
	assert_eq((card.find_children("*", "Label", true, false)[0] as Label).get_theme_color("font_color"),
		GearIcon.QUALITY_TINTS["silver"])
	assert_not_null((card.find_children("*", "TextureRect", true, false)[0] as TextureRect).texture)
	assert_eq(strip.get_combined_minimum_size(), size_before, "The footer slot keeps its size.")
	model.push_reward(10000, 100, 100, {"id": "x", "family": "wand", "name": "Wand"}, 0, 0, Chips.WARN_FULL)
	assert_eq(model.view(10001)["card"]["name"], "Wand")
	assert_eq(model.view(10001)["card"]["line"], "Pack full, lost")
	assert_false(model.view(10001).has("item0"), "A lost item is never listed as found.")
	model.push_reward(20000, 100, 100, {}, 0, 0, Chips.WARN_FULL)
	# Only the first loss of a full Pack gets a card; later ones are counted.
	assert_false(model.view(20001).has("card"))
	assert_eq(model.pack_loss_text(), "Pack full  ·  2 items lost")
	strip.call("show_text", "Paused")
	assert_false(card.visible)


func test_locked_rank_button_is_secondary_and_unlocked_keeps_the_full_style() -> void:
	var widgets := Widgets.new()
	var locked: Button = autofree(widgets._button("CHOOSE RANK I CLASS", func() -> void: pass))
	MenuScreen.style_rank_button(locked, widgets, {"level": 3, "rank_id": "base"})
	assert_not_null(locked.find_child("RankRequirement", false, false))
	assert_not_null(locked.icon)
	assert_false(locked.disabled, "Still reachable.")
	var open: Button = autofree(widgets._button("CHOOSE RANK I CLASS", func() -> void: pass))
	MenuScreen.style_rank_button(open, widgets, {"level": 30, "rank_id": "base",
		"foundation_state": "durable_clear", "rank1_gate_met": true})
	assert_null(open.find_child("RankRequirement", false, false))
	assert_null(open.icon)


func test_model_message_expires_and_empty_gear_tiles_show_slot_glyphs() -> void:
	await _open(_with_wands(1))
	assert_not_null(_main.find_child("EmptySlotGlyph", true, false))
	await _press("MenuInventory")
	var first := String(_node("PackGrid").get_child(0).name)
	await _press(first)
	await _press("Equip_" + first.trim_prefix("Item_"))
	var status := _main.get("_status") as Label
	assert_eq(status.text, "Equipment updated")
	_main.set("_feedback_expires_msec", 0)
	_main.call("_process", 0.0)
	assert_eq(status.text, "", "The expired message does not come back from the model.")
	var copy := _node("PackGrid")
	if copy != null and copy.get_child_count() > 0:
		var cell := copy.get_child(0) as Control
		var label := cell.find_child("ItemCopyNumber", false, false) as Control
		assert_lte(label.position.y + label.size.y, cell.size.y - 5.0, "#N stays inside the selected frame.")


func test_debug_captions_are_hidden_in_normal_play_and_shown_with_the_flag() -> void:
	if not _guard(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		return
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	add_child(_main)
	await _settle()
	var marker := _node("W2PlaytestNotice")
	assert_not_null(marker)
	assert_false(marker.visible)
	var rank := _node("OpenFirstAdvancement") as Button
	assert_not_null(rank.find_child("RankRequirement", false, false), "A fresh profile is locked.")
	assert_eq(_main.call("_debug_labels"), false)
	var debug: Control = autofree(DebugMain.new())
	assert_eq(debug.call("_debug_labels"), true)


func test_refused_drop_card_names_the_lost_item() -> void:
	await _open(_runtime())
	var chips: RefCounted = _main.get("_toast_chips")
	for row: Array in [["w2_trial_v2_wand", "Wand"], ["w2_wear_t1_gloves", "Armor Gloves"]]:
		chips.call("clear")
		_main.call("_toast_reward", {"type": "enemy_reward", "exp": 100, "exp_scale": 100,
			"loot_template_id": row[0], "loot_rejection_reason": String(V101ProfileItems.CODE_FULL)}, "rejected")
		var view: Dictionary = chips.call("view", Time.get_ticks_msec())
		assert_eq(view["card"]["name"], row[1])
		assert_eq(view["card"]["line"], "Pack full, lost")
		assert_false(view.has("item0"), "A lost item is never listed as found.")
	assert_same(chips.call("view", Time.get_ticks_msec())["card"]["texture"],
		V101W2WearableVisuals.icon(&"w2_wear_t1_gloves", 1, &"gloves"))


func test_a_full_pack_shows_one_card_then_a_counting_note_until_there_is_room() -> void:
	await _open(_runtime())
	var chips: RefCounted = _main.get("_toast_chips")
	var strip: Control = _main.get("_toast_strip")
	var full: Dictionary = (_main.get("_last_model") as Dictionary).duplicate()
	var rows: Array = []
	for index: int in V101ProfileItems.PACK_CAPACITY:
		rows.append({"item_instance_id": "filler_%d" % index})
	full["inventory"] = rows
	full["app_state"] = "RUNNING"
	_main.set("_last_model", full)
	var lose := func() -> void:
		_main.call("_set_feedback", "LOOT", true) # As the reward event does: chips, not a text line.
		_main.call("_toast_reward", {"type": "enemy_reward", "exp": 100, "exp_scale": 100,
			"loot_template_id": "w2_trial_v2_wand", "loot_rejection_reason": String(V101ProfileItems.CODE_FULL)}, "rejected")
		await get_tree().process_frame
	var card: Control = strip.find_child("ItemCard", false, false)
	var note: Control = strip.find_child("PackLoss", false, false)
	var note_text := note.get_child(0) as Label
	await lose.call()
	assert_true(card.is_visible_in_tree(), "The first loss is prominent.")
	assert_eq((card.find_children("*", "Label", true, false)[0] as Label).text, "Wand")
	assert_false(note.visible, "One announcement.")
	assert_false(strip.slot_shown("warn"))
	await lose.call()
	await lose.call()
	assert_true(note.is_visible_in_tree())
	assert_eq(note_text.text, "Pack full  ·  3 items lost")
	_main.call("_set_feedback", "Speed set to ×2")
	await get_tree().process_frame
	assert_true(note.is_visible_in_tree(), "A plain message never hides the loss.")
	# Past the card's hold time another loss brings no new card.
	chips.set("_full_msec", -100000)
	await lose.call()
	assert_false(card.visible)
	assert_eq(note_text.text, "Pack full  ·  4 items lost")
	var room := full.duplicate()
	room["inventory"] = rows.slice(1)
	_main.call("_note_pack_room", room)
	_main.call("_update_status", room)
	await get_tree().process_frame
	assert_false(note.visible)
	_main.set("_last_model", full)
	await lose.call()
	assert_true(card.visible, "With room again, the next full Pack is announced again.")


## The read model of a running farm whose Pack is full.
func _full_pack_model() -> Dictionary:
	var full: Dictionary = (_main.get("_last_model") as Dictionary).duplicate()
	var rows: Array = []
	for index: int in V101ProfileItems.PACK_CAPACITY:
		rows.append({"item_instance_id": "filler_%d" % index})
	full["inventory"] = rows
	full["app_state"] = "RUNNING"
	full["w2_reward_mode"] = "approved_trial"
	full["save_notice"] = ""
	_main.set("_last_model", full)
	return full


func _refuse(template: String, wallet: Dictionary = {}) -> void:
	_main.call("_set_feedback", "LOOT", true)
	_main.call("_toast_reward", {"type": "enemy_reward", "exp": 100, "exp_scale": 100,
		"loot_template_id": template, "loot_rejection_reason": String(V101ProfileItems.CODE_FULL),
		"wallet_credit": wallet}, "rejected")
	await get_tree().process_frame


func _card_texts(card: Control) -> Array:
	var labels := card.find_children("*", "Label", true, false)
	return [(labels[0] as Label).text, (labels[1] as Label).text]


func test_the_first_item_lost_under_a_save_notice_is_named_once_when_it_ends() -> void:
	await _open(_runtime())
	var chips: RefCounted = _main.get("_toast_chips")
	var strip: Control = _main.get("_toast_strip")
	var card: Control = strip.find_child("ItemCard", false, false)
	var full := _full_pack_model()
	var clean := full.duplicate()
	full["save_notice"] = "Save failed: disk"
	await _refuse("w2_trial_v2_wand")
	await _refuse("w2_wear_t1_gloves")
	assert_false(card.visible, "The save notice owns the slot.")
	# The notice outlives the card's hold time and the reward feedback.
	chips.set("_full_msec", -100000)
	chips.set("_first_msec", -100000)
	chips.set("_last_msec", -100000)
	_main.set("_feedback", "")
	_main.set("_last_model", clean)
	_main.call("_update_status", clean)
	await get_tree().process_frame
	assert_true(card.is_visible_in_tree(), "Named as soon as the notice ends.")
	if card.visible:
		assert_eq(_card_texts(card), ["Wand", "Pack full, lost"], "The first lost item, not the latest.")
	assert_eq((strip.find_child("PackLoss", false, false).get_child(0) as Label).text, "Pack full  ·  2 items lost")
	chips.set("_full_msec", -100000)
	await _refuse("w2_wear_t1_gloves")
	_main.call("_update_status", clean)
	await get_tree().process_frame
	assert_false(card.visible, "Named once only.")


## The notice clears late, while the reward feedback is still live and about to expire: the named
## card must get its full reading time, not what is left of the old message.
func test_a_released_loss_renews_the_live_reward_feedback() -> void:
	await _open(_runtime())
	var card: Control = (_main.get("_toast_strip") as Control).find_child("ItemCard", false, false)
	var full := _full_pack_model()
	var clean := full.duplicate()
	full["save_notice"] = "Save failed: disk"
	await _refuse("w2_trial_v2_wand")
	var released := Time.get_ticks_msec()
	_main.set("_feedback_expires_msec", released + 500)
	_main.set("_last_model", clean)
	_main.call("_update_status", clean)
	assert_true(card.visible)
	assert_gte(int(_main.get("_feedback_expires_msec")), released + 4000)


func test_a_held_loss_does_not_survive_a_character_switch() -> void:
	await _open(_runtime())
	var chips: RefCounted = _main.get("_toast_chips")
	var card: Control = (_main.get("_toast_strip") as Control).find_child("ItemCard", false, false)
	var full := _full_pack_model()
	var other := full.duplicate()
	other["selected_character_id"] = "char_2"
	full["save_notice"] = "Save failed: disk"
	await _refuse("w2_trial_v2_wand")
	_main.call("_note_pack_room", other)
	_main.set("_feedback", "")
	_main.set("_last_model", other)
	_main.call("_update_status", other)
	await get_tree().process_frame
	assert_false(card.visible, "The other character lost nothing.")
	assert_eq(int(chips.call("lost_count")), 0)
	assert_false(bool(chips.call("release_loss", Time.get_ticks_msec())))


func test_wallet_max_and_a_full_pack_are_both_visible() -> void:
	await _open(_runtime())
	var strip: Control = _main.get("_toast_strip")
	var card: Control = strip.find_child("ItemCard", false, false)
	var note: Control = strip.find_child("PackLoss", false, false)
	_full_pack_model()
	var capped := {"gold": 0, "cogs": 1, "capped_gold": 3, "capped_cogs": 0}
	await _refuse("w2_trial_v2_wand", capped)
	assert_true(card.is_visible_in_tree())
	assert_true(strip.slot_shown("warn"), "The wallet limit stands beside the loss card.")
	assert_eq(strip.slot_text("warn"), "Wallet max")
	await _refuse("w2_trial_v2_wand", capped)
	await _refuse("w2_trial_v2_wand")
	assert_true(note.is_visible_in_tree())
	assert_eq(strip.slot_text("warn"), "Wallet max", "A later refusal without currency keeps it.")


func test_class_caption_never_shows_an_internal_character_id() -> void:
	var panel: VBoxContainer = add_child_autofree(VBoxContainer.new())
	var rows: Array = [{"character_id": "char_1", "class_id": "base", "level": 1, "selected": true, "ready": true},
		{"character_id": "char_2", "class_id": "base", "level": 4, "selected": false, "ready": true}]
	ClassPicker.add_choices(panel, {"v101": true, "available_characters": rows}, true, Widgets.new(),
		func(_id: StringName) -> void: pass)
	var second := panel.find_child("Select_char_2", true, false) as Button
	assert_eq(second.text, "BASE  Character 2")


func _expire_feedback() -> void:
	_main.set("_feedback_expires_msec", 0)
	_main.call("_process", 0.0)


func _model_says(message: String) -> void:
	(_main.get("_game") as MvpGame).last_message = message
	_main.call("_refresh", _main.call("_current_read_model"))


func test_guidance_and_defeat_text_survive_an_unrelated_feedback_expiry() -> void:
	await _open(_with_wands(1))
	var status := _main.get("_status") as Label
	# Unarmed menu: the real start guidance.
	_main.call("_refresh", _main.call("_current_read_model"), true)
	var guidance := status.text
	assert_string_contains(guidance, "Open Pack and equip")
	_main.call("_set_feedback", "Speed set to ×2")
	_expire_feedback()
	assert_eq(status.text, guidance)
	# Armed, so the menu shows whatever the facade last said.
	await _press("MenuInventory")
	var cell := String(_node("PackGrid").get_child(0).name)
	await _press(cell)
	await _press("Equip_" + cell.trim_prefix("Item_"))
	_expire_feedback()
	for lasting: String in ["Open Pack and equip a supplied Base trial weapon.",
			"Select an existing Base character.", "Run failed. Press RETRY, or Return to menu."]:
		_model_says(lasting)
		_main.call("_set_feedback", "Speed set to ×2")
		_expire_feedback()
		assert_eq(status.text, lasting)


func test_equipment_updated_expires_each_time_it_happens() -> void:
	await _open(_with_wands(2))
	await _press("MenuInventory")
	var status := _main.get("_status") as Label
	for turn: int in 2:
		var cell := String(_node("PackGrid").get_child(turn).name)
		await _press(cell)
		await _press("Equip_" + cell.trim_prefix("Item_"))
		assert_eq(status.text, "Equipment updated", "equip %d" % turn)
		_expire_feedback()
		assert_eq(status.text, "", "expiry %d" % turn)


## A running farm with the advance banner up, fed through the shell's own state path.
func _banner_model(overrides: Dictionary = {}) -> Dictionary:
	var model: Dictionary = (_main.get("_last_model") as Dictionary).duplicate(true)
	model.merge({"app_state": "RUNNING", "run_mode": "FARM", "farm_cycle": 1, "wave": 15, "wave_total": 21,
		"run_phase": "WAVE", "generation": 3, "attempt_id": 1, "player": {"hp": 1000, "max_hp": 1200},
		"stats": {"physical_atk": 353, "magic_atk": 107, "physical_def": 70, "magic_def": 1},
		"loop": {"mode": "ADVANCE_BANNER", "target_name": "Bone Quarry", "banner_ticks_left": 180,
			"go_requested": false, "go_available": true, "scope": {}, "death_streak": 0,
			"settings": {"auto_advance": true, "auto_retry": true, "retry_limit": 2,
				"fallback_mode": "best_farm", "resume_on_launch": false}}}, true)
	model.merge(overrides, true)
	return model


func test_notices_keep_their_own_row_at_both_resolutions() -> void:
	await _open(_runtime())
	for pixels: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		# The shipped stretch mode: a 1920x1080 canvas rendered at the window's pixel size.
		_view.size = pixels
		_view.size_2d_override = Vector2i(1920, 1080)
		_view.size_2d_override_stretch = true
		_main.call("_on_state_changed", _banner_model())
		await _settle()
		var strip := _node("LoopStrip").get_global_rect()
		var row := _node("HudStatusRow").get_global_rect()
		assert_true(row.grow(1.0).encloses(strip), "%s strip %s in row %s" % [pixels, strip, row])
		for id: String in ["PlayerPlate", "WavePlate", "InventoryPlate"]:
			assert_false(strip.intersects(_node(id).get_global_rect()), id)
		var fight: Rect2 = (_main.get("_content") as Control).get_global_rect()
		assert_false(strip.intersects(fight), "never over the fight zone")
		assert_true(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(strip))
		for id: String in ["LoopGo", "LoopStay"]:
			var button := _node(id) as Button
			assert_gte(button.size.y, 44.0, id + " is a full-size target")
			button.grab_focus()
			assert_true(button.has_focus(), id)


func test_low_hp_vignette_follows_health_and_stays_under_the_hud() -> void:
	await _open(_runtime())
	var vignette := _node("LowHpVignette") if _node("LowHpVignette") != null else _main.get("_low_hp") as Control
	_main.call("_on_state_changed", _banner_model())
	await _settle()
	assert_false(vignette.visible)
	_main.call("_on_state_changed", _banner_model({"player": {"hp": 100, "max_hp": 1200}}))
	await _settle()
	assert_true(vignette.visible)
	assert_eq(vignette.modulate.a, 1.0, "reduced effects shows it at once")
	assert_eq(vignette.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_lt(vignette.z_index, 400, "under the HUD")
	_main.call("_on_state_changed", _banner_model({"app_state": "MENU", "player": {}}))
	await _settle()
	assert_false(vignette.visible)


func test_player_ring_is_under_telegraphs_and_rim_only_over_a_boss() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	var support: GDScript = load("res://tests/unit/V04/enemy_test_support.gd")
	var player: CombatantSnapshot = support.actor(900, &"warrior", Vector2(10, 20), 100, 100)
	player.team = Combatant.Team.PLAYER
	var actors: Array[CombatantSnapshot] = [player]
	view.render(support.snapshot(actors, 1))
	var ring := view.get_node("PlayerGroundRing") as Node2D
	var rim := view.get_node("PlayerBossRim") as Node2D
	assert_true(ring.visible and ring.show_behind_parent)
	assert_lt(ring.get_index(), view.telegraph_layer().get_index())
	assert_eq(ring.position, Vector2(10, 20))
	assert_false(rim.visible)
	actors.append(support.actor(1, &"quarry_colossus", Vector2(0, 0), 100, 100))
	view.render(support.snapshot(actors, 2))
	assert_true(rim.visible)
	assert_lt(rim.get_index(), view.get_node("PlayerStickmanRig").get_index(), "behind the body")
	view.clear_presentation()
	assert_false(ring.visible or rim.visible)


func _pointer(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	_view.push_input(event)
	await get_tree().create_timer(0.2).timeout


func _mouse_left(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	_view.push_input(event)
	await get_tree().create_timer(0.2).timeout


## Real pointer events through the viewport, never a hand-emitted signal.
func _assert_pointer_tints(id: String) -> void:
	var button := _node(id) as Button
	assert_not_null(button, id)
	button.release_focus()
	var inside := button.get_global_rect().get_center()
	var outside := Vector2(4, 4)
	await _pointer(outside)
	assert_eq(button.self_modulate, Color.WHITE, id + " rest")
	await _pointer(inside)
	assert_eq(button.self_modulate, UiMotion.HOVER, id + " hovered")
	await _pointer(outside)
	assert_eq(button.self_modulate, Color.WHITE, id + " left")
	await _pointer(inside)
	await _mouse_left(inside, true)
	assert_eq(button.self_modulate, UiMotion.PRESS, id + " pressed")
	# Released away from the button, so no command fires.
	await _pointer(outside)
	await _mouse_left(outside, false)
	button.release_focus()
	await get_tree().create_timer(0.2).timeout
	assert_eq(button.self_modulate, Color.WHITE, id + " released outside")
	await _pointer(inside)
	button.disabled = true
	await get_tree().create_timer(0.2).timeout
	assert_eq(button.self_modulate, Color.WHITE, id + " disabled under the pointer")
	button.disabled = false
	await get_tree().create_timer(0.2).timeout
	assert_eq(button.self_modulate, UiMotion.HOVER, id + " enabled under the pointer")
	button.queue_free()
	await get_tree().create_timer(0.2).timeout
	assert_false(is_instance_valid(button), id + " freed while hovered")
	await _pointer(outside)


func test_hover_and_press_tints_follow_the_real_pointer() -> void:
	await _open(_runtime())
	var motion := UiMotion.reduced
	for reduced: bool in [false, true]:
		UiMotion.reduced = reduced
		await _assert_pointer_tints("OpenSkillTree" if not reduced else "MenuInventory")
	UiMotion.reduced = motion
	_main.set_process(false)
	_main.call("_on_state_changed", _banner_model())
	await _settle()
	await _assert_pointer_tints("CombatInventory")


func _player_snapshot_at(at: Vector2, tick: int) -> SimulationSnapshot:
	var support: GDScript = load("res://tests/unit/V04/enemy_test_support.gd")
	var player: CombatantSnapshot = support.actor(900, &"warrior", at, 100, 100)
	player.team = Combatant.Team.PLAYER
	var actors: Array[CombatantSnapshot] = [player]
	return support.snapshot(actors, tick)


func test_reward_labels_of_a_player_at_the_top_edge_stay_below_the_ceiling() -> void:
	var view := ArenaView.new()
	add_child_autofree(view)
	view.render(_player_snapshot_at(Vector2(0, -view.arena.half_extents.y), 1))
	view.apply_published_event({"type": "enemy_reward", "session_generation": 3, "attempt_id": 1,
		"character_id": "char_1", "spawn_id": "top", "exp": 100, "exp_scale": 100,
		"loot_status": "admitted", "loot_template_id": "w1_cap"})
	var fx := view.fx_layer()
	var labels := fx.live_effects().filter(func(row: Dictionary) -> bool: return not String(row["text"]).is_empty())
	assert_eq(labels.size(), 2)
	for row: Dictionary in labels:
		assert_gte((row["pos"] as Vector2).y, fx.text_ceiling - 0.5, String(row["text"]))


func _background_alpha(id: String, slot: String) -> float:
	return (_node(id).get_theme_stylebox(slot) as StyleBoxFlat).bg_color.a


## Opacity the words are actually drawn with: every modulate on the way up, times the font colour.
func _text_alpha(id: String) -> float:
	var control := _node(id)
	var alpha: float = control.get_theme_color("font_color").a * control.self_modulate.a
	var item: Node = control
	while item is CanvasItem:
		alpha *= (item as CanvasItem).modulate.a
		item = item.get_parent()
	return alpha


func _open_banner() -> ArenaView:
	await _open(_runtime())
	_main.set_process(false)
	(_main.get("_game") as MvpGame).clock().set_process(false)
	_main.call("_on_state_changed", _banner_model())
	await _settle()
	return _main.get("_arena_view")


func test_only_the_notice_backgrounds_fade_while_the_player_is_behind_them() -> void:
	var view: ArenaView = await _open_banner()
	var boxes := {"LoopStrip": "panel", "LoopGo": "normal", "LoopStay": "normal"}
	var full := {}
	view.render(_player_snapshot_at(Vector2.ZERO, 1))
	await _settle()
	for id: String in boxes:
		full[id] = _background_alpha(id, boxes[id])
	view.render(_player_snapshot_at(Vector2(0, -view.arena.half_extents.y), 2))
	await _settle()
	var strip := _node("LoopStrip").get_global_rect()
	var body := view.player_canvas_rect()
	assert_true(body.intersects(strip), "top edge body %s reaches the strip %s" % [body, strip])
	for id: String in boxes:
		assert_almost_eq(_background_alpha(id, boxes[id]), full[id] * LoopPanel.YIELD_BACKGROUND, 0.001, id)
	for id: String in ["LoopStatus", "LoopGo", "LoopStay"]:
		assert_almost_eq(_text_alpha(id), 1.0, 0.001, id + " text stays opaque")
		assert_gt(_node(id).get_theme_constant("outline_size"), 0, id)
	assert_eq(_node("LoopStatus").get_theme_color("font_color"), VoidTokens.GOLD_BRIGHT, "bright alert words")
	var pressed: Array[bool] = []
	(_main.get("_loop_panel") as LoopPanel).go_pressed.connect(func(_scope: Dictionary) -> void: pressed.append(true))
	var go := _node("LoopGo") as Button
	assert_false(go.disabled)
	var at := go.get_global_rect().get_center()
	await _pointer(at)
	await _mouse_left(at, true)
	await _mouse_left(at, false)
	assert_eq(pressed.size(), 1, "a faded button still clicks")
	_main.call("_on_state_changed", _banner_model())
	view.render(_player_snapshot_at(Vector2.ZERO, 3))
	await _settle()
	for id: String in boxes:
		assert_almost_eq(_background_alpha(id, boxes[id]), full[id], 0.001, id + " restored")


func test_a_dead_player_does_not_dim_the_notice() -> void:
	var view: ArenaView = await _open_banner()
	var top := Vector2(0, -view.arena.half_extents.y)
	view.render(_player_snapshot_at(top, 1))
	await _settle()
	var full := (_main.get("_loop_panel") as LoopPanel)
	assert_true(view.player_canvas_rect().has_area())
	var rig: Node = view.get_node("PlayerStickmanRig")
	rig.call("play_death", rig.get("actor_ref"))
	await _settle()
	assert_true(bool(rig.call("is_dead")))
	assert_false(view.player_canvas_rect().has_area())
	assert_false(bool(full.get("_yielding")))


func test_a_rebuild_keeps_a_milestone_flash() -> void:
	await _open(_runtime())
	_main.set_process(false)
	(_main.get("_game") as MvpGame).clock().set_process(false)
	_main.call("_on_state_changed", _banner_model({"level": 4}))
	await _settle()
	var up := _banner_model({"level": 5})
	_main.call("_on_state_changed", up)
	_main.call("_refresh", up, true)
	await _settle()
	var plate: Node = (_main.get("_hud_controls") as Dictionary)["player_plate"]
	assert_gt(float(plate.call("pulse_strength")), 0.0, "a level up survives the rebuild")


func test_world_cards_show_saved_area_progress_through_the_real_screen() -> void:
	if not _guard(V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY):
		return
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	add_child(_main)
	await _settle()
	var runtime: V101ProfileRuntime = _main.get("v101_profile_runtime")
	var store: ProfileSaveStore = runtime.bound_store()
	store.wait_async()
	var profile := runtime.snapshot()
	var character := String(runtime.selected_id())
	profile["characters"][character]["world_progress"]["areas"]["area_01"]["next_wave"] = 7
	assert_true(store.save_snapshot(SaveSnapshot.create(profile)).succeeded())
	_main.set("_quit_checkpointed", true)
	_main.free()
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	add_child(_main)
	await _settle()
	var facts := _node("AreaFacts") as Label
	assert_not_null(facts)
	assert_string_contains(facts.text, "NEXT WAVE 7 / 30")


func test_the_right_column_fits_with_a_bounties_button_in_its_slot() -> void:
	await _open(_runtime())
	var slot := _node("BountiesSlot")
	var height: float = _node("OpenSkillTree").size.y
	var button := Widgets.new()._button("BOUNTIES  ·  2 CHESTS", func() -> void: pass)
	button.name = "OpenBounties"
	button.icon = Widgets.icon("chest")
	button.add_theme_constant_override("icon_max_width", 26)
	slot.add_child(button)
	await _settle()
	assert_true(slot.visible, "a filled slot shows itself")
	assert_eq(button.size.y, height, "the same size as its neighbours")
	var canvas := Rect2(Vector2.ZERO, Vector2(1920, 1080))
	var column := slot.get_parent() as Control
	assert_true(canvas.encloses(button.get_global_rect()))
	assert_lte(button.get_global_rect().end.y, column.get_global_rect().end.y + 0.5, "inside its column")
	assert_lte(column.get_global_rect().end.y, (_main.get("_footer") as Control).get_global_rect().position.y,
		"the column does not reach the footer")
	assert_gte(_node("HeroStage").size.y, 150.0)


func test_a_menu_slot_follows_its_visible_children() -> void:
	await _open(_runtime())
	var slot := _node("BountiesSlot")
	var first := Button.new()
	var second := Button.new()
	assert_false(slot.visible)
	slot.add_child(first)
	slot.add_child(second)
	assert_true(slot.visible)
	first.hide()
	assert_true(slot.visible, "one visible child is enough")
	second.hide()
	assert_false(slot.visible)
	second.show()
	assert_true(slot.visible)
	slot.remove_child(second)
	assert_false(slot.visible, "only the hidden one is left")
	first.show()
	assert_true(slot.visible)
	first.queue_free()
	await _settle()
	assert_false(slot.visible)
	second.free()


func test_reduced_effects_shows_panels_at_once() -> void:
	var motion := UiMotion.reduced
	var panel := Control.new()
	add_child_autofree(panel)
	UiMotion.reduced = true
	UiMotion.fade_in(panel)
	assert_eq(panel.modulate.a, 1.0)
	UiMotion.reduced = false
	UiMotion.fade_in(panel)
	assert_eq(panel.modulate.a, 0.0, "otherwise it fades")
	UiMotion.reduced = motion
