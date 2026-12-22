extends GutTest
## V06: title composition, focus order, disabled states, layered backdrop, no clipping.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const MenuBackdrop = preload("res://game/presentation/screens/menu/menu_backdrop.gd")

var _log: Array[String] = []


func _build_menu(model: Dictionary, profile_ready: bool = true, pack_open: bool = false) -> Dictionary:
	_log.clear()
	var root: Control = Fx.host()
	add_child_autofree(root)
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.get_node("Margin/Column").add_child(content)
	var button: Button = MenuScreen.build(content, model, profile_ready, pack_open, Widgets.new(), Fx.commands(_log))
	await wait_process_frames(3)
	return {"root": root, "content": content, "pack_button": button}


func _focus_chain(start: Control) -> Array[String]:
	var chain: Array[String] = []
	var current: Control = start
	for step: int in range(20):
		chain.append(String(current.name))
		current = current.find_next_valid_focus()
		if current == null or current == start:
			break
	return chain


func test_title_composition_has_title_and_three_columns() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model())
	var root: Control = built["root"]
	var title := root.find_child("Title", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "VOID REBIRTH")
	var columns := root.find_child("MenuColumns", true, false) as HBoxContainer
	assert_not_null(columns)
	assert_eq(columns.get_child_count(), 3, "class, world and launch columns")


func test_keyboard_focus_order_follows_the_visual_flow() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model())
	var root: Control = built["root"]
	var first := root.find_child("Select_warrior", true, false) as Button
	assert_not_null(first)
	var chain: Array[String] = _focus_chain(first)
	assert_eq(chain, ["Select_warrior", "Select_mage", "Area_area_01", "StartRun", "MenuInventory", "OpenSkillTree"], "locked area_02 is skipped, order is class, world, launch, preview")
	first.grab_focus()
	assert_true(first.has_focus())


func test_focus_ring_is_a_visible_outside_outline() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model())
	var start := (built["root"] as Control).find_child("StartRun", true, false) as Button
	var ring := start.get_theme_stylebox("focus") as StyleBoxFlat
	assert_not_null(ring)
	assert_gte(ring.border_width_left, 2, "ring is at least 2 px thick")
	assert_gt(ring.expand_margin_left, 0.0, "ring is drawn outside the control so it shows on gold")
	assert_eq(ring.bg_color.a, 0.0, "ring never hides the control")


func test_mouse_and_keyboard_paths_reach_the_same_commands() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model())
	var root: Control = built["root"]
	(root.find_child("Select_mage", true, false) as Button).pressed.emit()
	(root.find_child("Area_area_01", true, false) as Button).pressed.emit()
	(root.find_child("StartRun", true, false) as Button).pressed.emit()
	(root.find_child("MenuInventory", true, false) as Button).pressed.emit()
	assert_eq(_log, ["class:mage", "area:area_01", "start", "pack"])


func test_failed_profile_disables_every_command_and_says_why() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model(), false)
	var root: Control = built["root"]
	for button_name: String in ["Select_warrior", "Select_mage", "Area_area_01", "Area_area_02", "StartRun", "MenuInventory"]:
		var button := root.find_child(button_name, true, false) as Button
		assert_not_null(button, button_name)
		assert_true(button.disabled, "%s must stay disabled without a profile" % button_name)
	assert_not_null(root.find_child("ProfileBanner", true, false), "the failure is explained on screen")
	var usable: int = 0
	for control: Control in Fx.all_controls(root):
		if control is BaseButton and not (control as BaseButton).disabled:
			usable += 1
	assert_eq(usable, 0, "no enabled command, so nothing can take keyboard focus or be clicked")


func test_ready_profile_has_no_failure_banner_and_start_enabled() -> void:
	var built: Dictionary = await _build_menu(Fx.menu_model())
	var root: Control = built["root"]
	assert_null(root.find_child("ProfileBanner", true, false))
	assert_false((root.find_child("StartRun", true, false) as Button).disabled)
	assert_eq((root.find_child("StartRun", true, false) as Button).text, "START")


