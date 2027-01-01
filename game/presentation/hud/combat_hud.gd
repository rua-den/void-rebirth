extends RefCounted
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Classes = preload("res://game/presentation/screens/classes/class_picker.gd")
const ProgressTrack = preload("res://game/presentation/hud/progress_track.gd")
const Plate = preload("res://game/presentation/hud/hud_plate.gd")
const Cluster = preload("res://game/presentation/hud/skill_cluster.gd")
const LoopView = preload("res://game/presentation/hud/loop_view_model.gd")

const BOSS_ID: String = "hollow_warden"
const SPEEDS: Array[int] = [1, 2, 4]
const RETRY_ICON_EXTENT: int = 28
const RENDER_FPS_UNAVAILABLE := "FPS —"
## Utility buttons (V101-D119): one row, 44 px or more; bigger on a touch screen or a 720p window.
const UTILITY_SIZE := Vector2(56.0, 56.0)
const UTILITY_COMPACT_SIZE := Vector2(72.0, 72.0)
## The centre plate never changes size: the title line, then the track, boss bar or nothing.
const CENTRE_SIZE := Vector2(500.0, 52.0)


## V101-D97: a higher rank has three or four class slots, each one more square in the skill bar.
class RankSkillStrip extends "res://game/presentation/hud/class_skill_strip.gd":
	var _ranked_seen: Array = []

	## `count` is the rank's class slot count. Safe to call every frame.
	func show_ranked(class_resource: Dictionary, class_slots: Array, count: int) -> void:
		if tiles.size() < count:
			while tiles.size() < count:
				_add_tile(tiles.size())
			# The new squares are blank: fill every one again.
			_seen_resource = {}
			_ranked_seen = []
		show_state(class_resource, class_slots)
		var seen := [class_resource, class_slots]
		if tiles.size() == SLOT_COUNT or seen == _ranked_seen:
			return
		_ranked_seen = seen.duplicate(true)
		var amount := int(class_resource.get("amount_x100", 0))
		var resource_name := String(class_resource.get("id", "")).capitalize()
		for index: int in range(SLOT_COUNT, tiles.size()):
			tiles[index].show_view(_slot_view(index, class_slots, amount, resource_name))


## The glyph of the simulation button; the icon set has none for it.
class ChartGlyph extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_READY or what == NOTIFICATION_TRANSLATION_CHANGED:
			var entry := get_parent() as Button
			if entry != null:
				entry.accessibility_name = entry.tr(entry.tooltip_text)

	func _draw() -> void:
		var base := size * 0.5 + Vector2(-13.0, 12.0)
		var heights: Array[float] = [10.0, 17.0, 24.0]
		for index: int in heights.size():
			draw_rect(Rect2(base + Vector2(index * 10.0, -heights[index]), Vector2(6.0, heights[index])),
				VoidTokens.INK)


