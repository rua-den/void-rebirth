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
var _inventory_scroll: ScrollContainer
var _inventory_toggle_button: Button
var _menu_inventory_button: Button
var _exp_label: Label
var _player_hp_label: Label
var _player_hp_bar: ProgressBar
var _boss_hp_label: Label
var _boss_hp_bar: ProgressBar
var _hostiles_label: Label
var _last_model: Dictionary = {}
var _layout_signature: String = ""
var _confirm_action: int = -1
var _feedback: String = ""
var _feedback_expires_msec: int = 0
var _inventory_open: bool = false
var _menu_inventory_open: bool = false
var _profile_ready: bool = false
var _pending_actions: Dictionary = {}
var _render_accumulator: float = 0.0
var _quit_checkpointed: bool = false
var _startup_load_failed: bool = false
var _quit_retry_required: bool = false
var _quit_button: Button
var _button_serial: int = 0


func _ready() -> void:
	_configure_quit_policy(get_tree())
	_game = MvpGame.new()
	_game.state_changed.connect(_on_state_changed)
	_game.simulation_advanced.connect(_on_simulation_advanced)
	_game.combat_action_requested.connect(_on_combat_action_requested)
	_game.event_published.connect(_on_event)
	_game.action_rejected.connect(_on_rejected)
	_game.action_completed.connect(_on_action_completed)
	_build_shell()
	var result: SaveLoadResult = _game.initialize()
	if result.status == SaveLoadResult.STATUS_FAILED or not result.has_profile():
		_startup_load_failed = true
		push_error("Profile load failed: %s" % result.diagnostics.summary())
		_feedback = "PROFILE LOAD FAILED  ·  %s  ·  QUIT WITHOUT SAVING" % result.diagnostics.summary()
		_feedback_expires_msec = 2147483647
		_refresh(_fallback_menu_model(), true)
		if _quit_button != null:
			_quit_button.text = "QUIT WITHOUT SAVING"
	else:
		_profile_ready = true
		_game.attach_clock(self)
		_refresh(_game.get_read_model(), true)


func _process(delta: float) -> void:
	if not _feedback.is_empty() and Time.get_ticks_msec() >= _feedback_expires_msec:
		_feedback = ""
		_refresh(_current_read_model())
	if _last_model.is_empty() or String(_last_model.get("app_state", "")) == "MENU": return
	_render_accumulator += delta
	if _render_accumulator >= 0.25:
		_render_accumulator = 0.0
		_refresh(_current_read_model())


func _exit_tree() -> void:
	if _game != null and _profile_ready and not _quit_checkpointed:
		_game.request_quit_checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _game != null:
		_attempt_checkpoint_and_quit()


func _configure_quit_policy(tree: SceneTree) -> void:
	if tree != null:
		tree.auto_accept_quit = false


func _attempt_checkpoint_and_quit() -> void:
	if not _profile_ready:
		if _startup_load_failed:
			_quit_checkpointed = true
			get_tree().quit()
		else:
			_set_feedback("PROFILE UNAVAILABLE  ·  CANNOT SAVE BEFORE QUIT")
		return
	var result: SaveResult = _game.request_quit_checkpoint()
	if result.succeeded():
		_quit_checkpointed = true
		get_tree().quit()
	else:
		_quit_checkpointed = false
		_quit_retry_required = true
		var detail: String = String(_last_model.get("save_notice", ""))
		if detail.is_empty():
			detail = result.diagnostics.summary()
		if detail.is_empty():
			detail = "Persistence did not confirm the save"
		_feedback = "SAVE FAILED  ·  %s  ·  RETRY SAVE & QUIT" % detail
		_feedback_expires_msec = 2147483647
		if _quit_button != null:
			_quit_button.text = "RETRY SAVE & QUIT"
		_update_status(_last_model)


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