func test_open_pack_replaces_world_column_and_stays_on_screen() -> void:
	var pack := VBoxContainer.new()
	pack.name = "PackAndEquipment"
	pack.custom_minimum_size.y = 440.0
	_log.clear()
	var root: Control = Fx.host()
	add_child_autofree(root)
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	root.get_node("Margin/Column").add_child(content)
	MenuScreen.build(content, Fx.menu_model(), true, true, Widgets.new(), Fx.commands(_log), pack)
	await wait_process_frames(3)
	assert_not_null(root.find_child("PackAndEquipment", true, false))
	assert_null(root.find_child("Area_area_01", true, false), "world cards give way to the pack")
	assert_not_null(root.find_child("StartRun", true, false), "launch controls stay reachable")
	_assert_inside(root, Rect2(Vector2.ZERO, Vector2(1920, 1080)))


func test_nothing_is_clipped_at_design_viewport() -> void:
	for pack_open: bool in [false]:
		var built: Dictionary = await _build_menu(Fx.menu_model(), true, pack_open)
		_assert_inside(built["root"], Rect2(Vector2.ZERO, Vector2(1920, 1080)))


func test_720p_uses_the_same_logical_canvas() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920)
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080)
	var scale: float = 720.0 / 1080.0
	for design_size: int in [VoidTokens.FONT_MIN, VoidTokens.FONT_SMALL]:
		assert_gte(float(design_size) * scale, 9.0, "text stays legible after the 720p scale")


func _assert_inside(root: Control, viewport: Rect2) -> void:
	var checked: int = 0
	for control: Control in Fx.all_controls(root):
		if not control.is_visible_in_tree() or control.size.x <= 0.0:
			continue
		if control is Label or control is Button:
			checked += 1
			var rect: Rect2 = control.get_global_rect()
			assert_true(viewport.encloses(rect), "%s %s leaves the viewport" % [control.name, rect])
			var minimum: Vector2 = control.get_combined_minimum_size()
			assert_lte(minimum.x, control.size.x + 0.5, "%s is narrower than its text" % control.name)
	assert_gt(checked, 8)


func test_backdrop_selects_one_noninteractive_raster_then_stock_combat_layers() -> void:
	var backdrop: Control = MenuBackdrop.new()
	add_child_autofree(backdrop)
	await wait_process_frames(2)
	assert_eq(backdrop.call("layer_names"), ["Layer_Sky", "Layer_Floor", "Layer_Pillars", "Layer_Light", "Layer_Crystals", "Layer_Vignette", "HollowReachBackdrop"])
	assert_eq(backdrop.get_child_count(), MenuBackdrop.LAYER_NAMES.size() + 1)
	assert_eq(backdrop.mouse_filter, Control.MOUSE_FILTER_IGNORE, "decoration is never clickable")
	var raster := backdrop.get_node("HollowReachBackdrop") as TextureRect
	assert_not_null(raster.texture)
	assert_eq(raster.texture.get_size(), Vector2(1920, 1080))
	for layer: Control in backdrop.get_children():
		assert_eq(layer.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_eq(layer.focus_mode, Control.FOCUS_NONE)
		assert_eq(layer.get_child_count(), 0)
		assert_eq(layer.visible, layer == raster, "the opaque menu master replaces, rather than overlays, stock passes")
	backdrop.call("set_mode", MenuBackdrop.Mode.COMBAT)
	assert_false(raster.visible)
	for layer_name: String in MenuBackdrop.LAYER_NAMES:
		var layer := backdrop.get_node("Layer_" + layer_name) as Control
		assert_eq(layer.visible, layer_name not in ["Floor", "Crystals"], "unchanged combat backdrop: " + layer_name)
	assert_almost_eq((backdrop.get_node("Layer_Pillars") as Control).modulate.a, 0.55, 0.001)
	assert_almost_eq((backdrop.get_node("Layer_Light") as Control).modulate.a, 0.45, 0.001)
	backdrop.call("set_mode", MenuBackdrop.Mode.MENU)
	assert_true(raster.visible, "return to menu restores the same master")
	assert_false((backdrop.get_node("Layer_Floor") as Control).visible)
	raster.texture = null
	backdrop.call("set_mode", MenuBackdrop.Mode.MENU)
	assert_false(raster.visible)
	for layer_name: String in MenuBackdrop.LAYER_NAMES:
		assert_true((backdrop.get_node("Layer_" + layer_name) as Control).visible, "fallback retains all stock menu layers")