## Read-only combat status, icon first. Top row: player plate (upper left), wave plate (upper centre),
## Pack plate (upper right). Run controls live in a compact bottom bar. Values are numbers beside an
## icon; names and explanations live in tooltips. The builder has no
## facade reference; `update` pushes new values into the same nodes, so a tick never rebuilds the
## tree and never disturbs focus or scroll.
static func build_status(content: HBoxContainer, model: Dictionary, profile_ready: bool, inventory_open: bool, widgets: Widgets, toggle_inventory: Callable, render_fps_text: String = RENDER_FPS_UNAVAILABLE, carried: Dictionary = {}, go: Callable = Callable()) -> Dictionary:
	var controls: Dictionary = {}
	var class_id: String = String(model.get("class_id", "warrior"))

	# --- Left: portrait, name and level, HP, EXP (attack and defence are in the Pack, D111) -----
	var player_plate := Plate.new()
	player_plate.name = "PlayerPlate"
	# Both side plates expand by the same amount, which keeps the wave plate centred, while the
	# plate itself only takes the width its content needs.
	player_plate.size_flags_horizontal = Control.SIZE_EXPAND
	content.add_child(player_plate)
	var player_row := HBoxContainer.new()
	player_row.add_theme_constant_override("separation", 10)
	player_plate.add_child(player_row)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"ChipGold"
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_child(_hud_portrait(model, class_id))
	player_row.add_child(frame)
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 340.0
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 2)
	player_row.add_child(info)

	# HP first: the tallest bar on the first line.
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	info.add_child(hp_row)
	hp_row.add_child(widgets.icon_rect("hp", 22.0))
	var player: Dictionary = model.get("player", {})
	var player_hp_bar := widgets._bar(_hp_fraction(player), VoidTokens.HP_GOOD, 20.0)
	player_hp_bar.name = "PlayerHpBar"
	player_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(player_hp_bar)
	var player_hp_label := widgets.styled_label(_hp_text(model, player), &"ValueLabel")
	player_hp_label.custom_minimum_size.x = 100.0
	player_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(player_hp_label)

	# Then identity, level and experience.
	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 8)
	exp_row.tooltip_text = "Experience"
	info.add_child(exp_row)
	var class_label := widgets.styled_label(Classes.player_display_name(model), &"HeadingLabel")
	class_label.add_theme_color_override("font_color", Classes.accent(class_id))
	exp_row.add_child(class_label)
	var level_chip := widgets.chip(_level_text(model), &"ChipGold")
	level_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_row.add_child(level_chip)
	var exp_gap := Control.new()
	exp_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_row.add_child(exp_gap)
	exp_row.add_child(widgets.icon_rect("exp", 20.0))
	var exp_label := widgets.styled_label(_exp_text(model), &"MutedLabel")
	# A fixed width: a changing number must not re-sort the whole top HUD.
	exp_label.custom_minimum_size.x = 78.0
	exp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	exp_row.add_child(exp_label)

	# Level progress runs along the whole bottom of the plate, where its length can be read.
	var exp_bar := widgets._bar(_exp_fraction(model), VoidTokens.EXP_BLUE, 8.0)
	exp_bar.name = "ExpBar"
	exp_bar.tooltip_text = "Experience"
	player_plate.add_child(exp_bar)

	_watch_size(player_hp_label, func(compact: bool) -> void:
		info.custom_minimum_size.x = 360 if compact else 340
		player_hp_label.add_theme_font_size_override("font_size", 28 if compact else 22)
	)

	# --- Centre: area, wave, hostiles, one slot for the track or the boss bar -------------------
	var wave_plate := Plate.new()
	wave_plate.name = "WavePlate"
	wave_plate.custom_minimum_size = CENTRE_SIZE
	wave_plate.alignment = BoxContainer.ALIGNMENT_CENTER
	wave_plate.add_theme_constant_override("separation", 2)
	content.add_child(wave_plate)
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.custom_minimum_size.y = 28.0
	title_row.add_theme_constant_override("separation", 14)
	wave_plate.add_child(title_row)
	# Area and wave share a line; with the way onward beside them they stack, so all fit.
	var identity := BoxContainer.new()
	identity.name = "AreaWave"
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 14)
	title_row.add_child(identity)
	var area_label := widgets.styled_label(_area_text(model), &"EyebrowLabel")
	area_label.name = "AreaTitle"
	area_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(area_label)
	# A boss cue takes the area name's place, so a long one never grows the plate.
	var boss_warning_label := widgets.styled_label("", &"BossLabel")
	boss_warning_label.name = "BossWarning"
	boss_warning_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_warning_label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	boss_warning_label.mouse_filter = Control.MOUSE_FILTER_PASS
	boss_warning_label.visible = false
	identity.add_child(boss_warning_label)
	var wave_label := widgets.styled_label(_wave_text(model), &"HeadingLabel")
	wave_label.add_theme_font_size_override("font_size", 20)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(wave_label)
	var state_chip := widgets.chip("", &"Chip")
	state_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(state_chip)
	var hostiles_row := HBoxContainer.new()
	hostiles_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hostiles_row.custom_minimum_size.x = 54.0
	hostiles_row.add_theme_constant_override("separation", 6)
	title_row.add_child(hostiles_row)
	var hostiles_icon := widgets.icon_rect("enemy", 20.0)
	hostiles_icon.tooltip_text = "Hostiles"
	hostiles_row.add_child(hostiles_icon)
	var hostiles_label := widgets.styled_label("", &"ValueLabel")
	hostiles_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hostiles_row.add_child(hostiles_label)
	# The farm's way onward sits in the plate instead of a strip of its own (D119). Its height
	# is inside the plate's fixed one, and it takes the track's place while shown.
	var go_button := widgets.hud_button("GO", "", func() -> void:
		if go.is_valid():
			go.call())
	go_button.name = "FarmGo"
	go_button.custom_minimum_size.y = 44.0
	go_button.visible = false
	title_row.add_child(go_button)
	# The track and the boss bar share one fixed slot, so the boss arriving never grows the plate.
	var slot := VBoxContainer.new()
	slot.name = "TrackSlot"
	slot.custom_minimum_size.y = 22.0
	slot.alignment = BoxContainer.ALIGNMENT_CENTER
	wave_plate.add_child(slot)
	var wave_track: Control = ProgressTrack.new()
	wave_track.name = "WaveTrack"
	slot.add_child(wave_track)
	var boss_box := HBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 8)
	boss_box.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.add_child(boss_box)
	boss_box.add_child(widgets.icon_rect("boss", 20.0))
	var boss_hp_label := widgets.styled_label("", &"BossLabel")
	boss_hp_label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	boss_box.add_child(boss_hp_label)
	var boss_hp_bar := widgets._bar(0.0, VoidTokens.DANGER, 12.0)
	boss_hp_bar.name = "BossHpBar"
	boss_hp_bar.custom_minimum_size.x = 120.0
	boss_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_box.add_child(boss_hp_bar)

	# --- Right: FPS (quiet), wallet, Pack -------------------------------------------------------
	var side_plate := Plate.new()
	side_plate.name = "InventoryPlate"
	side_plate.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	side_plate.custom_minimum_size.x = 270.0
	content.add_child(side_plate)
	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 10)
	side_plate.add_child(top_line)
	var render_fps: Label
	if bool(model.get("v101", false)) and String(model.get("app_state", "")) == "RUNNING":
		render_fps = widgets.styled_label(render_fps_text, &"MutedLabel")
		render_fps.name = "RenderFps"
		render_fps.custom_minimum_size.x = 104.0
		render_fps.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
		render_fps.add_theme_color_override("font_color", VoidTokens.INK_MUTED)
		render_fps.clip_text = true
		render_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_child(render_fps)
	var wallet_row := _build_wallet_row(widgets)
	wallet_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_line.add_child(wallet_row)
	var inventory_toggle_button := widgets.hud_button(pack_button_text(model), "", toggle_inventory)
	inventory_toggle_button.name = "CombatInventory"
	Widgets.apply_pack_icon(inventory_toggle_button, model)
	Widgets.set_disabled(inventory_toggle_button, not profile_ready or String(model.get("app_state", "")) == "FAILED")
	inventory_toggle_button.custom_minimum_size.y = 48.0
	inventory_toggle_button.tooltip_text = "Pack"
	side_plate.add_child(inventory_toggle_button)
	_watch_size(inventory_toggle_button, func(compact: bool) -> void:
		inventory_toggle_button.custom_minimum_size.y = 56 if compact else 48
		inventory_toggle_button.add_theme_font_size_override("font_size", 26 if compact else 20)
	)

	controls = {
		"exp_label": exp_label, "exp_bar": exp_bar, "player_hp_label": player_hp_label, "player_hp_bar": player_hp_bar,
		"boss_hp_label": boss_hp_label, "boss_hp_bar": boss_hp_bar, "hostiles_label": hostiles_label,
		"hostiles_icon": hostiles_icon,
		"inventory_toggle_button": inventory_toggle_button, "level_chip": level_chip, "wave_label": wave_label,
		"wave_track": wave_track, "state_chip": state_chip, "boss_box": boss_box,
		"boss_warning_label": boss_warning_label, "area_label": area_label, "go_button": go_button,
		"identity": identity, "hostiles_row": hostiles_row, "track_slot": slot,
		"portrait_frame": frame, "portrait_family": StringName(model.get("weapon_family", "")),
		"render_fps": render_fps,
		"player_plate": player_plate, "wave_plate": wave_plate, "side_plate": side_plate,
		"wallet_row": wallet_row, "wallet_gold": wallet_row.find_child("GoldValue", true, false),
		"wallet_cogs": wallet_row.find_child("CogsValue", true, false),
	}
	# A rebuild is not a new HUD to the player: keep what had been seen, so a level up or wave
	# clear that caused it still flashes once. Nothing is kept for another character.
	var character := String(model.get("selected_character_id", ""))
	controls["character"] = character
	var kept: Dictionary = carried if carried.get("character") == character else {}
	if not kept.is_empty():
		controls["reduced_effects"] = kept["reduced"]
		controls["_seen"] = {"level": kept["level"], "intermission": kept["intermission"]}
	update(model, controls, null, inventory_open, false)
	if not kept.is_empty():
		var reduced: bool = kept["reduced"]
		if player_plate.pulse_strength() <= 0.0:
			player_plate.resume_flash(kept["player_flash"], reduced)
		if wave_plate.pulse_strength() <= 0.0:
			wave_plate.resume_flash(kept["wave_flash"], reduced)
	return controls


