extends Control
## Settings card: Master, Music and Effects sliders, Mute and Reduced effects. Sound changes apply
## to the AudioDirector while dragging; the shell applies reduced effects from the signal. All are
## remembered in AudioPrefs. Modal: a scrim takes the
## pointer and keyboard/gamepad focus stays inside until it closes.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const Motion = preload("res://game/presentation/ui/shared/ui_motion.gd")

const TEST_SOUND_GAP_MSEC: int = 150
const ROWS: Array = [["master", "Master"], ["music", "Music"], ["sfx", "Effects"]]

## Width of the footer opener: an icon only, because the Rank I run footer has little room left.
const OPENER_WIDTH: float = 56.0

const DISPLAY_ROWS := [
	["enemy_motion", "Animated enemies (R01)", "Use new animations for the eight supported enemies and bosses."],
	["enemy_clarity", "High-detail enemies", "Use sharper artwork for supported enemies, even with new animations on."],
	["floor_items", "Show floor items", "Hide individual drops and keep Pick Up All."],
	["show_fps", "Show FPS", "Show frames per second above the Pack in combat."],
	["kill_streak", "Show kill streak", "Show the consecutive kill counter during combat."],
	["stop_on_full_pack", "Pause Farm when Pack fills", "Finish the current Farm wave before pausing. Make room in the Pack, then resume."],
]
var _choices := {}
var _pickup: Button
var _display_buttons: Dictionary = {}
signal display_changed
signal closed
signal save_failed
signal reduced_effects_changed(enabled: bool)

var _widgets := Widgets.new()
var _director: AudioDirector
var _prefs: AudioPrefs
var _sliders: Dictionary = {}
var _values: Dictionary = {}
var _mute: Button
var _reduced: Button
## The launch option wins over the saved choice; the toggle then only reports it.
var _reduced_forced: bool = false
var _close: Button
var _logs: Button
var _log_path := ""
var _last_test_msec: int = -TEST_SOUND_GAP_MSEC
var _dirty: bool = false


func _init(director: AudioDirector, prefs: AudioPrefs, reduced_forced: bool = false, log_path: String = "") -> void:
	_log_path = log_path
	name = "AudioPanel"
	_director = director
	_prefs = prefs
	_reduced_forced = reduced_forced
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_link_focus()


class GearGlyph extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var centre := size * 0.5
		var color: Color = VoidTokens.INK
		for tooth: int in 8:
			var out := Vector2.from_angle(TAU * tooth / 8.0)
			draw_line(centre + out * 8.0, centre + out * 14.0, color, 5.0, true)
		draw_arc(centre, 7.5, 0.0, TAU, 32, color, 5.0, true)


## The footer button that opens the card.
func make_opener(widgets: Widgets) -> Button:
	var button := widgets._button("", open)
	button.name = "OpenAudioSettings"
	button.tooltip_text = "Settings: sound, enemies and combat HUD"
	button.custom_minimum_size.x = OPENER_WIDTH
	button.add_child(GearGlyph.new())
	return button


func is_open() -> bool:
	return visible


func open() -> void:
	for row: Array in ROWS:
		var key: String = row[0]
		(_sliders[key] as HSlider).set_value_no_signal(roundf(float(_prefs.get(key)) * 100.0))
		_show_value(key)
	for key: String in _display_buttons:
		_show_toggle(_display_buttons[key], _prefs.get(key))
	_show_toggle(_pickup, _prefs.auto_pickup)
	_show_toggle(_mute, _prefs.muted)
	_show_toggle(_reduced, _prefs.reduced_effects or _reduced_forced)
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
	if _dirty:
		save_failed.emit()


func _exit_tree() -> void:
	_save()


## Keyboard Escape reaches the shell too; this covers the gamepad's cancel button.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _save() -> void:
	if _dirty:
		_dirty = _prefs.save() != OK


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
	_show_toggle(_mute, on)
	_save()
	if not on:
		_test_sound()


func _toggle_reduced(on: bool) -> void:
	_prefs.reduced_effects = on
	_dirty = true
	_show_toggle(_reduced, on)
	_save()
	reduced_effects_changed.emit(on)


func _toggle_display(on: bool, key: String) -> void:
	_prefs.set(key, on)
	_show_toggle(_display_buttons[key], on)
	_dirty = true
	_save()
	display_changed.emit()


func _test_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_test_msec < TEST_SOUND_GAP_MSEC:
		return
	_last_test_msec = now
	_director.play_ui(&"confirm")


func _show_value(key: String) -> void:
	(_values[key] as Label).text = "%d%%" % int((_sliders[key] as HSlider).value)