func _refresh(model: Dictionary, force_rebuild: bool = false) -> void:
	_last_model = model.duplicate(true)
	_arena_view.visible = String(model.get("app_state", "MENU")) != "MENU"
	_arena_view.arena = _game.arena()
	var boss: Dictionary = model.get("boss", {})
	_set_boss_enraged(bool(boss.get("present", false)) and bool(boss.get("enraged", false)))
	var signature: String = _make_layout_signature(model)
	if force_rebuild or signature != _layout_signature:
		var old_scroll: int = 0 if _inventory_scroll == null else _inventory_scroll.scroll_vertical
		var focused: Control = get_viewport().gui_get_focus_owner()
		var focus_name: String = String(focused.name) if focused != null and is_ancestor_of(focused) else ""
		_layout_signature = signature
		_build_presentation(model)
		if _inventory_scroll != null:
			_inventory_scroll.set_deferred("scroll_vertical", old_scroll)
		if not focus_name.is_empty():
			call_deferred("_restore_focus", focus_name)
	else:
		_update_dynamic_hud(model)
	_update_status(model)


func _build_presentation(model: Dictionary) -> void:
	_button_serial = 0
	for child: Node in _header.get_children(): child.queue_free()
	for child: Node in _content.get_children(): child.queue_free()
	for child: Node in _footer.get_children():
		if child != _status: child.queue_free()
	_inventory_scroll = null
	_inventory_panel = null
	_inventory_toggle_button = null
	_menu_inventory_button = null
	_exp_label = null
	_player_hp_label = null
	_player_hp_bar = null
	_boss_hp_label = null
	_boss_hp_bar = null
	_hostiles_label = null
	var title := _label("VOID REBIRTH", 25, _INK)
	_header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(spacer)
	_header.add_child(_label("AREA 01  /  %s" % String(model.get("area_name", "THE ASHEN GATE")).to_upper(), 13, _ACCENT))
	var mode := String(model.get("app_state", "MENU"))
	_content.alignment = BoxContainer.ALIGNMENT_CENTER if mode == "MENU" else BoxContainer.ALIGNMENT_BEGIN
	if mode == "MENU": _show_menu(model)
	else: _show_combat(model)
	_footer.add_child(_label("1×  ·  IDLE COMBAT", 12, _MUTED))
	_quit_button = _button("RETRY SAVE & QUIT" if _quit_retry_required else "QUIT", _attempt_checkpoint_and_quit)
	_footer.add_child(_quit_button)
	_update_dynamic_hud(model)
	_update_status(model)