## What the next HUD build needs to keep a milestone alive; empty without a built HUD.
static func carry(controls: Dictionary) -> Dictionary:
	var player_plate: Plate = controls.get("player_plate")
	var wave_plate: Plate = controls.get("wave_plate")
	if player_plate == null or wave_plate == null:
		return {}
	var seen: Dictionary = controls.get("_seen", {})
	return {"character": controls.get("character"), "level": seen.get("level", 1),
		"intermission": seen.get("intermission", false), "reduced": controls.get("reduced_effects", true),
		"player_flash": player_plate.flash_state(), "wave_flash": wave_plate.flash_state()}


## Persistent wallet counter, icon first: gold and cogwheels. Built once; `update` only rewrites a
## label whose committed number changed, and hides the row while the model carries no wallet.
static func _build_wallet_row(widgets: Widgets) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "WalletRow"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for coin: Array in [["currency_gold", "Gold", "GoldValue"], ["currency_cogs", "Cogs", "CogsValue"]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 4)
		pair.tooltip_text = String(coin[1])
		pair.add_child(widgets.icon_rect(String(coin[0]), 20.0))
		var value := widgets.styled_label("0", &"ValueLabel")
		value.name = String(coin[2])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(value)
		row.add_child(pair)
	row.visible = false
	return row