func _show_toggle(toggle: Button, on: bool) -> void:
	toggle.set_pressed_no_signal(on)
	toggle.text = "ON" if on else "OFF"
	toggle.theme_type_variation = &"PrimaryButton" if on else &"HudButton"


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
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(_widgets.styled_label("SETTINGS", &"HeadingLabel"))
	var language := HBoxContainer.new()
	column.add_child(language)
	language.add_child(_widgets.styled_label("Language", &"BodyLabel"))
	_choice(language, "language", ["English", "Tiếng Việt"])
	for row: Array in ROWS:
		_add_slider(column, row[0], row[1])
	_mute = _add_toggle(column, "AudioMute", "Mute all sound", _toggle_mute)
	_reduced = _add_toggle(column, "ReducedEffects", "Reduced effects", _toggle_reduced)
	var hint := _widgets.styled_label("Fewer lights and no camera shake." if not _reduced_forced
		else "Fewer lights and no camera shake. On by launch option.", &"MutedLabel")
	hint.name = "ReducedEffectsHint"
	column.add_child(hint)
	if _reduced_forced:
		_reduced.disabled = true
		_reduced.focus_mode = Control.FOCUS_NONE
	column.add_child(_widgets.styled_label("COMBAT & DISPLAY", &"HeadingLabel"))
	for spec: Array in DISPLAY_ROWS:
		var key: String = spec[0]
		var button := _add_toggle(column, key, spec[1], _toggle_display.bind(key))
		button.tooltip_text = spec[2]
		button.accessibility_name = spec[1]
		_display_buttons[key] = button
	column.add_child(_widgets.styled_label("LOOT", &"HeadingLabel"))
	_pickup = _add_toggle(column, "AutoPickup", "Auto pickup", _set_pickup)
	_pickup.tooltip_text = "Unmatched gear stays on the floor. Pick Up All ignores filters."
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 10)
	column.add_child(filters)
	_choice(filters, "loot_grade", ["All qualities", "Silver +", "Gold"])
	_choice(filters, "loot_tier", ["All tiers", "Tier II +", "Tier III +"])
	_choice(filters, "loot_slot", ["All slots", "Weapon", "Helmet", "Chest", "Pants", "Gloves", "Boots", "Necklace", "Ring"])
	var reset := _widgets.hud_button("RESET", "", _reset_filters)
	reset.name = "ResetLoot"
	filters.add_child(reset)
	_close = _widgets.hud_button("CLOSE", "", close)
	_close.name = "AudioClose"
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	if not _log_path.is_empty():
		_logs = _widgets.hud_button("OPEN LOGS", "", _open_logs)
		_logs.name = "OpenPlaytestLogs"
		_logs.tooltip_text = _log_path.trim_prefix("res://")
		_logs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(_logs)
	_close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_close)


func _choice(row: Container, key: String, labels: Array) -> void:
	var options := OptionButton.new()
	options.name = key
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.custom_minimum_size.y = 44
	for caption: String in labels:
		options.add_item(caption)
	options.select(int(_prefs.get(key)))
	options.item_selected.connect(func(index: int) -> void:
		_prefs.set(key, index)
		_dirty = true
		_save()
		display_changed.emit())
	row.add_child(options)
	_choices[key] = options


func _set_pickup(on: bool) -> void:
	_prefs.auto_pickup = on
	_show_toggle(_pickup, on)
	_dirty = true
	_save()
	display_changed.emit()


func _reset_filters() -> void:
	for key: String in ["loot_grade", "loot_tier", "loot_slot"]:
		_prefs.set(key, 0)
		_choices[key].select(0)
	_set_pickup(true)


func _open_logs() -> void:
	var folder := ProjectSettings.globalize_path(_log_path.get_base_dir())
	if OS.shell_open(folder) != OK:
		_logs.text = "docs/playtests/sessions"


func _add_toggle(column: VBoxContainer, node_name: String, caption: String, changed: Callable) -> Button:
	var row := HBoxContainer.new()
	column.add_child(row)
	var label := _widgets.styled_label(caption, &"BodyLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var toggle := _widgets.hud_button("OFF", "", func() -> void: pass)
	toggle.name = node_name
	toggle.toggle_mode = true
	toggle.custom_minimum_size = Vector2(94.0, 54.0)
	toggle.toggled.connect(changed)
	row.add_child(toggle)
	return toggle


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
	chain.append(_choices.language)
	for row: Array in ROWS:
		chain.append(_sliders[row[0]])
	chain.append(_mute)
	if not _reduced_forced:
		chain.append(_reduced)
	for key: String in _display_buttons:
		chain.append(_display_buttons[key])
	chain.append(_pickup)
	for key: String in ["loot_grade", "loot_tier", "loot_slot"]:
		chain.append(_choices[key])
	chain.append(find_child("ResetLoot", true, false) as Button)
	if _logs != null:
		chain.append(_logs)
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