func _show_menu(model: Dictionary) -> void:
	_menu_panel = _panel()
	_menu_panel.custom_minimum_size.x = 360
	_menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
		pick.name = "Select_%s" % class_id
		pick.disabled = not _profile_ready
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pick)
	_menu_panel.add_child(_label("AREA", 13, _ACCENT))
	for area: Dictionary in model.get("areas", []):
		var id: String = String(area.get("area_id", "area_01"))
		var available: bool = bool(area.get("selectable", false))
		var selected: bool = String(model.get("area_id", "area_01")) == id
		var area_title: String = String(area.get("display_name", id)).to_upper()
		if not available:
			var unlock_state: String = "UNLOCKED" if bool(area.get("unlocked", false)) else "LOCKED"
			area_title = id.to_upper() + "  ·  " + unlock_state + "  ·  COMING SOON"
		var area_caption: String = area_title + ("  ✓" if selected else "")
		if available: area_caption += "  ·  PLAYABLE"
		var area_button := _button(area_caption, func():
			if available: _game.select_area(StringName(id))
		)
		area_button.name = "Area_%s" % id
		area_button.set_meta("area_id", StringName(id))
		area_button.disabled = not available or not _profile_ready
		_menu_panel.add_child(area_button)
	var level_line := _label("LEVEL %02d     EXP  %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 13, _INK)
	_menu_panel.add_child(level_line)
	var start_button := _button("CONTINUE  /  START", func(): _dispatch(_game.start_run, "Run started"))
	start_button.name = "StartRun"
	start_button.disabled = not _profile_ready
	_menu_panel.add_child(start_button)
	_menu_inventory_button = _button("%s PACK  ·  %d / 24" % ["CLOSE" if _menu_inventory_open else "OPEN", model.get("inventory", []).size()], _toggle_menu_inventory)
	_menu_inventory_button.name = "MenuInventory"
	_menu_inventory_button.disabled = not _profile_ready
	_menu_panel.add_child(_menu_inventory_button)
	var help := _panel()
	help.custom_minimum_size.x = 450
	_content.add_child(help)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	if _menu_inventory_open:
		_inventory_panel = _build_inventory_panel(model)
		_inventory_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_content.add_child(_inventory_panel)


func _show_combat(model: Dictionary) -> void:
	_combat_panel = _panel()
	_combat_panel.custom_minimum_size.x = 300
	_content.add_child(_combat_panel)
	var mode: String = String(model.get("run_mode", "CONQUEST"))
	var wave: int = int(model.get("wave", 1))
	var total: int = int(model.get("wave_total", 30))
	_combat_panel.add_child(_label("FARM  ·  CYCLE %d" % int(model.get("farm_cycle", 0)) if mode == "FARM" else "CONQUEST  ·  WAVE %02d / %02d" % [wave, total], 14, _ACCENT))
	_exp_label = _label("LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))], 14, _INK)
	_combat_panel.add_child(_exp_label)
	if String(model.get("run_phase", "")) == "INTERMISSION":
		_combat_panel.add_child(_label("INTERMISSION  ·  NEXT WAVE PREPARING", 12, _MUTED))
	var player: Dictionary = model.get("player", {})
	if not player.is_empty():
		_player_hp_label = _label("VANGUARD   %d / %d HP" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))], 13, _INK)
		_combat_panel.add_child(_player_hp_label)
		_player_hp_bar = _bar(float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1))), Color("65b982"))
		_combat_panel.add_child(_player_hp_bar)
	var boss: Dictionary = model.get("boss", {})
	if bool(boss.get("present", false)):
		_boss_hp_label = _label("HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else ""), 14, Color("e28d67"))
		_combat_panel.add_child(_boss_hp_label)
		_boss_hp_bar = _bar(float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1))), Color("d77750"))
		_combat_panel.add_child(_boss_hp_bar)
	_hostiles_label = _label("%d HOSTILES" % model.get("enemies", []).size(), 12, _MUTED)
	_combat_panel.add_child(_hostiles_label)
	_inventory_toggle_button = _button("%s INVENTORY  ·  %d / 24" % ["CLOSE" if _inventory_open else "OPEN", model.get("inventory", []).size()], _toggle_inventory)
	_inventory_toggle_button.name = "CombatInventory"
	_inventory_toggle_button.disabled = not _profile_ready or String(model.get("app_state", "")) == "FAILED"
	_combat_panel.add_child(_inventory_toggle_button)
	_inventory_panel = _build_inventory_panel(model)
	_inventory_panel.visible = _inventory_open and String(model.get("app_state", "")) != "FAILED"
	_content.add_child(_inventory_panel)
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
		actions.add_child(_button("LEAVE RUN", func(): _dispatch(_game.leave_run, "Returned to menu · progress saved")))
	else:
		actions.add_child(_button("STOP  ·  SAVE & MENU", func(): _dispatch(_game.stop_run, "Returned to menu · progress saved")))


func _toggle_inventory() -> void:
	# Keep the pack closed during normal combat so the central arena stays visible.
	_inventory_open = not _inventory_open
	if _inventory_panel != null: _inventory_panel.visible = _inventory_open and String(_last_model.get("app_state", "")) != "FAILED"
	if _inventory_toggle_button != null:
		_inventory_toggle_button.text = "%s INVENTORY  ·  %d / 24" % ["CLOSE" if _inventory_open else "OPEN", _last_model.get("inventory", []).size()]
	_layout_signature = _make_layout_signature(_last_model)


