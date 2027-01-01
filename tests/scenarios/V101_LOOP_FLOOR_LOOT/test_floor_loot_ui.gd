extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## The player's side of floor loot and in-run salvage: the real product scene on the real save,
## driven by pointer events at 1280x720 and 1920x1080. Only enemy and player deaths are forced.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")
const FloorLootLayer := preload("res://game/presentation/hud/floor_loot_layer.gd")
const ToastChips := preload("res://game/presentation/hud/toast_chips.gd")
const PACK := V101ProfileItems.PACK_CAPACITY
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]

var _main: Control
var _view: SubViewport
var _game: MvpGame
var _quit_policy: bool


class ProductMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()


func before_each() -> void:
	super.before_each()
	_quit_policy = get_tree().auto_accept_quit


func after_each() -> void:
	_shut()
	get_tree().auto_accept_quit = _quit_policy
	super.after_each()


func _shut() -> void:
	if not is_instance_valid(_view):
		return
	var game: MvpGame = _main.get("_game")
	_view.free()
	game.profile_store.wait_async()
	game.session.dispose()


## Stores a Pack of `count` trial items (and a Silver one from a seeded chest when asked), then
## opens the product scene on that save and starts the run from its menu button.
func _launch(size: Vector2i, count: int = PACK, silver: bool = false, level: int = 1,
		edit: Callable = Callable()) -> StringName:
	var silver_id := &""
	var game: MvpGame
	if silver:
		game = _boot(1, func(row: Dictionary) -> void:
			row["loop"]["bounties"].merge({"chest_queue": [{"chest_id": "chest_1", "band": 1, "source": "bounty"}],
				"chest_serial": 1}, true))
		assert_true(game.bounty_command(&"open_chest", "chest_1", game._v101.selected_id(),
			game._v101.revision()).accepted)
		silver_id = game._v101.inventory_ids().back()
		assert_eq(game._v101.item(silver_id).quality_id(), &"silver")
	else:
		game = _boot(level, edit)
	_fill(game, count)
	_close(game)
	_view = SubViewport.new()
	_view.size = size
	_view.size_2d_override = Vector2i(1920, 1080)
	_view.size_2d_override_stretch = true
	add_child(_view)
	_main = MAIN.instantiate() as Control
	_main.set_script(ProductMain)
	_view.add_child(_main)
	_game = _main.get("_game")
	_game.clock().set_process(false)
	await _settle()
	await _click("StartRun")
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	return silver_id


