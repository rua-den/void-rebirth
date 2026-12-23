extends "res://tests/integration/V101_LOOP_BOUNTY/board_rig.gd"
## End to end on the shipped scene and the real MvpGame: a full Pack leaves the drop on the floor,
## a Bronze item is salvaged during the run, and a click picks the drop up.

const MAIN := preload("res://game/presentation/mvp/mvp_main.tscn")


class RouteMain extends "res://game/presentation/mvp/mvp_main.gd":
	func _launch_user_args() -> PackedStringArray:
		return PackedStringArray()

	func _launch_engine_args() -> PackedStringArray:
		return PackedStringArray()


var _main: Control
var _view: SubViewport
var _game: MvpGame
var _quit_policy: bool


func before_each() -> void:
	super()
	_quit_policy = get_tree().auto_accept_quit


func after_each() -> void:
	if is_instance_valid(_view):
		_view.free()
	get_tree().auto_accept_quit = _quit_policy
	super()


## Stores a Pack of 30 copies of the trial item_2, then opens the shipped scene on it and starts.
func _launch_with_full_pack() -> void:
	var game := _fresh(AreaCatalog.live(), 1)
	var candidate := game._v101.snapshot()
	var diag := ValidationResult.new()
	var items := V101ItemWireCodec.decode(candidate, game._v101._catalog, diag)
	var character := game._v101.selected_id()
	var model := items.item(&"item_2")
	while items.inventory(character).size() < V101ProfileItems.PACK_CAPACITY:
		items = items.stage_admit(character, model.template_id(), model.quality_id(),
			model.main_stats(), model.affixes(), diag)
	assert_true(diag.is_valid(), diag.summary())
	candidate.merge(V101ItemWireCodec.encode_item_fields(items, diag), true)
	candidate["characters"][String(character)].merge(V101ItemWireCodec.encode_location(items, character), true)
	assert_true(game.profile_store.save_snapshot(SaveSnapshot.create(candidate)).succeeded())
	_close(game)

	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	add_child(_view)
	_view.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	_main = MAIN.instantiate() as Control
	_main.set_script(RouteMain)
	_view.add_child(_main)
	_game = _main.get("_game")
	_main.set_process(false)
	_game.clock().set_process(false)
	_game.event_published.connect(func(event: Dictionary): _events.append(event))
	_start(_game)
	await _settle()


func _settle() -> void:
	await wait_process_frames(3)


func _floor() -> Array:
	return _game.get_read_model()["floor_loot"]


func _pack() -> Array:
	return _row(_game)["inventory"]


func _node(node_name: String) -> Control:
	for node: Node in _main.find_children(node_name, "Control", true, false):
		if not node.is_queued_for_deletion():
			return node as Control
	return null


func _status() -> String:
	return (_main.get("_status") as Label).text


func _tap(point: Vector2) -> void:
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
		_view.push_input(mouse, true)
		await get_tree().process_frame
	await _settle()


func _click(node_name: String) -> void:
	var button := _node(node_name) as Button
	assert_not_null(button, node_name)
	if button != null:
		assert_true(button.is_visible_in_tree() and not button.disabled, node_name)
		await _tap(button.get_global_rect().get_center())


func _spot(floor_id: int) -> Rect2:
	return (_main.get("_floor_picker") as Control).call("screen_rect", floor_id)


func _drop(count: int) -> void:
	assert_true(_win_until(_game, func() -> bool: return _floor().size() >= count, 40000), "floor drops")
	await _settle()


func test_full_pack_drop_salvage_bronze_in_the_run_then_pick_it_up() -> void:
	if not _guard():
		return
	await _launch_with_full_pack()
	await _drop(1)
	var entry: Dictionary = _floor()[0]
	var layer: Node2D = (_main.get("_arena_view") as ArenaView).floor_loot_layer()
	assert_eq(layer.call("floor_ids"), _floor().map(func(row: Dictionary) -> int: return row["floor_id"]))
	assert_eq((_node("PickUpAll") as Button).text, "PICK UP ALL (%d)" % _floor().size())
	var note := _node("PackLoss")
	if note != null and note.is_visible_in_tree():
		assert_false(_node("PickUpAll").get_global_rect().intersects(note.get_global_rect()), "loss note")
	# Full Pack: the click is refused in player words and the item stays.
	await _tap(_spot(entry["floor_id"]).get_center())
	assert_eq(_status(), "Pack full. Salvage an item to make room.")
	assert_eq(_pack().size(), V101ProfileItems.PACK_CAPACITY)

	await _click("CombatInventory")
	await _click("Item_item_3")
	var gold := _gold(_game)
	await _click("OpenPackSalvage")
	assert_null(_node("PackSalvageConfirmation"), "Bronze is one click.")
	assert_false(_pack().has("item_3"))
	assert_gt(_gold(_game), gold)
	assert_string_contains(_status(), "Salvaged #3")
	await _click("PackClose")

	await _tap(_spot(entry["floor_id"]).get_center())
	assert_string_starts_with(_status(), "Picked up ")
	assert_eq(_pack().size(), V101ProfileItems.PACK_CAPACITY)
	assert_eq(_game._v101.item(StringName(_pack().back())).template_id(), StringName(entry["template_id"]))
	assert_false(layer.call("floor_ids").has(entry["floor_id"]))


func test_the_death_screen_keeps_the_floor_but_offers_nothing() -> void:
	if not _guard():
		return
	await _launch_with_full_pack()
	await _drop(1)
	var id: int = _floor()[0]["floor_id"]
	var spot := _spot(id)
	_die(_game)
	await _settle()
	assert_false(_floor().is_empty())
	var button := _node("PickUpAll")
	assert_true(button == null or not button.is_visible_in_tree())
	assert_eq((_main.get("_floor_picker") as Control).call("item_under", spot.get_center()), -1)
	var status := _status()
	await _tap(spot.get_center())
	assert_eq(_status(), status, "No command and no message.")