func _toggle_menu_inventory() -> void:
	if not _profile_ready: return
	if _confirm_action >= 0:
		_game.cancel_discard(_confirm_action)
		_confirm_action = -1
	_menu_inventory_open = not _menu_inventory_open
	_refresh(_current_read_model(), true)


func _build_inventory_panel(model: Dictionary) -> VBoxContainer:
	var panel := _panel()
	panel.name = "PackAndEquipment"
	panel.custom_minimum_size.x = 420
	if String(model.get("app_state", "MENU")) != "MENU":
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(_label("PACK & EQUIPMENT", 15, _ACCENT))
	var stats: Dictionary = model.get("stats", {})
	panel.add_child(_label("HP %d    ATK %d    DEF %d" % [stats.get("max_hp", 0), stats.get("attack", 0), stats.get("defense", 0)], 12, _INK))
	var equipment: Dictionary = model.get("equipment", {})
	for slot: String in ["weapon", "armor", "trinket"]:
		var equipped: Dictionary = equipment.get(slot, {})
		var line := HBoxContainer.new()
		panel.add_child(line)
		line.add_child(_label("%s  %s" % [slot.to_upper(), String(equipped.get("template_id", "EMPTY"))], 12, _INK))
		if not equipped.is_empty():
			var unequip := _button("UNEQUIP", func(): _dispatch(func(): return _game.unequip(StringName(slot)), "Equipment updated"))
			unequip.name = "Unequip_%s" % slot
			unequip.disabled = not _profile_ready or String(model.get("app_state", "")) == "FAILED"
			line.add_child(unequip)
	var inventory: Array = model.get("inventory", [])
	_inventory_scroll = ScrollContainer.new()
	_inventory_scroll.name = "InventoryScroll"
	_inventory_scroll.custom_minimum_size = Vector2(0, 440)
	_inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(_inventory_scroll)
	var inventory_rows := VBoxContainer.new()
	inventory_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inventory_scroll.add_child(inventory_rows)
	for entry: Dictionary in inventory:
		var row := HBoxContainer.new()
		inventory_rows.add_child(row)
		row.add_child(_label(String(entry.get("template_id", "item")), 12, _INK))
		var item_id: String = String(entry.get("item_instance_id", ""))
		var equip_button := _button("EQUIP", func(): _dispatch(func(): return _game.equip(item_id), "Equipment updated"))
		equip_button.name = "Equip_%s" % item_id
		equip_button.disabled = not _profile_ready or String(model.get("app_state", "")) == "FAILED"
		row.add_child(equip_button)
		var discard_button := _button("DISCARD", func(): _begin_discard(item_id))
		discard_button.name = "Discard_%s" % item_id
		discard_button.disabled = not _profile_ready or String(model.get("app_state", "")) == "FAILED"
		row.add_child(discard_button)
	if _confirm_action >= 0:
		var confirm := _button("CONFIRM DISCARD", func(): _dispatch(func(): return _game.confirm_discard(_confirm_action), "Item discarded"); _confirm_action = -1)
		confirm.name = "ConfirmDiscard"
		panel.add_child(confirm)
		var cancel := _button("CANCEL", func(): _dispatch(func(): return _game.cancel_discard(_confirm_action), "Discard cancelled"); _confirm_action = -1)
		cancel.name = "CancelDiscard"
		panel.add_child(cancel)
	return panel


func _begin_discard(item_id: String) -> void:
	if not _profile_ready: return
	var result: Dictionary = _game.discard(item_id)
	if result.get("reason") == &"confirmation_required":
		_confirm_action = int(result.action_id)
		_set_feedback("Confirm permanent discard?")
		_refresh(_current_read_model(), true)


