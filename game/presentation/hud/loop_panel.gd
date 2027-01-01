extends Control
## Loop Director strip and settings card. Persistent nodes, updated in place, so a countdown
## never rebuilds the HUD or takes keyboard focus. All wording comes from the view model.

const ViewModel = preload("res://game/presentation/hud/loop_view_model.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const Motion = preload("res://game/presentation/ui/shared/ui_motion.gd")

## Fallback until the shell reports its reserved status row.
const STRIP_TOP: float = 112.0
const STRIP_BUTTON_HEIGHT: float = 44.0

## The strip showed, hid or moved; `bottom` is its lower edge on screen, 0 while hidden.
signal strip_changed(bottom: float)
signal settings_closed
signal go_pressed(scope: Dictionary)
signal stay_pressed(scope: Dictionary)
signal cancel_pressed(scope: Dictionary)
signal setting_changed(changes: Dictionary)

var _widgets := Widgets.new()
var _strip: PanelContainer
var _holder: HBoxContainer
var _text: Label
var _go: Button
var _stay: Button
var _cancel: Button
var _card: PanelContainer
var _toggles: Dictionary = {}
var _limit_label: Label
var _scope: Dictionary = {}
var _rows: Dictionary = {}
var _alert: bool = false


func _init() -> void:
	name = "LoopPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_strip()
	_build_card()


func update(model: Dictionary, covered: bool) -> void:
	_scope = model.get("loop", {}).get("scope", {})
	var view := ViewModel.status(model)
	var was_shown := _strip.visible
	# The farm, its way onward and a rematch's boss are on the centre plate (V101-D119).
	_strip.visible = view["visible"] and not covered \
		and not String(model.get("loop", {}).get("mode", "")) in ["FARM", "BOSS_REMATCH"]
	if _strip.visible and not was_shown:
		Motion.fade_in(_strip)
	if _strip.visible:
		_text.text = view["text"]
		_alert = view["alert"]
		# Bright gold: plain gold text falls under 4.5:1 on this strip at 720p.
		_text.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT if view["alert"] else VoidTokens.INK)
		_set_button(_go, String(view["go"]))
		_stay.visible = view["stay"]
		_cancel.visible = view["cancel"]
	_rows = ViewModel.settings_rows(model)
	if _rows.is_empty() or covered:
		_card.hide()
		return
	for key: String in _toggles:
		(_toggles[key] as Button).set_pressed_no_signal(_rows[key])
		_style_toggle(_toggles[key], _rows[key])
	_limit_label.text = str(_rows["retry_limit"])


## How loud the strip is: 0 not shown, 1 a plain status, 2 an alert or an offer.
func notice_rank() -> int:
	if not _strip.visible:
		return 0
	return 2 if _go.visible or _stay.visible or _cancel.visible or _alert else 1


## Yields to a louder notice without losing its state (one notice at a time, V101-D119).
func set_notice_shown(on: bool) -> void:
	_holder.modulate.a = 1.0 if on else 0.0


func is_open() -> bool:
	return _card.visible


func toggle_settings() -> void:
	if _card.visible:
		close_settings()
		return
	_card.visible = not _rows.is_empty()
	if _card.visible:
		Motion.fade_in(_card)
	if _card.visible and is_inside_tree():
		(_toggles["auto_advance"] as Button).grab_focus()


## Puts the notice strip in the row the shell keeps free above the arena.
func place_strip(row: Rect2) -> void:
	_holder.offset_top = row.position.y
	_holder.offset_bottom = row.end.y


func _report_strip() -> void:
	strip_changed.emit(_strip.get_global_rect().end.y if _strip.is_visible_in_tree() else 0.0)


func close_settings() -> void:
	if _card.visible:
		_card.hide()
		settings_closed.emit()


func _set_button(button: Button, caption: String) -> void:
	button.visible = not caption.is_empty()
	button.text = caption