## Committed wallet from the read model key `wallet: {gold:int, cogs:int}`. Nothing else feeds it,
## so a toast or an uncommitted credit never moves the counter.
static func _update_wallet(model: Dictionary, controls: Dictionary) -> void:
	var row: Control = controls.get("wallet_row")
	if row == null:
		return
	var wallet: Variant = model.get("wallet")
	if not wallet is Dictionary:
		row.visible = false
		return
	row.visible = true
	for key: String in ["gold", "cogs"]:
		var label: Label = controls.get("wallet_" + key)
		var amount := int((wallet as Dictionary).get(key, 0))
		if label != null and (not label.has_meta("wallet_amount") or label.get_meta("wallet_amount") != amount):
			label.set_meta("wallet_amount", amount)
			label.text = str(amount)


## A still preview of the same committed weapon as the arena, never a live render per frame.
static func _hud_portrait(model: Dictionary, class_id: String) -> Control:
	var portrait: Control
	if bool(model.get("v101", false)):
		portrait = Classes.make_preview(class_id, model, 60.0, true, false, true)
	else:
		portrait = ClassPreview.create(StringName(class_id), {}, 60.0, false, true)
	portrait.name = "HudPortrait"
	return portrait


static func _update_hud_portrait(model: Dictionary, controls: Dictionary) -> void:
	var frame: PanelContainer = controls.get("portrait_frame")
	if frame == null or not bool(model.get("v101", false)):
		return
	var family := StringName(model.get("weapon_family", ""))
	if family == controls.get("portrait_family"):
		return
	controls["portrait_family"] = family
	var old := frame.get_child(0)
	frame.remove_child(old)
	old.queue_free()
	frame.add_child(_hud_portrait(model, String(model.get("class_id", "base"))))


## The one utility row, bottom right (V101-D119). The shell adds auto run and settings with
## `add_utility`; the exit stays the last button, away from the speed button. Adds the new button
## nodes to `controls` so `update` can reuse them.
static func build_controls(content: HBoxContainer, model: Dictionary, widgets: Widgets, commands: Dictionary, controls: Dictionary = {}) -> Dictionary:
	var typed: bool = bool(model.get("v101", false))
	var speed: Callable = commands["speed"]
	var bar := PanelContainer.new()
	bar.name = "RunControls"
	bar.add_theme_stylebox_override("panel", Cluster.chrome_box())
	bar.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	bar.size_flags_vertical = Control.SIZE_SHRINK_END
	content.add_child(bar)
	var row := HBoxContainer.new()
	row.name = "UtilityRow"
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	controls["utility_row"] = row
	var failed: bool = String(model.get("app_state", "")) == "FAILED"
	if failed:
		var retry := widgets._button("RETRY", commands["retry"], true)
		retry.name = "RetryWave"
		retry.icon = Widgets.icon("retry")
		# The source art is large; keep the glyph in proportion with the exit button.
		retry.add_theme_constant_override("icon_max_width", RETRY_ICON_EXTENT)
		retry.tooltip_text = "Retry this wave"
		row.add_child(retry)
		var leave := _exit_button(widgets, commands, typed, true)
		row.add_child(leave)
		controls["exit_button"] = leave
		if typed:
			_size_utility(leave)
		controls["retry_button"] = retry
		return controls
	if not typed:
		var pause: Callable = commands["pause"]
		var paused: bool = String(model.get("app_state", "")) == "PAUSED"
		var pause_button := widgets.hud_button("RESUME" if paused else "PAUSE", "play" if paused else "pause", func(): pass)
		pause_button.name = "PauseResume"
		pause_button.set_meta("paused", paused)
		pause_button.custom_minimum_size.x = 130.0
		pause_button.pressed.connect(func(): pause.call(not bool(pause_button.get_meta("paused"))))
		row.add_child(pause_button)
		controls["pause_button"] = pause_button
	elif model.get("farm_pack_hold", false):
		var resume := widgets.hud_button("Resume", "play", commands["pause"].bind(false))
		resume.name = "FarmPackResume"
		resume.add_theme_constant_override("icon_max_width", 24)
		row.add_child(resume)
	var cycle := widgets.hud_button("", "speed", func(): pass)
	cycle.name = "CycleSpeed"
	cycle.add_theme_constant_override("icon_max_width", 20)
	cycle.pressed.connect(func(): speed.call(int(cycle.get_meta("next_scale"))))
	row.add_child(cycle)
	_size_utility(cycle)
	_watch_size(cycle, func(compact: bool) -> void:
		cycle.add_theme_font_size_override("font_size", 26 if compact else 20)
	)
	var simulate: Callable = commands.get("simulate", Callable())
	if typed and simulate.is_valid() and model.get("w2_reward_mode") == "approved_trial":
		var entry := widgets.hud_button("", "", simulate)
		entry.name = "EnterSimulation"
		entry.tooltip_text = "Simulation"
		entry.add_child(ChartGlyph.new())
		row.add_child(entry)
		_size_utility(entry)
	var back := _exit_button(widgets, commands, typed, false)
	row.add_child(back)
	controls["exit_button"] = back
	if typed:
		_size_utility(back)
	controls["speed_button"] = cycle
	_show_speed(cycle, model)
	return controls


