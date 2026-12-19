extends GutTest
## P0-WP05: with the (owner-enlarged) Pack popup open the FPS readout stays mounted, visible in the
## tree, inside the viewport, clear of the Pack button and the wallet, and keeps updating in place.
## The popup covers it by owner request (41f332a); this test does not move it back.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Hud = preload("res://game/presentation/hud/combat_hud.gd")


func _model() -> Dictionary:
	return Fx.combat_model({"v101": true, "app_state": "RUNNING", "wallet": {"gold": 1234, "cogs": 56}})


func _check(size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	add_child_autofree(viewport)
	var host: Control = Fx.host(Vector2(size))
	viewport.add_child(host)
	var top := HBoxContainer.new()
	host.get_node("Margin/Column").add_child(top)
	var model := _model()
	var controls: Dictionary = Hud.build_status(top, model, true, true, Widgets.new(), func(): pass, "FPS 60")
	# Pack popup stand-in: a near-full-screen modal added after the HUD, as mvp_main does.
	var popup := PanelContainer.new()
	popup.name = "PackAndEquipment"
	popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup.size = Vector2(size) * Vector2(0.88, 0.9)
	popup.position = (Vector2(size) - popup.size) / 2.0
	viewport.add_child(popup)
	await wait_process_frames(3)
	var fps := controls["render_fps"] as Label
	assert_not_null(fps, "readout exists in the running V2 HUD")
	assert_true(fps.is_visible_in_tree())
	assert_eq(fps.text, "FPS 60")
	assert_eq(fps.mouse_filter, Control.MOUSE_FILTER_IGNORE, "readout never steals Pack input")
	var bounds := fps.get_global_rect()
	assert_true(Rect2(Vector2.ZERO, Vector2(size)).encloses(bounds), "inside viewport at %s" % size)
	assert_true(bounds.size.x >= 100.0 and bounds.size.y >= 12.0, "readable extent")
	assert_false(bounds.intersects((controls["inventory_toggle_button"] as Control).get_global_rect()))
	assert_false(bounds.intersects((controls["wallet_row"] as Control).get_global_rect()), "wallet does not overlap FPS")
	var rect_before := bounds
	fps.text = "FPS 1000"
	await wait_process_frames(2)
	assert_eq(fps.get_global_rect(), rect_before, "a changing number does not resize the HUD")


func test_fps_readout_stays_visible_with_pack_popup_open_720p() -> void:
	await _check(Vector2i(1280, 720))


func test_fps_readout_stays_visible_with_pack_popup_open_1080p() -> void:
	await _check(Vector2i(1920, 1080))