func _fill(game: MvpGame, count: int) -> void:
	var candidate := game._v101.snapshot()
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(candidate, game._v101._catalog, diag)
	var character := game._v101.selected_id()
	var model := items.item(&"item_2")
	while items.inventory(character).size() < count:
		items = items.stage_admit(character, model.template_id(), model.quality_id(),
			model.main_stats(), model.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate["characters"][String(character)].merge(V101ItemWireCodec.encode_location(items, character), true)
	var saved := game.profile_store.save_snapshot(SaveSnapshot.create(candidate))
	assert_true(saved.succeeded(), saved.diagnostics.summary())


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _floor() -> Array:
	return _game.get_read_model()["floor_loot"]


func _drop_to(count: int) -> void:
	assert_true(_win_until(_game, func() -> bool: return _floor().size() >= count, 40000),
		"%d floor drops" % count)
	await _settle()


func _control(name: String) -> Control:
	for node: Node in _main.find_children(name, "Control", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _tag(row: Dictionary) -> Button:
	return _control("FloorItem_%d" % row["floor_id"]) as Button


## A real pointer click through the viewport's input routing.
func _click(name: String, double: bool = false) -> void:
	var button := _control(name) as Button
	assert_not_null(button, name)
	if button == null:
		return
	assert_true(button.is_visible_in_tree() and not button.disabled, name + " can be clicked")
	await _tap(button.get_global_rect().get_center(), double)


func _tap(point: Vector2, double: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	_view.push_input(move, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		mouse.double_click = double and down
		_view.push_input(mouse, true)
		await get_tree().process_frame
	await _settle()


func _feedback() -> String:
	return String(_main.get("_feedback"))


func _pack_size() -> int:
	return _game._v101.inventory_ids().size()


func _bronze() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _game._v101.inventory_ids():
		if _game._v101.item(id).quality_id() == &"bronze":
			out.append(id)
	return out


func _assert_first_item_focused() -> void:
	var grid := _control("PackGrid")
	for cell: Control in grid.get_children():
		if not cell.has_meta("item_id"):
			continue
		var id := String(cell.get_meta("item_id"))
		var view: Object = (_main.get("_pack_popup") as Control).get_meta("pack_view")
		assert_true(_game._v101.inventory_ids().has(StringName(id)))
		assert_eq(String(view.get("selected_id")), id, "Inspect the first occupied cell after salvage.")
		assert_eq(_view.gui_get_focus_owner(), cell, "Keyboard focus must leave the destructive action.")
		return
	fail_test("Expected a surviving Pack item.")


## Every tag and the pick-up-all button: on screen, apart from each other and clear of the HUD.
func _check_layout(rows: Array) -> void:
	var screen := _main.get_viewport_rect()
	var content := _main.get("_content") as Control
	var hud: Array[Control] = []
	for name: String in ["PlayerPlate", "WavePlate", "InventoryPlate", "RunControls", "HudStatusRow"]:
		var part := _control(name)
		assert_not_null(part, name)
		if part != null:
			hud.append(part)
	hud.append(_main.get("_status_toast"))
	var strip := _main.get("_toast_strip") as Control
	var placed: Array[Control] = [_control("PickUpAllFloorLoot")]
	for row: Dictionary in rows:
		placed.append(_tag(row))
	for index: int in placed.size():
		var target := placed[index]
		assert_not_null(target)
		if target == null:
			continue
		var rect := target.get_global_rect()
		var label := "%s %s" % [target.name, rect]
		assert_true(target.is_visible_in_tree(), label)
		assert_true(screen.encloses(rect), label + " on screen")
		assert_true(content.get_global_rect().grow(0.5).encloses(rect), label + " in the arena zone")
		for part: Control in hud:
			assert_false(rect.intersects(part.get_global_rect()), "%s clear of %s" % [label, part.name])
		for area: Rect2 in preload("res://game/presentation/hud/toast_strip.gd").floating_rects():
			assert_false(rect.intersects(Rect2(area.position + strip.global_position, area.size)),
				label + " clear of the item card and the Pack note")
		for other: int in index:
			if placed[other] != null:
				assert_false(rect.intersects(placed[other].get_global_rect()), label + " clear of other tags")


func test_click_on_a_floor_item_picks_it_up_after_a_one_click_bronze_salvage() -> void:
	if not _guard():
		return
	await _launch(SIZES[0])
	assert_false((_main.get("_arena_view") as ArenaView).fx_layer().is_reduced(), "The live game.")
	assert_false((_main.get("_floor_loot") as Control).visible, "Nothing lies on the floor yet.")
	await _drop_to(1)
	var row: Dictionary = _floor()[0]
	assert_not_null(_tag(row))
	_check_layout(_floor())
	var layer := _main.get("_floor_loot") as FloorLootLayer
	for state in ["normal", "hover", "pressed"]:
		assert_true(_tag(row).get_theme_stylebox(state) is StyleBoxEmpty)
	layer.set_show_drops(false)
	assert_false(_tag(row).is_visible_in_tree())
	assert_true(_control("PickUpAllFloorLoot").is_visible_in_tree())
	layer.set_show_drops(true)
	assert_true(_tag(row).is_visible_in_tree())
	# Full Pack: the click says so and the drop stays.
	await _click("FloorItem_%d" % row["floor_id"])
	assert_eq(_feedback(), "Pack is full. Salvage an item, then pick it up.")
	assert_eq(_floor()[0]["floor_id"], row["floor_id"])
	assert_eq(_pack_size(), PACK)
	# One click salvages Bronze during the run, with no confirmation.
	var victim: StringName = _bronze()[0]
	var gold := _gold(_game)
	await _click("CombatInventory")
	await _click("Item_" + String(victim))
	assert_null(_control("PackSalvageConfirmation"))
	await _click("OpenPackSalvage")
	assert_null(_control("PackSalvageConfirmation"))
	assert_false(_game._v101.inventory_ids().has(victim))
	assert_eq(_pack_size(), PACK - 1)
	_assert_first_item_focused()
	assert_gte(_gold(_game), gold + 1)
	assert_string_contains(_feedback(), "+1 Gold, +1 Cogs")
	await _click("Slot_weapon")
	assert_true((_control("Unequip_weapon") as Button).disabled, "A live weapon can only be replaced.")
	await _click("PackClose")
	await _click("FloorItem_%d" % row["floor_id"])
	assert_eq(_pack_size(), PACK)
	assert_null(_tag(row), "A picked item leaves the floor.")
	assert_string_contains(_feedback(), "Picked up ")


## V101-D118: the art is painted in the arena under the actors, on the spot of its click target.
func test_the_floor_art_lies_under_the_actors_on_its_click_target() -> void:
	if not _guard():
		return
	await _launch(SIZES[1])
	await _drop_to(3)
	var arena := _main.get("_arena_view") as ArenaView
	var art := arena.ground_item_slot().get_node("FloorLootArt") as Node2D
	var items: Array = art.get("items")
	assert_eq(items.size(), 3)
	for item: Dictionary in items:
		var tag := _tag({"floor_id": item["floor_id"]})
		assert_null(tag.icon, "The tag above the actors paints nothing.")
		assert_almost_eq(art.get_global_transform() * (item["centre"] as Vector2),
			tag.get_global_rect().get_center(), Vector2.ONE * 0.5)
		assert_not_null(item["art"])
	var layer := _main.get("_floor_loot") as FloorLootLayer
	layer.set_show_drops(false)
	assert_eq((art.get("items") as Array).size(), 0, "Show floor items off hides the art too.")
	layer.set_show_drops(true)
	assert_eq((art.get("items") as Array).size(), 3)
	layer.update([], true, false)
	assert_eq((art.get("items") as Array).size(), 0, "Nothing is left painted on the floor.")


func test_pick_up_all_takes_what_fits_and_tags_stay_clear_of_the_hud_at_1080() -> void:
	if not _guard():
		return
	await _launch(SIZES[1])
	await _drop_to(4)
	_check_layout(_floor())
	var before := _floor().size()
	await _click("PickUpAllFloorLoot")
	assert_eq(_floor().size(), before)
	assert_eq(_feedback(), "Pack is full. Salvage an item, then pick it up.")
	for index: int in 2:
		assert_true(_game.salvage_pack_now(_bronze()[0], _game._v101.selected_id(),
			_game._v101.revision()).accepted)
	await _settle()
	await _click("PickUpAllFloorLoot")
	assert_eq(_pack_size(), PACK)
	assert_eq(_floor().size(), before - 2)
	assert_string_contains(_feedback(), "%d left on the floor" % (before - 2))
	assert_eq(_main.find_children("FloorItem_*", "Button", true, false).filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()).size(), before - 2)
	_check_layout(_floor())


func test_a_full_floor_of_tags_fits_at_720() -> void:
	if not _guard():
		return
	await _launch(SIZES[0])
	await _drop_to(1)
	# Twenty drops on one spot: the worst case for placement.
	var rows: Array = []
	for index: int in FloorLoot.CAPACITY:
		var row: Dictionary = _floor()[0].duplicate()
		row["floor_id"] = 100 + index
		rows.append(row)
	_main.set_process(false)  # The periodic refresh would bring the real rows back.
	var layer: FloorLootLayer = _main.get("_floor_loot")
	layer.update(rows, true, true)
	await _settle()
	_check_layout(rows)


func test_silver_asks_first_in_a_run_and_survives_kills_while_it_asks() -> void:
	if not _guard():
		return
	var silver := await _launch(SIZES[0], 5, true)
	var revision := _game._v101.revision()
	await _click("CombatInventory")
	await _click("Item_" + String(silver))
	await _click("OpenPackSalvage")
	assert_not_null(_control("PackSalvageConfirmation"))
	assert_eq(_view.gui_get_focus_owner(), _control("CancelPackSalvage"), "Cancel is the default.")
	await _click("CancelPackSalvage")
	assert_null(_control("PackSalvageConfirmation"))
	assert_true(_game._v101.inventory_ids().has(silver))
	await _click("OpenPackSalvage")
	var rewards := _pack_size()
	assert_true(_win_until(_game, func() -> bool: return _game._v101.revision() > revision + 2, 4000))
	await _settle()
	assert_not_null(_control("PackSalvageConfirmation"), "Kills move the revision, not the offer.")
	var gold := _gold(_game)
	await _click("ConfirmPackSalvage")
	_assert_first_item_focused()
	assert_false(_game._v101.inventory_ids().has(silver))
	assert_gte(_gold(_game), gold + 2)
	assert_string_contains(_feedback(), "+2 Gold, +2 Cogs")
	assert_gte(_pack_size(), rewards - 1)


func test_closing_the_pack_drops_the_offer_and_a_double_click_salvages_one_item() -> void:
	if not _guard():
		return
	var silver := await _launch(SIZES[1], 5, true)
	await _click("CombatInventory")
	await _click("Item_" + String(silver))
	await _click("OpenPackSalvage")
	var token := int((_main.get("_salvage_prompt") as Dictionary)["action_id"])
	await _click("PackClose")
	assert_true((_main.get("_salvage_prompt") as Dictionary).is_empty())
	assert_false(_game.confirm_pack_salvage(token).accepted)
	assert_true(_game._v101.inventory_ids().has(silver))
	await _click("CombatInventory")
	await _click("Item_" + String(_bronze()[1]))
	var point := (_control("OpenPackSalvage") as Button).get_global_rect().get_center()
	var held := _pack_size()
	await _tap(point)
	assert_eq(_pack_size(), held - 1)
	_assert_first_item_focused()
	var remaining := _game._v101.inventory_ids()
	# A fresh loot projection can replace the modal between pointer events.
	_main.call("_refresh", _game.get_read_model(), true)
	await _settle()
	assert_true((_control("OpenPackSalvage") as Button).disabled, "Rebuild must retain the automatic selection guard.")
	await _tap(point, true)
	assert_eq(_game._v101.inventory_ids(), remaining, "The second half of a double click salvages nothing.")
	await _tap(point)
	await _tap(point)
	assert_eq(_game._v101.inventory_ids(), remaining, "Slower clicks cannot salvage the automatic selection.")


func test_tags_hide_on_defeat_return_on_retry_and_never_claim_a_loss() -> void:
	if not _guard():
		return
	await _launch(SIZES[1])
	await _drop_to(1)
	var rows := _floor()
	var strip := _main.get("_toast_strip") as Control
	var card := strip.find_child("ItemCard", false, false) as Control
	assert_eq((card.find_children("*", "Label", true, false)[1] as Label).text, "Pack full, on the floor")
	assert_string_contains(_feedback(), "ON THE FLOOR")
	assert_false(_feedback().contains("LOST"))
	var chips: ToastChips = _main.get("_toast_chips")
	assert_eq(chips.pack_loss_text(), "", "V101-D112: a waiting drop is not written out.")
	assert_eq((_control("CombatInventory") as Button).text, "PACK  %d / %d  ·  +%d on floor" % [PACK, PACK, rows.size()])
	assert_eq((_control("PickUpAllFloorLoot") as Button).text, "PICK UP ALL (%d)" % rows.size())
	_die(_game)
	await _settle()
	assert_false((_main.get("_floor_loot") as Control).visible)
	assert_true(_game.retry().accepted)
	await _settle()
	assert_true(_tag(rows[0]).is_visible_in_tree(), "The floor survives the retry.")
	await _click("ReturnToMenu")
	assert_false((_main.get("_floor_loot") as Control).visible)
	assert_eq(_main.find_children("FloorItem_*", "Button", true, false).filter(
		func(node: Node) -> bool: return not node.is_queued_for_deletion()).size(), 0)


func test_only_a_full_floor_pushes_an_item_out_and_the_note_says_it_is_lost() -> void:
	var layer: FloorLootLayer = add_child_autofree(FloorLootLayer.new())
	var row := func(id: int) -> Dictionary:
		return {"floor_id": id, "template_id": "w2_trial_v2_wand", "quality_id": "bronze",
			"family_id": "wand", "slot_id": "weapon", "position": Vector2.ZERO}
	var full: Array = range(1, FloorLoot.CAPACITY + 1).map(row)
	assert_eq(layer.update(full, true, true), 0)
	assert_eq(layer.update(range(3, FloorLoot.CAPACITY + 3).map(row), true, true), 2, "Pushed out.")
	assert_eq(layer.update(range(4, FloorLoot.CAPACITY + 3).map(row), true, false), 0, "Picked up.")
	assert_eq(layer.update([], true, false), 0, "Cleared.")
	var chips := ToastChips.new()
	chips.push_reward(0, 0, 100, {}, 0, 0, ToastChips.WARN_FLOOR)
	chips.note_floor(FloorLoot.CAPACITY, 0)
	chips.note_floor(FloorLoot.CAPACITY, 2)
	assert_eq(chips.pack_loss_text(), "Pack full  ·  2 oldest lost", "Only what is gone is written out.")
	chips.note_floor(0, 0)
	assert_eq(chips.pack_loss_text(), "", "An emptied floor ends its note.")
	chips.push_reward(0, 0, 100, {}, 0, 0, ToastChips.WARN_FLOOR)
	chips.note_floor(1, 0)
	assert_eq(chips.pack_loss_text(), "")


## No drop on the floor: neither the text nor the note on screen may claim one.
func _assert_no_floor_note(label: String) -> void:
	assert_eq(_floor().size(), 0, label)
	assert_eq(_pack_size(), PACK, label + ": the Pack is still full.")
	assert_eq((_main.get("_toast_chips") as ToastChips).pack_loss_text(), "", label)
	var note := (_main.get("_toast_strip") as Control).find_child("PackLoss", true, false) as Control
	assert_false(note.is_visible_in_tree(), label)


func test_return_then_start_claims_no_drops_on_the_empty_floor() -> void:
	if not _guard():
		return
	await _launch(SIZES[0])
	await _drop_to(1)
	assert_string_contains((_control("CombatInventory") as Button).text, "+1 on floor")
	await _click("ReturnToMenu")
	await _click("StartRun")
	assert_eq(_game.app_state, MvpGame.AppState.RUNNING)
	_assert_no_floor_note("After return and start")


func test_an_area_change_claims_no_drops_on_the_empty_floor() -> void:
	if not _guard():
		return
	await _launch(SIZES[0], PACK, false, 30, _boss_next)
	await _drop_to(1)
	assert_true(_win_until(_game, func() -> bool: return _game._running_area_id() != &"area_01", 40000),
		"advance")
	await _settle()
	_assert_no_floor_note("In the new area")


func test_manual_pickup_with_room_keeps_the_floor_tag_without_full_pack_warnings() -> void:
	if not _guard():
		return
	await _launch(SIZES[0], 30)
	_game._v101.configure_pickup({"enabled": false})
	await _drop_to(1)
	assert_eq(_pack_size(), 30)
	var row: Dictionary = _floor()[0]
	assert_not_null(_tag(row))
	var chips := _main.get("_toast_chips") as ToastChips
	assert_false(chips.plain_text().contains("Pack full"))
	assert_false(_feedback().contains("INVENTORY FULL"))
	await _click("FloorItem_%d" % row["floor_id"])
	assert_eq(_pack_size(), 31)