## Adds a button to the utility row, before the exit.
static func add_utility(controls: Dictionary, button: Button) -> void:
	var row: HBoxContainer = controls["utility_row"]
	row.add_child(button)
	var back: Button = controls.get("exit_button")
	if back != null and back.get_parent() == row:
		row.move_child(back, -1)
	button.theme_type_variation = &"HudButton"
	_size_utility(button)


static func _size_utility(button: Button) -> void:
	button.custom_minimum_size = UTILITY_SIZE
	_watch_size(button, func(compact: bool) -> void:
		button.custom_minimum_size = UTILITY_COMPACT_SIZE if compact else UTILITY_SIZE
	)


## Canvas stretch keeps logical width near 1920 even on a phone. Use window
## pixels, and bind the signal to a short-lived HUD node so rebuilds disconnect.
static func _watch_size(target: Control, apply: Callable) -> void:
	var refresh := func() -> void:
		if not target.is_inside_tree():
			return
		var pixels := target.get_window().size
		apply.call(DisplayServer.is_touchscreen_available() or pixels.x <= 1280 or pixels.y <= 720)
	target.tree_entered.connect(func() -> void:
		target.get_window().size_changed.connect(refresh)
		refresh.call()
	)
	target.tree_exiting.connect(func() -> void:
		var window := target.get_window()
		if window.size_changed.is_connected(refresh):
			window.size_changed.disconnect(refresh)
	)
	if target.is_inside_tree():
		target.get_window().size_changed.connect(refresh)
		refresh.call()


static func _exit_button(widgets: Widgets, commands: Dictionary, typed: bool, defeated: bool) -> Button:
	if typed:
		var back := widgets.icon_button("leave", "Return to menu", commands["return_to_menu"])
		back.name = "ReturnToMenu"
		return back
	var legacy := widgets.hud_button("LEAVE" if defeated else "STOP", "leave",
		commands["leave" if defeated else "stop"])
	legacy.tooltip_text = "Leave the run" if defeated else "Stop, save and return to the menu"
	legacy.name = "LeaveRun" if defeated else "StopRun"
	return legacy


