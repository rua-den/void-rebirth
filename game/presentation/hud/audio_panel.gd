extends Control
## Sound settings card: Master, Music and Effects sliders plus Mute. Changes apply to the
## AudioDirector while dragging and are remembered in AudioPrefs. Modal: a scrim takes the
## pointer and keyboard/gamepad focus stays inside until it closes.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const Motion = preload("res://game/presentation/ui/shared/ui_motion.gd")

const TEST_SOUND_GAP_MSEC: int = 150
const ROWS: Array = [["master", "Master"], ["music", "Music"], ["sfx", "Effects"]]

signal closed

var _widgets := Widgets.new()
var _director: AudioDirector
var _prefs: AudioPrefs
var _sliders: Dictionary = {}
var _values: Dictionary = {}
var _mute: Button
var _close: Button
var _last_test_msec: int = -TEST_SOUND_GAP_MSEC
var _dirty: bool = false


func _init(director: AudioDirector, prefs: AudioPrefs) -> void:
	name = "AudioPanel"
	_director = director
	_prefs = prefs
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_link_focus()


func is_open() -> bool:
	return visible


func open() -> void:
	for row: Array in ROWS:
		var key: String = row[0]
		(_sliders[key] as HSlider).set_value_no_signal(roundf(float(_prefs.get(key)) * 100.0))
		_show_value(key)
	_show_mute()
	show()
	Motion.fade_in(self)
	if is_inside_tree():
		(_sliders["master"] as HSlider).grab_focus()


func close() -> void:
	if not visible:
		return
	_save()
	hide()
	closed.emit()


func _exit_tree() -> void:
	_save()


## Keyboard Escape reaches the shell too; this covers the gamepad's cancel button.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _save() -> void:
	if _dirty:
		_dirty = false
		_prefs.save()


func _changed(key: String, value: float) -> void:
	_prefs.set(key, value / 100.0)
	_prefs.apply_to(_director)
	_dirty = true
	_show_value(key)
	if key != "music":
		_test_sound()


func _toggle_mute(on: bool) -> void:
	_prefs.muted = on
	_prefs.apply_to(_director)
	_dirty = true
	_show_mute()
	_save()
	if not on:
		_test_sound()


func _test_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_test_msec < TEST_SOUND_GAP_MSEC:
		return
	_last_test_msec = now
	_director.play_ui(&"confirm")


func _show_value(key: String) -> void:
	(_values[key] as Label).text = "%d%%" % int((_sliders[key] as HSlider).value)


func _show_mute() -> void:
	_mute.set_pressed_no_signal(_prefs.muted)
	_mute.text = "ON" if _prefs.muted else "OFF"
	_mute.theme_type_variation = &"PrimaryButton" if _prefs.muted else &"HudButton"


func _build() -> void:
	var scrim := ColorRect.new()
	scrim.name = "AudioScrim"
	scrim.color = Color(0.0, 0.0, 0.0, 0.6)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(scrim)
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	var card := PanelContainer.new()
	card.name = "AudioSettings"
	var surface := Chrome.box(Chrome.State.PANEL).duplicate() as StyleBox
	surface.set_content_margin_all(24.0)
	card.add_theme_stylebox_override("panel", surface)
	card.custom_minimum_size.x = 620.0
	holder.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	column.add_child(_widgets.styled_label("SOUND SETTINGS", &"HeadingLabel"))
	for row: Array in ROWS:
		_add_slider(column, row[0], row[1])
	var mute_row := HBoxContainer.new()
	column.add_child(mute_row)
	var mute_label := _widgets.styled_label("Mute all sound", &"BodyLabel")
	mute_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_row.add_child(mute_label)
	_mute = _widgets.hud_button("OFF", "", func() -> void: pass)
	_mute.name = "AudioMute"
	_mute.toggle_mode = true
	_mute.custom_minimum_size.x = 90.0
	_mute.toggled.connect(_toggle_mute)
	mute_row.add_child(_mute)
	_close = _widgets.hud_button("CLOSE", "", close)
	_close.name = "AudioClose"
	column.add_child(_close)


func _add_slider(column: VBoxContainer, key: String, caption: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var label := _widgets.styled_label(caption, &"BodyLabel")
	label.custom_minimum_size.x = 110.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = "Audio_" + key
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 32.0
	slider.focus_mode = Control.FOCUS_ALL
	# The slider has no focus style of its own: gold frame so keyboard and pad users see it.
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = VoidTokens.GOLD_BRIGHT
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(4)
	frame.set_expand_margin_all(4.0)
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", frame)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.visible = false
	slider.add_child(ring)
	slider.focus_entered.connect(ring.show)
	slider.focus_exited.connect(ring.hide)
	slider.value_changed.connect(func(value: float) -> void: _changed(key, value))
	slider.drag_ended.connect(func(_moved: bool) -> void: _save())
	row.add_child(slider)
	var value_label := _widgets.styled_label("", &"ValueLabel")
	value_label.custom_minimum_size.x = 64.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	_sliders[key] = slider
	_values[key] = value_label


## Up/down and Tab cycle through the card only.
func _link_focus() -> void:
	var chain: Array[Control] = []
	for row: Array in ROWS:
		chain.append(_sliders[row[0]])
	chain.append(_mute)
	chain.append(_close)
	for index: int in chain.size():
		var here := chain[index]
		var above := here.get_path_to(chain[posmod(index - 1, chain.size())])
		var below := here.get_path_to(chain[(index + 1) % chain.size()])
		here.focus_neighbor_top = above
		here.focus_previous = above
		here.focus_neighbor_bottom = below
		here.focus_next = below
		if not here is HSlider:
			here.focus_neighbor_left = NodePath(".")
			here.focus_neighbor_right = NodePath(".")
