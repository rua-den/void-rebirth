extends Control
## Normal-launch MVP presentation. The facade is the only command boundary and all combat
## drawing consumes immutable snapshots from that facade.

const _ACCENT := Color("c29a58")
const _INK := Color("e8e4dc")
const _MUTED := Color("9da6b3")
const _PANEL := Color("131a23")

class SurfaceStack extends VBoxContainer:
	var surface: StyleBoxFlat
	func _draw() -> void:
		if surface != null: draw_style_box(surface, Rect2(Vector2.ZERO, size))

var _game: MvpGame
var _arena_view: ArenaView
var _root: VBoxContainer
var _header: HBoxContainer
var _content: HBoxContainer
var _footer: HBoxContainer
var _status: Label
var _menu_panel: VBoxContainer
var _combat_panel: VBoxContainer
var _inventory_panel: VBoxContainer
var _last_model: Dictionary = {}
var _confirm_action: int = -1
var _feedback: String = ""
var _feedback_expires_msec: int = 0
var _inventory_open: bool = true
var _render_accumulator: float = 0.0
var _quit_checkpointed: bool = false


func _ready() -> void:
	_game = MvpGame.new()
	_game.state_changed.connect(_on_state_changed)
	_game.simulation_advanced.connect(_on_simulation_advanced)
	_game.event_published.connect(_on_event)
	_game.action_rejected.connect(_on_rejected)
	_build_shell()
	var result: SaveLoadResult = _game.initialize()
	if result.status == SaveLoadResult.STATUS_FAILED:
		push_error("Profile load failed: %s" % result.diagnostics.summary())
		_feedback = "PROFILE LOAD FAILED  ·  %s" % result.diagnostics.summary()
		_feedback_expires_msec = 2147483647
	_game.attach_clock(self)
	_refresh(_game.get_read_model())


func _process(delta: float) -> void:
	if not _feedback.is_empty() and Time.get_ticks_msec() >= _feedback_expires_msec:
		_feedback = ""
		if String(_last_model.get("app_state", "")) == "MENU": _refresh(_game.get_read_model())
	if _last_model.is_empty() or String(_last_model.get("app_state", "")) == "MENU": return
	_render_accumulator += delta
	if _render_accumulator >= 0.25:
		_render_accumulator = 0.0
		_refresh(_game.get_read_model())


func _exit_tree() -> void:
	if _game != null and not _quit_checkpointed:
		_game.request_quit_checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _game != null:
		_quit_checkpointed = true
		get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	if (event as InputEventKey).keycode == KEY_ESCAPE and String(_last_model.get("app_state", "")) in ["RUNNING", "PAUSED"]:
		var paused: bool = String(_last_model.get("app_state", "")) == "PAUSED"
		_dispatch(func(): return _game.set_paused(not paused), "Resumed" if paused else "Paused")
		get_viewport().set_input_as_handled()


func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = Color("0b1017")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_arena_view = ArenaView.new()
	_arena_view.name = "ArenaView"
	_arena_view.position = get_viewport_rect().size * 0.5
	_arena_view.scale = Vector2(0.72, 0.72)
	add_child(_arena_view)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 14)
	margin.add_child(_root)
	_header = HBoxContainer.new()
	_root.add_child(_header)
	_content = HBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 16)
	_root.add_child(_content)
	_footer = HBoxContainer.new()
	_root.add_child(_footer)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_color_override("font_color", _MUTED)
	_footer.add_child(_status)


func _refresh(model: Dictionary) -> void:
	_last_model = model.duplicate(true)
	for child: Node in _header.get_children(): child.queue_free()
	for child: Node in _content.get_children(): child.queue_free()
	for child: Node in _footer.get_children():
		if child != _status: child.queue_free()
	var title := _label("VOID REBIRTH", 25, _INK)
	_header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(spacer)
	_header.add_child(_label("AREA 01  /  %s" % String(model.get("area_name", "THE ASHEN GATE")).to_upper(), 13, _ACCENT))
	var mode := String(model.get("app_state", "MENU"))
	if mode == "MENU": _show_menu(model)
	else: _show_combat(model)
	var notice := String(model.get("save_notice", ""))
	var message := String(model.get("last_message", ""))
	_status.text = notice if not notice.is_empty() else (_feedback if not _feedback.is_empty() else (message if not message.is_empty() else "LOCAL PROFILE  ·  CHECKPOINTED"))
	_footer.add_child(_label("1×  ·  IDLE COMBAT", 12, _MUTED))
	var quit := _button("QUIT", func(): get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST))
	_footer.add_child(quit)
	_arena_view.arena = _game.arena()
	var boss: Dictionary = model.get("boss", {})
	_set_boss_enraged(bool(boss.get("present", false)) and bool(boss.get("enraged", false)))