static func update(model: Dictionary, controls: Dictionary, menu_inventory_button: Button, inventory_open: bool, menu_inventory_open: bool) -> void:
	_update_hud_portrait(model, controls)
	_update_wallet(model, controls)
	# Every block below runs only when its inputs changed since the previous call: no string
	# formatting, style box or theme override is touched on an unchanged tick.
	var seen: Dictionary = controls.get("_seen", {})
	controls["_seen"] = seen
	var exp_label: Label = controls.get("exp_label")
	var exp_bar: ProgressBar = controls.get("exp_bar")
	var player_hp_label: Label = controls.get("player_hp_label")
	var player_hp_bar: ProgressBar = controls.get("player_hp_bar")
	var boss_hp_label: Label = controls.get("boss_hp_label")
	var boss_warning_label: Label = controls.get("boss_warning_label")
	var boss_hp_bar: ProgressBar = controls.get("boss_hp_bar")
	var hostiles_label: Label = controls.get("hostiles_label")
	var hostiles_icon: Control = controls.get("hostiles_icon")
	var inventory_toggle_button: Button = controls.get("inventory_toggle_button")
	var level_chip: PanelContainer = controls.get("level_chip")
	var wave_label: Label = controls.get("wave_label")
	var wave_track: Control = controls.get("wave_track")
	var state_chip: PanelContainer = controls.get("state_chip")
	var boss_box: Control = controls.get("boss_box")
	var pause_button: Button = controls.get("pause_button")
	var speed_button: Button = controls.get("speed_button")
	var exp_now := int(model.get("exp", 0))
	var exp_goal := int(model.get("exp_to_next", 24))
	var exp_scale := int(model.get("exp_scale", 1))
	if _changed(seen, "exp", [exp_now, exp_goal, exp_scale]):
		if exp_label != null:
			exp_label.text = _exp_text(model)
		if exp_bar != null:
			exp_bar.value = _exp_fraction(model)
	# Milestones flash a plate edge once, and only on a change seen by this built HUD.
	var player_plate: Plate = controls.get("player_plate")
	var wave_plate: Plate = controls.get("wave_plate")
	var reduced: bool = bool(controls.get("reduced_effects", true))
	var held: bool = String(model.get("app_state", "")) == "PAUSED" or bool(model.get("presentation_paused", false))
	if player_plate != null and _changed(seen, "held", held):
		player_plate.set_held(held)
		wave_plate.set_held(held)
	var level := int(model.get("level", 1))
	var last_level := int(seen.get("level", level))
	if level_chip != null and _changed(seen, "level", level):
		(level_chip.get_child(0) as Label).text = _level_text(model)
		if player_plate != null and level > last_level:
			player_plate.pulse(VoidTokens.GOLD_BRIGHT, reduced)
	var intermission: bool = String(model.get("run_phase", "")) == "INTERMISSION"
	var was_intermission: bool = bool(seen.get("intermission", intermission))
	if _changed(seen, "intermission", intermission) and intermission and not was_intermission and wave_plate != null:
		wave_plate.pulse(VoidTokens.HP_GOOD, reduced)
	var player: Dictionary = model.get("player", {})
	if _changed(seen, "hp", [int(player.get("hp", 0)), int(player.get("max_hp", 1)), player.is_empty()]):
		var fraction := _hp_fraction(player)
		if player_hp_label != null:
			player_hp_label.text = _hp_text(model, player)
		if player_hp_bar != null:
			player_hp_bar.value = fraction
			var tint := hp_color(fraction)
			if _changed(seen, "hp_tint", tint):
				Widgets.set_bar_fill(player_hp_bar, tint)
		if player_plate != null:
			player_plate.set_alert(low_hp(model))
	var run_mode: String = String(model.get("run_mode", "CONQUEST"))
	var wave := int(model.get("wave", 1))
	var wave_total := int(model.get("wave_total", 30))
	var cycle := int(model.get("farm_cycle", 0))
	if _changed(seen, "wave", [run_mode, wave, wave_total, cycle, area_cleared(model)]):
		if wave_label != null:
			wave_label.text = _wave_text(model)
		if wave_track != null:
			wave_track.call("set_progress", wave_total, wave, run_mode == "FARM")
	var boss: Dictionary = model.get("boss", {})
	var boss_present: bool = bool(boss.get("present", false))
	var enraged: bool = boss_present and bool(boss.get("enraged", false))
	if _changed(seen, "boss_vis", boss_present):
		if boss_box != null:
			boss_box.visible = boss_present
		if wave_track != null:
			wave_track.visible = not boss_present
		if hostiles_icon != null:
			hostiles_icon.visible = not boss_present
		if hostiles_label != null:
			hostiles_label.visible = not boss_present
	var enemy_count: int = model.get("enemies", []).size()
	if hostiles_label != null and _changed(seen, "hostiles", [enemy_count, String(model.get("run_phase", "")), area_cleared(model)]):
		hostiles_label.text = hostiles_text(model)
	var boss_id := String(boss.get("definition_id", BOSS_ID))
	var warning := String(controls.get("boss_warning", "")) if boss_present else ""
	var exposed: bool = boss_present and bool(boss.get("exposed",false))
	if exposed:
		warning = "EXPOSED +30%"
		if int(boss.get("exposed_total_ticks", 0)) > 150:
			warning = "EXTENDED " + warning
		if int(boss.get("exposed_ticks",0)) > 0:
			# Round up to tenths and change labels only when the display changes.
			var tenths := ceili(float(boss["exposed_ticks"]) * 10.0 / CombatConstants.TICK_RATE)
			warning += "  %.1fs" % (tenths / 10.0)
	elif boss_present and boss.get("overheat_bonus_ready", false):
		warning = (warning + " · " if not warning.is_empty() else "") + "VENT +1s"
	if _changed(seen, "boss_name", [boss_id, enraged, warning]) and boss_hp_label != null:
		var cues := _boss_cues(warning, enraged)
		boss_hp_label.text = _boss_name(boss).to_upper()
		if boss_warning_label != null:
			boss_warning_label.text = cues
			boss_warning_label.tooltip_text = cues
		elif not cues.is_empty():
			# Standalone presentation consumers with no warning slot still get
			# the complete readout (e.g. the compact campaign fixtures).
			boss_hp_label.text += "  ·  " + cues
		boss_hp_label.tooltip_text = boss_hp_label.text
	if boss_hp_bar != null and boss_present:
		if _changed(seen, "boss_hp", [int(boss.get("hp", 0)), int(boss.get("max_hp", 1))]):
			boss_hp_bar.value = float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1)))
		if _changed(seen, "boss_tint", [enraged, exposed]):
			Widgets.set_bar_fill(boss_hp_bar, Color("83d5ce") if exposed else (VoidTokens.ENEMY_ENRAGED if enraged else VoidTokens.DANGER))
	var app_state := String(model.get("app_state", ""))
	var phase := String(model.get("run_phase", ""))
	if state_chip != null and _changed(seen, "chip", [app_state, phase, bool(model.get("presentation_paused", false)), area_cleared(model), bool(model.get("farm_pack_hold", false))]):
		_update_state_chip(state_chip, model)
	_update_centre(model, controls, boss_present, warning, enraged)
	var pack_key := [model.get("inventory", []).size(), Widgets.pack_capacity(model), _floor_waiting(model), inventory_open, menu_inventory_open,
		menu_inventory_button.get_instance_id() if menu_inventory_button != null else 0]
	if _changed(seen, "pack", pack_key):
		if inventory_toggle_button != null:
			inventory_toggle_button.text = pack_button_text(model)
			var free := Widgets.pack_capacity(model) - int(model.get("inventory", []).size())
			var tip := "Close Pack" if inventory_open else "Open Pack"
			if free <= 3:
				var tint := VoidTokens.HP_CRITICAL if free <= 0 else VoidTokens.GOLD_BRIGHT
				inventory_toggle_button.add_theme_color_override("font_color", tint)
				inventory_toggle_button.add_theme_color_override("icon_normal_color", tint)
				tip += " · Full" if free <= 0 else (" · 1 slot left" if free == 1 else " · %d slots left" % free)
			else:
				inventory_toggle_button.remove_theme_color_override("font_color")
				inventory_toggle_button.remove_theme_color_override("icon_normal_color")
			inventory_toggle_button.tooltip_text = tip
		if menu_inventory_button != null:
			menu_inventory_button.text = pack_count_text(model)
			menu_inventory_button.tooltip_text = "Close Pack" if menu_inventory_open else "Open Pack"
	if pause_button != null and _changed(seen, "pause", app_state):
		var paused: bool = app_state == "PAUSED"
		pause_button.set_meta("paused", paused)
		pause_button.text = "RESUME" if paused else "PAUSE"
		pause_button.icon = Widgets.icon("play" if paused else "pause")
	if speed_button != null and _changed(seen, "speed", int(model.get("time_scale", 1))):
		_show_speed(speed_button, model)


