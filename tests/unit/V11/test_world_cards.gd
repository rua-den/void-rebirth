extends GutTest
## V11: world cards come from the read model only; locked and coming-soon areas never select.

const Fx = preload("res://tests/unit/V06/ui_fixtures.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuBackdrop = preload("res://game/presentation/screens/menu/menu_backdrop.gd")
const Areas = preload("res://game/presentation/screens/world/area_picker.gd")

var _selected: Array[StringName] = []


func _record(id: StringName) -> void:
	_selected.append(id)


func _panel(model: Dictionary, profile_ready: bool = true) -> VBoxContainer:
	_selected.clear()
	var panel := VBoxContainer.new()
	var host: Control = Fx.host()
	add_child_autofree(host)
	host.get_node("Margin/Column").add_child(panel)
	Areas.add_choices(panel, model, profile_ready, Widgets.new(), _record)
	return panel


func test_playable_selected_card_is_enabled_and_marked() -> void:
	var panel := _panel(Fx.menu_model())
	var card := panel.find_child("Area_area_01", true, false) as Button
	assert_not_null(card)
	assert_false(card.disabled)
	assert_eq(card.get_meta("card_state"), &"selected")
	assert_true(card.text.contains("PLAYABLE") and card.text.contains("SELECTED"))
	assert_eq(card.theme_type_variation, &"SelectedCardButton", "selection is a theme state, text carries the check mark too")
	assert_same(card.icon, Widgets.icon("equip"), "selection does not rely on colour alone: a drawn check")
	card.pressed.emit()
	assert_eq(_selected, [&"area_01"])


func test_playable_but_unselected_card_is_a_plain_card() -> void:
	var model := Fx.menu_model({"area_id": "area_02"})
	model["areas"][1] = {"area_id": "area_02", "display_name": "Other", "unlocked": true, "selectable": true, "playable": true}
	var panel := _panel(model)
	var other := panel.find_child("Area_area_01", true, false) as Button
	assert_eq((panel.find_child("Area_area_02", true, false) as Button).get_meta("card_state"), &"selected")
	assert_eq(other.get_meta("card_state"), &"playable")
	assert_eq(other.text, "PLAYABLE")
	assert_eq(other.theme_type_variation, &"CardButton")


func test_locked_coming_soon_card_is_disabled_and_never_selects() -> void:
	var panel := _panel(Fx.menu_model())
	var locked := panel.find_child("Area_area_02", true, false) as Button
	assert_true(locked.disabled)
	assert_eq(locked.focus_mode, Control.FOCUS_NONE, "keyboard skips an inert card")
	assert_eq(locked.get_meta("card_state"), &"locked_coming_soon")
	assert_true(locked.text.contains("LOCKED") and locked.text.contains("COMING SOON"))
	locked.pressed.emit()
	assert_eq(_selected, [], "the guard also blocks a forced press")
	assert_not_null(locked.find_child("*", true, false))
	var has_lock_icon: bool = false
	for child: Node in locked.get_children():
		if child is TextureRect and (child as TextureRect).texture != null:
			has_lock_icon = true
	assert_true(has_lock_icon, "locked state is text plus icon")


func test_unlocked_area_two_stays_coming_soon_and_not_playable() -> void:
	var model := Fx.menu_model()
	model["areas"][1] = {"area_id": "area_02", "display_name": "Coming soon", "unlocked": true, "selectable": false, "playable": false}
	var panel := _panel(model)
	var card := panel.find_child("Area_area_02", true, false) as Button
	assert_eq(card.get_meta("card_state"), &"unlocked_coming_soon")
	assert_true(card.text.contains("UNLOCKED") and card.text.contains("COMING SOON"))
	assert_true(card.disabled, "legitimate unlock never makes area_02 playable")
	card.pressed.emit()
	assert_eq(_selected, [])


func test_failed_profile_disables_even_the_playable_card() -> void:
	var panel := _panel(Fx.menu_model(), false)
	assert_true((panel.find_child("Area_area_01", true, false) as Button).disabled)
	assert_true((panel.find_child("Area_area_02", true, false) as Button).disabled)


func test_conquest_and_farm_status_come_from_the_read_model() -> void:
	var conquest := _panel(Fx.menu_model({"wave_total": 30}))
	assert_true(_chip_text(conquest.find_child("Area_area_01", true, false)).contains("CONQUEST"))
	assert_true(_chip_text(conquest.find_child("Area_area_01", true, false)).contains("30"))
	var farm := _panel(Fx.menu_model({"run_mode": "FARM", "farm_cycle": 4}))
	var text: String = _chip_text(farm.find_child("Area_area_01", true, false))
	assert_true(text.contains("FARM") and text.contains("4"), text)
	assert_false(text.contains("CONQUEST"))


func test_card_carries_no_map_nodes_or_nested_buttons() -> void:
	var panel := _panel(Fx.menu_model())
	for card: Button in [panel.find_child("Area_area_01", true, false), panel.find_child("Area_area_02", true, false)]:
		for child: Node in card.get_children():
			assert_false(child is BaseButton, "a card is one control, never a hidden second target")
		assert_eq(card.get_meta("area_id"), StringName(card.name.trim_prefix("Area_")))
	assert_eq(panel.find_children("Area_*", "Button", true, false).size(), 2, "exactly the areas of the read model, no invented nodes")


func test_cards_follow_the_read_model_count() -> void:
	var model := Fx.menu_model()
	model["areas"] = [model["areas"][0]]
	var panel := _panel(model)
	assert_eq(panel.find_children("Area_*", "Button", true, false).size(), 1)


func test_select_area_is_menu_only_through_the_real_router() -> void:
	var game := MvpGame.new(ProfileSaveStore.create("user://v11_router_%d" % Time.get_ticks_usec()))
	assert_true(game.initialize().has_profile())
	var rows: Array = game.get_read_model()["areas"]
	assert_eq(rows.size(), 2)
	assert_true(bool(rows[0]["selectable"]) and bool(rows[0]["playable"]))
	assert_false(bool(rows[1]["selectable"]) or bool(rows[1]["playable"]))
	var rejected_area: Dictionary = game.select_area(&"area_02")
	assert_false(bool(rejected_area.get("accepted", true)), "area_02 is rejected by the router")
	assert_true(game.select_area(&"area_01").accepted)
	assert_true(game.start_run().accepted)
	var mid_run: Dictionary = game.select_area(&"area_01")
	assert_false(bool(mid_run.get("accepted", true)))
	assert_eq(mid_run.get("reason"), &"not_menu", "mid-run selection is rejected")
	assert_true(game.stop_run().accepted)
	game.session.dispose()


func _chip_text(card: Button) -> String:
	for child: Node in card.get_children():
		if child is PanelContainer:
			return ((child as PanelContainer).get_child(0) as Label).text
	return ""



func test_playable_hollow_reach_alone_uses_exact_region_of_the_menu_texture() -> void:
	var backdrop: Control = MenuBackdrop.new()
	add_child_autofree(backdrop)
	var panel := _panel(Fx.menu_model())
	var art := panel.find_child("Area_area_01", true, false).get_child(0) as Control
	var crop := art.get("_crop") as AtlasTexture
	assert_not_null(crop)
	assert_same(crop.atlas, (backdrop.get_node("HollowReachBackdrop") as TextureRect).texture)
	assert_eq(crop.region, Rect2(548, 494, 960, 360))
	assert_true(crop.filter_clip)
	assert_eq(art.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_null(panel.find_child("Area_area_02", true, false).get_child(0).get("_crop"))

	var model := Fx.menu_model()
	model["areas"][0]["playable"] = false
	model["areas"][1] = {"area_id": "area_02", "display_name": "Other", "unlocked": true, "selectable": true, "playable": true}
	panel = _panel(model)
	assert_null(panel.find_child("Area_area_01", true, false).get_child(0).get("_crop"), "playable flag is required")
	assert_null(panel.find_child("Area_area_02", true, false).get_child(0).get("_crop"), "not a generic cover for future areas")


func test_outskirts_sign_reflects_only_its_persisted_clear_and_never_receives_input() -> void:
	var model := Fx.menu_model()
	var row: Dictionary = model.areas[0]
	row["cleared"] = false
	assert_null(_panel(model).find_child("Area_area_01", true, false).get_node_or_null("AreaFieldSign"), "Legacy Hollow Reach is not an authored Outskirts loop")
	model["loop"] = {}
	row["next_wave"] = 30 # Reaching the Warden is not defeating it.
	for cleared: bool in [false, true]:
		row["cleared"] = cleared
		var before := model.duplicate(true)
		var panel := _panel(model)
		var card := panel.find_child("Area_area_01", true, false) as Button
		var sign := card.get_node_or_null("AreaFieldSign") as Label
		assert_not_null(sign)
		if sign == null:
			return
		assert_eq(sign.text, Areas.SIGN_AFTER if cleared else Areas.SIGN_BEFORE)
		assert_eq(card.get_child(0).get("field_sign_phase"), 2 if cleared else 1)
		assert_eq(sign.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_eq(sign.focus_mode, Control.FOCUS_NONE)
		assert_true(card.accessibility_description.contains(sign.text))
		assert_eq(model, before, "Viewing the sign has no state effects")
		assert_null(panel.find_child("Area_area_02", true, false).get_node_or_null("AreaFieldSign"))
		card.pressed.emit()
		assert_eq(_selected, [&"area_01"])
		assert_false(card.text.contains(sign.text), "Keep title, status and facts separate")
	model.area_id = "area_02"
	assert_null(_panel(model).find_child("Area_area_01", true, false).get_node_or_null("AreaFieldSign"))
	model.area_id = "area_01"
	assert_null(_panel(model, false).find_child("Area_area_01", true, false).get_node_or_null("AreaFieldSign"))
	row.playable = false
	assert_null(_panel(model).find_child("Area_area_01", true, false).get_node_or_null("AreaFieldSign"))
	row.selectable = false
	assert_null(_panel(model).find_child("Area_area_01", true, false).get_node_or_null("AreaFieldSign"))


func test_outskirts_tread_fits_the_expanded_art_without_covering_text() -> void:
	var host := Fx.host()
	add_child_autofree(host)
	var model := Fx.menu_model({"loop": {}})
	var row: Dictionary = model.areas[0]
	row.display_name = "Ashen Outskirts"
	row.cleared = true
	var card := Areas.build_card(row, model, true, Widgets.new(), _record)
	host.add_child(card)
	card.size = Vector2(553, 380)
	var art: Control = card.get_child(0)
	art.offset_bottom = 300
	var title := card.get_node("AreaTitle") as Label
	title.offset_top = 260
	title.offset_bottom = 294
	var sign := card.get_node("AreaFieldSign") as Label
	sign.offset_top = 224
	sign.offset_bottom = 254
	var crop := art.get("_crop") as AtlasTexture
	crop.region = Rect2(560, 180, 960, 900)
	await get_tree().process_frame
	# Both shipped 720p and 1080p use these 1920x1080 canvas coordinates.
	assert_eq(art.size, Vector2(533, 290))
	var scale_to := maxf(art.size.x / crop.region.size.x, art.size.y / crop.region.size.y)
	var origin := (art.size - crop.region.size * scale_to) * 0.5
	assert_true(art._field_sign_fits(origin, scale_to), "The longer after-clear line must leave the right tread free")
	sign.text = Areas.SIGN_BEFORE
	assert_true(art._field_sign_fits(origin, scale_to), "The before-clear line must leave the same tread free")
	sign.text = "Extra long title ink reaching into the protected right-hand tread. Extra long."
	assert_false(art._field_sign_fits(origin, scale_to), "Suppress the decoration rather than paint under extended ink")
	sign.text = Areas.SIGN_AFTER
	title.text = "EXTRA OUTSKIRTS TITLE EXTENDING INTO THE TREAD"
	assert_false(art._field_sign_fits(origin, scale_to), "Title ink is independently protected")