func _show_menu(model: Dictionary) -> void:
	_menu_panel = _panel()
	_menu_panel.custom_minimum_size.x = 360
	_content.add_child(_menu_panel)
	_menu_panel.add_child(_label("CHOOSE YOUR VANGUARD", 16, _ACCENT))
	_menu_panel.add_child(_label("Select a class to continue your chronicle.", 13, _MUTED))
	for class_id: String in ["warrior", "mage"]:
		var row: HBoxContainer = HBoxContainer.new()
		_menu_panel.add_child(row)
		var item: Dictionary = _character_entry(model, class_id)
		var name := "WARRIOR" if class_id == "warrior" else "MAGE"
		var level: int = int(item.get("level", 1))
		row.add_child(_class_portrait(class_id))
		var pick := _button("%s   ·   LV %d%s" % [name, level, "  ✓" if String(model.get("class_id", "")) == class_id else ""], func(): _game.select_character(StringName(class_id)))
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pick)
	_menu_panel.add_child(_label("AREA", 13, _ACCENT))
	for area: Dictionary in model.get("areas", []):
		var id: String = String(area.get("area_id", "area_01"))
		var available: bool = bool(area.get("selectable", false))
		var selected: bool = String(model.get("area_id", "area_01")) == id
		var area_title: String = String(area.get("display_name", id)).to_upper()
		if not available: area_title = id.to_upper() + "  ·  COMING SOON"
		var area_caption: String = area_title + ("  ✓" if selected else "")
		if available: area_caption += "  ·  PLAYABLE"
		var area_button := _button(area_caption, func():
			if available: _game.select_area(StringName(id))
		)
		area_button.name = "Area_%s" % id
		area_button.set_meta("area_id", StringName(id))
		area_button.disabled = not available
		_menu_panel.add_child(area_button)
	var level_line := _label("LEVEL %02d     EXP  %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 13, _INK)
	_menu_panel.add_child(level_line)
	_menu_panel.add_child(_button("CONTINUE  /  START", func(): _dispatch(_game.start_run, "Run started")))
	var help := _panel()
	help.custom_minimum_size.x = 450
	_content.add_child(help)
	help.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	help.add_child(_label("THE HOLLOW REACH", 18, _INK))
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 14)
	help.add_child(preview_row)
	var selected_class: String = String(model.get("class_id", "warrior"))
	var portrait := _class_portrait(selected_class, 160.0)
	preview_row.add_child(portrait)
	var profile := VBoxContainer.new()
	profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.add_child(profile)
	profile.add_child(_label("WARRIOR" if selected_class == "warrior" else "MAGE", 18, _ACCENT))
	profile.add_child(_label("Close-range pursuit,\nstrong defense." if selected_class == "warrior" else "Long-range casting,\nsteadfast at center.", 14, _INK))
	help.add_child(_label("Each run keeps earned levels, equipment and discoveries.", 13, _MUTED))