## The centre plate's title line and slot: a boss cue, the farm's advice or way onward, or the
## area name. "Auto farm" is said by the wave title alone.
static func _update_centre(model: Dictionary, controls: Dictionary, boss_present: bool, warning: String, enraged: bool) -> void:
	var area_label: Label = controls.get("area_label")
	if area_label == null:
		return
	var seen: Dictionary = controls["_seen"]
	var cues := _boss_cues(warning, enraged) if boss_present else ""
	var note := ""
	var go := ""
	if not boss_present and String(model.get("loop", {}).get("mode", "")) == "FARM":
		var status := LoopView.status(model)
		if status["visible"]:
			go = String(status["go"])
			if bool(model["loop"].get("go_requested", false)):
				note = String(status["text"])
			elif go.is_empty() and String(model["loop"].get("hint_id", "")) == "get_stronger":
				note = "Get stronger, then push on"
	var chip: PanelContainer = controls.get("state_chip")
	var chipped := chip != null and chip.visible
	var area := _area_text(model)
	# The intermission chip already says what "next wave" says in the hostile count's place.
	var resting := chipped and String(model.get("run_phase", "")) == "INTERMISSION"
	if not _changed(seen, "centre", [cues, note, go, resting, area, boss_present]):
		return
	var warning_label: Label = controls.get("boss_warning_label")
	warning_label.visible = not cues.is_empty()
	area_label.text = note if not note.is_empty() else area
	area_label.visible = cues.is_empty()
	var identity: BoxContainer = controls.get("identity")
	identity.vertical = not go.is_empty()
	identity.add_theme_constant_override("separation", 0 if identity.vertical else 14)
	(controls.get("hostiles_row") as Control).visible = not boss_present and not resting
	var go_button: Button = controls.get("go_button")
	go_button.text = go
	go_button.visible = not go.is_empty()
	(controls.get("track_slot") as Control).visible = go.is_empty()


static func _area_text(model: Dictionary) -> String:
	return String(model.get("area_name", "THE HOLLOW REACH")).to_upper()


static func _boss_cues(warning: String, enraged: bool) -> String:
	var cues := warning.to_upper()
	if enraged:
		cues += ("  ·  " if not cues.is_empty() else "") + "ENRAGED"
	return cues


## True (and remembers `value`) when it differs from the last value stored under `key`.
static func _changed(seen: Dictionary, key: String, value: Variant) -> bool:
	if seen.has(key) and typeof(seen[key]) == typeof(value) and seen[key] == value:
		return false
	seen[key] = value
	return true