func _build_strip() -> void:
	var holder := HBoxContainer.new()
	_holder = holder
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = STRIP_TOP
	add_child(holder)
	_strip = PanelContainer.new()
	_strip.name = "LoopStrip"
	_strip.theme_type_variation = &"Toast"
	_strip.visible = false
	holder.add_child(_strip)
	for moving: Control in [holder, _strip]:
		moving.item_rect_changed.connect(_report_strip)
	_strip.visibility_changed.connect(_report_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_strip.add_child(row)
	_text = _widgets.styled_label("", &"ValueLabel")
	_text.name = "LoopStatus"
	row.add_child(_text)
	_go = _widgets.hud_button("GO", "", func() -> void: go_pressed.emit(_scope.duplicate()))
	_go.name = "LoopGo"
	row.add_child(_go)
	_stay = _widgets.hud_button("STAY", "", func() -> void: stay_pressed.emit(_scope.duplicate()))
	_stay.name = "LoopStay"
	row.add_child(_stay)
	_cancel = _widgets.hud_button("CANCEL", "", func() -> void: cancel_pressed.emit(_scope.duplicate()))
	_cancel.name = "LoopCancelRetry"
	row.add_child(_cancel)
	for button: Button in [_go, _stay, _cancel]:
		button.custom_minimum_size.y = STRIP_BUTTON_HEIGHT


func _build_card() -> void:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	_card = PanelContainer.new()
	_card.name = "LoopSettings"
	# The Pack's opaque panel: the card sits over live combat.
	var surface := Chrome.box(Chrome.State.PANEL).duplicate() as StyleBox
	surface.set_content_margin_all(24.0)
	_card.add_theme_stylebox_override("panel", surface)
	_card.visible = false
	_card.custom_minimum_size.x = 620.0
	holder.add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_card.add_child(column)
	column.add_child(_widgets.styled_label("AUTO RUN SETTINGS", &"HeadingLabel"))
	_add_toggle(column, "auto_advance", "Advance to the next area",
		func(on: bool) -> Dictionary: return {"auto_advance": on})
	_add_toggle(column, "auto_retry", "Retry after a defeat",
		func(on: bool) -> Dictionary: return {"auto_retry": on})
	var limit := HBoxContainer.new()
	limit.add_theme_constant_override("separation", 10)
	column.add_child(limit)
	var caption := _widgets.styled_label("Retries before falling back", &"BodyLabel")
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limit.add_child(caption)
	var less := _widgets.hud_button("-", "", func() -> void: _step_limit(-1))
	less.name = "LoopRetryLess"
	limit.add_child(less)
	_limit_label = _widgets.styled_label("2", &"ValueLabel")
	_limit_label.name = "LoopRetryLimit"
	_limit_label.custom_minimum_size.x = 36.0
	_limit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	limit.add_child(_limit_label)
	var more := _widgets.hud_button("+", "", func() -> void: _step_limit(1))
	more.name = "LoopRetryMore"
	limit.add_child(more)
	_add_toggle(column, "fallback_farm", "Farm when retries run out",
		func(on: bool) -> Dictionary: return {"fallback_mode": "best_farm" if on else "stay_menu"})
	_add_toggle(column, "resume_on_launch", "Resume the run on launch",
		func(on: bool) -> Dictionary: return {"resume_on_launch": on})
	var close := _widgets.hud_button("CLOSE", "", close_settings)
	close.name = "LoopSettingsClose"
	column.add_child(close)


func _add_toggle(column: VBoxContainer, key: String, caption: String, changes: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var label := _widgets.styled_label(caption, &"BodyLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var toggle := _widgets.hud_button("OFF", "", func() -> void: pass)
	toggle.name = "LoopToggle_" + key
	toggle.toggle_mode = true
	toggle.custom_minimum_size.x = 90.0
	_style_toggle(toggle, false)
	toggle.toggled.connect(func(on: bool) -> void:
		_style_toggle(toggle, on)
		setting_changed.emit(changes.call(on)))
	row.add_child(toggle)
	_toggles[key] = toggle


## ON is a solid gold button; OFF is a hollow, muted one. The focus ring is the theme's own and
## only outlines, so a focused OFF still reads as off.
func _style_toggle(toggle: Button, on: bool) -> void:
	toggle.text = "ON" if on else "OFF"
	if toggle.has_meta("on") and toggle.get_meta("on") == on:
		return
	toggle.set_meta("on", on)
	toggle.theme_type_variation = &"PrimaryButton" if on else &"HudButton"
	toggle.add_theme_font_size_override("font_size", VoidTokens.FONT_BODY)
	var slots: Array[String] = ["normal", "hover", "pressed", "hover_pressed"]
	var colors: Array[String] = ["font_color", "font_hover_color", "font_pressed_color",
		"font_hover_pressed_color", "font_focus_color"]
	if on:
		for slot: String in slots:
			toggle.remove_theme_stylebox_override(slot)
		for color: String in colors:
			toggle.add_theme_color_override(color, VoidTokens.INK_ON_GOLD)
		var gold := StyleBoxFlat.new()
		gold.bg_color = VoidTokens.GOLD
		gold.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
		for slot: String in slots:
			toggle.add_theme_stylebox_override(slot, gold)
		return
	var hollow := StyleBoxFlat.new()
	hollow.bg_color = Color.TRANSPARENT
	hollow.border_color = VoidTokens.INK_DISABLED
	hollow.set_border_width_all(2)
	hollow.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	for slot: String in slots:
		toggle.add_theme_stylebox_override(slot, hollow)
	for color: String in colors:
		toggle.add_theme_color_override(color, VoidTokens.INK_MUTED)


func _step_limit(delta: int) -> void:
	if not _rows.is_empty():
		setting_changed.emit({"retry_limit": int(_rows["retry_limit"]) + delta})