func _on_state_changed(model: Dictionary) -> void:
	var previous_state: String = String(_last_model.get("app_state", ""))
	var previous_character: String = String(_last_model.get("selected_character_id", ""))
	var previous_mode: String = String(_last_model.get("run_mode", ""))
	_last_model = model.duplicate(true)
	var current_state: String = String(model.get("app_state", ""))
	var current_character: String = String(model.get("selected_character_id", ""))
	var current_mode: String = String(model.get("run_mode", ""))
	var profile_boundary: bool = previous_character != current_character
	var run_boundary: bool = previous_mode != current_mode or previous_state in ["MENU", "FAILED"] or current_state in ["MENU", "FAILED"]
	if (profile_boundary or run_boundary) and _arena_view != null and _game != null:
		_arena_view.render(_game.snapshot())
	if profile_boundary or run_boundary:
		if _confirm_action >= 0 and _profile_ready: _game.cancel_discard(_confirm_action)
		_confirm_action = -1
	if profile_boundary or run_boundary:
		_inventory_open = false
		if current_state != "MENU" or profile_boundary:
			_menu_inventory_open = false
	_refresh(_last_model)


func _on_simulation_advanced(snapshot: SimulationSnapshot) -> void:
	if _arena_view != null:
		_arena_view.render(snapshot)


func _on_combat_action_requested(actor_ref: ActorRef) -> void:
	if _arena_view != null and _arena_view.has_method("play_combat_action"):
		_arena_view.call("play_combat_action", actor_ref)


func _on_event(event: Dictionary) -> void:
	if String(event.get("type", "")) == "boss_enraged":
		_set_boss_enraged(true)
	if String(event.get("type", "")) == "enemy_reward":
		var loot: String = String(event.get("loot_status", ""))
		var earned: String = "EXP +%d" % int(event.get("exp", 0))
		if loot == "admitted": earned += "  ·  FOUND " + String(event.get("loot_template_id", "ITEM")).to_upper()
		elif loot == "rejected": earned += "  ·  INVENTORY FULL — %s LOST" % String(event.get("loot_template_id", "LOOT")).to_upper()
		_set_feedback(earned)


func _on_rejected(_id: int, command: StringName, reason: StringName) -> void:
	_set_feedback("%s REJECTED  ·  %s" % [String(command).to_upper(), String(reason).replace("_", " ").to_upper()])


func _on_action_completed(action_id: int, command: StringName, succeeded: bool, reason: StringName) -> void:
	var pending: Dictionary = _pending_actions.get(action_id, {})
	if pending.is_empty(): return
	_pending_actions.erase(action_id)
	var completion: String = ""
	if succeeded:
		var save_notice: String = String(_last_model.get("save_notice", ""))
		completion = save_notice if not save_notice.is_empty() else String(pending.get("success_message", "Action completed"))
	else:
		completion = "%s REJECTED  ·  %s" % [String(command).to_upper(), String(reason).replace("_", " ").to_upper()]
	if not _pending_actions.is_empty():
		completion += "  ·  %d OTHER ACTION(S) PENDING" % _pending_actions.size()
	_set_feedback(completion)


func _dispatch(action: Callable, success_message: String) -> void:
	if not _profile_ready:
		_set_feedback("PROFILE UNAVAILABLE  ·  ACTION NOT SENT")
		return
	var result: Dictionary = action.call()
	if bool(result.get("accepted", false)):
		if String(result.get("reason", "")) == "queued_for_step":
			_pending_actions[int(result.get("action_id", -1))] = {"success_message": success_message}
			_set_pending_feedback()
		else:
			var save_notice: String = String(_last_model.get("save_notice", ""))
			_set_feedback(save_notice if not save_notice.is_empty() else success_message)


func _set_feedback(message: String) -> void:
	_feedback = message
	_feedback_expires_msec = Time.get_ticks_msec() + 4000 if _pending_actions.is_empty() else 2147483647
	if _status != null: _status.text = _feedback


func _set_pending_feedback() -> void:
	_set_feedback("ACTION PENDING  ·  APPLYING AT NEXT SIMULATION STEP")