func _show_combat(model: Dictionary) -> void:
	_combat_panel = _panel()
	_combat_panel.custom_minimum_size.x = 300
	_content.add_child(_combat_panel)
	var mode: String = String(model.get("run_mode", "CONQUEST"))
	var wave: int = int(model.get("wave", 1))
	var total: int = int(model.get("wave_total", 30))
	_combat_panel.add_child(_label("FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else "CONQUEST  ·  WAVE %02d / %02d" % [wave, total], 14, _ACCENT))
	_combat_panel.add_child(_label("LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 14, _INK))
	if String(model.get("run_phase", "")) == "INTERMISSION":
		_combat_panel.add_child(_label("INTERMISSION  ·  NEXT WAVE PREPARING", 12, _MUTED))
	var player: Dictionary = model.get("player", {})
	if not player.is_empty():
		_combat_panel.add_child(_label("VANGUARD   %d / %d HP" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))], 13, _INK))
		_combat_panel.add_child(_bar(float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1))), Color("65b982")))
	var boss: Dictionary = model.get("boss", {})
	if bool(boss.get("present", false)):
		_combat_panel.add_child(_label("HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else ""), 14, Color("e28d67")))
		_combat_panel.add_child(_bar(float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1))), Color("d77750")))
	_combat_panel.add_child(_label("%d HOSTILES" % model.get("enemies", []).size(), 12, _MUTED))
	_combat_panel.add_child(_button("%s INVENTORY  ·  %d / 24" % ["CLOSE" if _inventory_open else "OPEN", model.get("inventory", []).size()], _toggle_inventory))
	_inventory_panel = _panel()
	_inventory_panel.custom_minimum_size.x = 420
	_inventory_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inventory_panel.visible = _inventory_open
	_content.add_child(_inventory_panel)
	_inventory_panel.add_child(_label("PACK & EQUIPMENT", 15, _ACCENT))
	var stats: Dictionary = model.get("stats", {})
	_inventory_panel.add_child(_label("HP %d    ATK %d    DEF %d" % [stats.get("max_hp", 0), stats.get("attack", 0), stats.get("defense", 0)], 12, _INK))
	var equipment: Dictionary = model.get("equipment", {})
	for slot: String in ["weapon", "armor", "trinket"]:
		var equipped: Dictionary = equipment.get(slot, {})
		var line := HBoxContainer.new()
		_inventory_panel.add_child(line)
		line.add_child(_label("%s  %s" % [slot.to_upper(), String(equipped.get("template_id", "EMPTY"))], 12, _INK))
		if not equipped.is_empty(): line.add_child(_button("UNEQUIP", func(): _dispatch(func(): return _game.unequip(StringName(slot)), "Equipment updated")))
	var inventory: Array = model.get("inventory", [])
	var inventory_scroll := ScrollContainer.new()
	inventory_scroll.custom_minimum_size = Vector2(0, 440)
	inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inventory_panel.add_child(inventory_scroll)
	var inventory_rows := VBoxContainer.new()
	inventory_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_rows)
	for entry: Dictionary in inventory:
		var row := HBoxContainer.new()
		inventory_rows.add_child(row)
		row.add_child(_label(String(entry.get("template_id", "item")), 12, _INK))
		var item_id: String = String(entry.get("item_instance_id", ""))
		row.add_child(_button("EQUIP", func(): _dispatch(func(): return _game.equip(item_id), "Equipment updated")))
		row.add_child(_button("DISCARD", func(): _begin_discard(item_id)))
	if _confirm_action >= 0:
		var confirm := _button("CONFIRM DISCARD", func(): _dispatch(func(): return _game.confirm_discard(_confirm_action), "Item discarded"); _confirm_action = -1)
		_inventory_panel.add_child(confirm)
		_inventory_panel.add_child(_button("CANCEL", func(): _dispatch(func(): return _game.cancel_discard(_confirm_action), "Discard cancelled"); _confirm_action = -1))
	var rail_spacer := Control.new()
	rail_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(rail_spacer)
	var actions := _panel()
	actions.custom_minimum_size.x = 190
	_content.add_child(actions)
	actions.add_child(_label("RUN CONTROL", 13, _ACCENT))
	var paused: bool = String(model.get("app_state", "")) == "PAUSED"
	actions.add_child(_button("RESUME" if paused else "PAUSE", func(): _dispatch(func(): return _game.set_paused(not paused), "Resumed" if paused else "Paused")))
	var scale: int = int(model.get("time_scale", 1))
	var next_scale: int = 2 if scale == 1 else (4 if scale == 2 else 1)
	actions.add_child(_button("SPEED  ×%d" % scale, func(): _dispatch(func(): return _game.set_time_scale(next_scale), "Speed set to ×%d" % next_scale)))
	if String(model.get("app_state", "")) == "FAILED":
		actions.add_child(_button("RETRY WAVE", func(): _dispatch(_game.retry, "Retrying wave")))
		actions.add_child(_button("LEAVE RUN", func(): _dispatch(_game.leave_run, "Run left · progress checkpointed")))
	else:
		actions.add_child(_button("STOP  ·  SAVE & MENU", func(): _dispatch(_game.stop_run, "Run stopped · progress checkpointed")))