## Catalog name of the boss; the Warden row carries no id of its own.
static func _boss_name(boss: Dictionary) -> String:
	var id := String(boss.get("definition_id", BOSS_ID))
	var authored := AreaCatalog.boss_display_name(StringName(id))
	return authored if not authored.is_empty() else Widgets.humanize(id)


static func hp_color(fraction: float) -> Color:
	if fraction <= 0.25:
		return VoidTokens.HP_CRITICAL
	if fraction <= 0.5:
		return VoidTokens.HP_LOW
	return VoidTokens.HP_GOOD


## A living player at or below the critical HP fraction. A defeated run has its own state.
static func low_hp(model: Dictionary) -> bool:
	var player: Dictionary = model.get("player", {})
	if player.is_empty() or String(model.get("app_state", "")) not in ["RUNNING", "PAUSED"]:
		return false
	var fraction := _hp_fraction(player)
	return fraction > 0.0 and fraction <= 0.25


## The intermission after the area boss: the conquest is over and farming follows.
static func area_cleared(model: Dictionary) -> bool:
	return String(model.get("run_mode", "CONQUEST")) == "CONQUEST" \
		and String(model.get("run_phase", "")) == "INTERMISSION" \
		and int(model.get("wave", 1)) >= int(model.get("wave_total", 30))


static func hostiles_text(model: Dictionary) -> String:
	if area_cleared(model):
		return "FARMING NEXT"
	if String(model.get("run_phase", "")) == "INTERMISSION":
		return "NEXT WAVE"
	return str(model.get("enemies", []).size())


## Only advance the label when the simulation accepts the new speed.
static func _show_speed(button: Button, model: Dictionary) -> void:
	var active := int(model.get("time_scale", 1))
	var choices: Array = model.get("time_scale_options", SPEEDS)
	var index := choices.find(active)
	var next := int(choices[(index + 1) % choices.size()]) if not choices.is_empty() else active
	button.set_meta("next_scale", next)
	button.text = "%d×" % active
	button.tooltip_text = "Speed %d×  ·  Switch to %d×" % [active, next]
	button.disabled = choices.size() < 2


static func _update_state_chip(chip: PanelContainer, model: Dictionary) -> void:
	var state: String = String(model.get("app_state", ""))
	var label: Label = chip.get_child(0)
	var caption: String = ""
	var kind: StringName = &"Chip"
	if state == "FAILED":
		caption = "DEFEATED"
		kind = &"ChipDanger"
	elif state == "PAUSED":
		caption = "Farm paused after a full Pack" if model.get("farm_pack_hold", false) else "PAUSED"
		kind = &"ChipGold"
	elif bool(model.get("presentation_paused", false)):
		caption = "AUTO-PAUSED"
		kind = &"ChipGold"
	elif area_cleared(model):
		caption = ""
	elif String(model.get("run_phase", "")) == "INTERMISSION":
		caption = "INTERMISSION"
	chip.visible = not caption.is_empty()
	chip.theme_type_variation = kind
	label.text = caption


static func _wave_text(model: Dictionary) -> String:
	if model.get("run_mode") == "RIFT":
		return "RIFT  ·  FLOOR %d" % model.rift.floor
	if area_cleared(model):
		return "AREA CLEARED"
	if String(model.get("run_mode", "CONQUEST")) == "FARM":
		return "AUTO FARM  ·  %d" % int(model.get("farm_cycle", 0))
	return "WAVE %02d / %02d" % [int(model.get("wave", 1)), maxi(1, int(model.get("wave_total", 30)))]


## Pack fill as numbers only; the chest icon and the tooltip carry the name. A full Pack is said
## here and nowhere else, with what waits on the floor (V101-D112).
static func pack_button_text(model: Dictionary) -> String:
	var waiting := _floor_waiting(model)
	var text := "PACK  " + pack_count_text(model)
	return text if waiting == 0 else "%s  ·  +%d on floor" % [text, waiting]


static func _floor_waiting(model: Dictionary) -> int:
	if model.get("inventory", []).size() < Widgets.pack_capacity(model):
		return 0
	return model.get("floor_loot", []).size()


static func pack_count_text(model: Dictionary) -> String:
	return "%d / %d" % [model.get("inventory", []).size(), Widgets.pack_capacity(model)]


static func _level_text(model: Dictionary) -> String:
	return "LV %02d" % int(model.get("level", 1))


static func _exp_text(model: Dictionary) -> String:
	return Widgets.progression_fraction_text(model)


static func _exp_fraction(model: Dictionary) -> float:
	return float(int(model.get("exp", 0))) / maxf(1.0, float(int(model.get("exp_to_next", 24))))


static func _hp_fraction(player: Dictionary) -> float:
	if player.is_empty():
		return 0.0
	return float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1)))


static func _hp_text(_model: Dictionary, player: Dictionary) -> String:
	if player.is_empty():
		return "DEFEATED"
	return "%d / %d" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))]