func _make_layout_signature(model: Dictionary) -> String:
	var shape: Dictionary = {}
	for key: String in [
		"app_state", "selected_character_id", "class_id", "area_id", "area_name", "areas",
		"available_characters", "run_mode", "wave", "wave_total", "farm_cycle", "run_phase",
		"time_scale", "inventory", "equipment", "stats"
	]:
		shape[key] = model.get(key)
	var boss: Dictionary = model.get("boss", {})
	shape["boss_present"] = bool(boss.get("present", false))
	shape["boss_enraged"] = bool(boss.get("enraged", false))
	shape["menu_inventory_open"] = _menu_inventory_open
	shape["inventory_open"] = _inventory_open
	shape["confirm_action"] = _confirm_action
	return JSON.stringify(shape)


func _update_dynamic_hud(model: Dictionary) -> void:
	if _exp_label != null:
		_exp_label.text = "LEVEL %02d    EXP %d / %d" % [int(model.get("level", 1)), int(model.get("exp", 0)), int(model.get("exp_to_next", 24))]
	var player: Dictionary = model.get("player", {})
	if _player_hp_label != null:
		if player.is_empty():
			_player_hp_label.text = "VANGUARD  ·  DEFEATED"
			if _player_hp_bar != null: _player_hp_bar.value = 0.0
		else:
			_player_hp_label.text = "VANGUARD   %d / %d HP" % [int(player.get("hp", 0)), int(player.get("max_hp", 1))]
			if _player_hp_bar != null: _player_hp_bar.value = float(player.get("hp", 0)) / maxf(1.0, float(player.get("max_hp", 1)))
	var boss: Dictionary = model.get("boss", {})
	if _boss_hp_label != null and bool(boss.get("present", false)):
		_boss_hp_label.text = "HOLLOW WARDEN%s" % ("  ·  ENRAGED" if bool(boss.get("enraged", false)) else "")
		if _boss_hp_bar != null: _boss_hp_bar.value = float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1)))
	if _hostiles_label != null:
		_hostiles_label.text = "%d HOSTILES" % model.get("enemies", []).size()
	if _inventory_toggle_button != null:
		_inventory_toggle_button.text = "%s INVENTORY  ·  %d / 24" % ["CLOSE" if _inventory_open else "OPEN", model.get("inventory", []).size()]
	if _menu_inventory_button != null:
		_menu_inventory_button.text = "%s PACK  ·  %d / 24" % ["CLOSE" if _menu_inventory_open else "OPEN", model.get("inventory", []).size()]


func _update_status(model: Dictionary) -> void:
	var notice: String = String(model.get("save_notice", ""))
	var message: String = String(model.get("last_message", ""))
	_status.text = notice if not notice.is_empty() else (_feedback if not _feedback.is_empty() else (message if not message.is_empty() else "LOCAL PROFILE  ·  READY"))


func _current_read_model() -> Dictionary:
	return _game.get_read_model() if _profile_ready else _fallback_menu_model()


func _fallback_menu_model() -> Dictionary:
	return {
		"app_state": "MENU", "selected_character_id": "player_warrior", "class_id": "warrior",
		"available_characters": [
			{"class_id": "warrior", "level": 1}, {"class_id": "mage", "level": 1}
		],
		"level": 1, "exp": 0, "exp_to_next": 24, "area_id": "area_01",
		"area_name": "The Hollow Reach", "area_status": "playable",
		"areas": [
			{"area_id": "area_01", "display_name": "The Hollow Reach", "unlocked": true, "selectable": true, "playable": true},
			{"area_id": "area_02", "display_name": "Coming soon", "unlocked": false, "selectable": false, "playable": false}
		],
		"run_mode": "NONE", "wave": 1, "wave_total": 30, "farm_cycle": 0,
		"run_phase": "", "time_scale": 1, "player": {}, "enemies": [],
		"inventory": [], "equipment": {}, "stats": {}, "boss": {"present": false},
		"save_notice": _feedback, "last_message": ""
	}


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
	_button_serial += 1
	button.name = "ActionButton_%03d" % _button_serial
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


func _restore_focus(control_name: String) -> void:
	var target: Control = find_child(control_name, true, false) as Control
	if target != null and target.is_visible_in_tree(): target.grab_focus()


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