func _toggle_inventory() -> void:
	# Keeping it in the right rail makes the combat state visible while managing gear.
	_inventory_open = not _inventory_open
	if _inventory_panel != null: _inventory_panel.visible = _inventory_open


func _begin_discard(item_id: String) -> void:
	var result: Dictionary = _game.discard(item_id)
	if result.get("reason") == &"confirmation_required":
		_confirm_action = int(result.action_id)
		_set_feedback("Confirm permanent discard?")


func _on_state_changed(model: Dictionary) -> void:
	var previous: String = String(_last_model.get("app_state", ""))
	_last_model = model.duplicate(true)
	if previous != String(model.get("app_state", "")) or previous == "MENU":
		_refresh(_last_model)


func _on_simulation_advanced(snapshot: SimulationSnapshot) -> void:
	if _arena_view != null:
		_arena_view.render(snapshot)


func _on_event(event: Dictionary) -> void:
	if String(event.get("type", "")) == "boss_enraged":
		_set_boss_enraged(true)
	if String(event.get("type", "")) == "enemy_reward":
		var loot: String = String(event.get("loot_status", ""))
		var earned: String = "EXP +%d" % int(event.get("exp", 0))
		if loot == "admitted": earned += "  ·  " + String(_last_model.get("last_message", "LOOT RECEIVED"))
		elif loot == "rejected": earned += "  ·  INVENTORY FULL — LOOT LOST"
		_set_feedback(earned)


func _on_rejected(_id: int, command: StringName, reason: StringName) -> void:
	_feedback = "%s REJECTED  ·  %s" % [String(command).to_upper(), String(reason).replace("_", " ").to_upper()]
	_status.text = _feedback
	_feedback_expires_msec = Time.get_ticks_msec() + 4000


func _dispatch(action: Callable, success_message: String) -> void:
	var result: Dictionary = action.call()
	if bool(result.get("accepted", false)):
		_set_feedback(success_message)


func _set_feedback(message: String) -> void:
	_feedback = message
	_feedback_expires_msec = Time.get_ticks_msec() + 4000
	if _status != null: _status.text = _feedback


func _character_entry(model: Dictionary, class_id: String) -> Dictionary:
	for entry: Dictionary in model.get("available_characters", []):
		if String(entry.get("class_id", "")) == class_id: return entry
	return {}


func _class_portrait(class_id: String, extent: float = 68.0) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(extent, extent)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var character: String = "warrior" if class_id == "warrior" else "mage"
	var art_path: String = "res://assets/characters/%s/%s_idle_00.svg" % [character, character]
	portrait.texture = load(art_path) as Texture2D if ResourceLoader.exists(art_path) else null
	return portrait


func _set_boss_enraged(enraged: bool) -> void:
	# The original-art view patch exposes this method; soft-check it for the clean base.
	if _arena_view != null and _arena_view.has_method("set_boss_enraged"):
		_arena_view.call("set_boss_enraged", enraged)


func _panel() -> VBoxContainer:
	var panel := SurfaceStack.new()
	panel.surface = _stylebox(_PANEL, 12)
	panel.add_theme_constant_override("separation", 12)
	panel.add_theme_constant_override("margin_left", 18)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return panel


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.add_theme_color_override("font_color", _INK)
	button.add_theme_color_override("font_hover_color", Color("ffffff"))
	button.add_theme_stylebox_override("normal", _stylebox(Color("202a36"), 6))
	button.add_theme_stylebox_override("hover", _stylebox(Color("34404d"), 6))
	button.add_theme_stylebox_override("pressed", _stylebox(Color("45505d"), 6))
	button.add_theme_stylebox_override("disabled", _stylebox(Color("161c24"), 6))
	button.pressed.connect(action)
	return button


func _label(caption: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _bar(fraction: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 16
	bar.max_value = 1.0
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _stylebox(Color("080c10"), 5))
	bar.add_theme_stylebox_override("fill", _stylebox(color, 5))
	return bar


func _stylebox(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color("394451")
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box
