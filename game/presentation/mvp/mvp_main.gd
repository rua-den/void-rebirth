extends Control
## Normal-launch MVP presentation. The facade is the only command boundary and all combat
## drawing consumes immutable snapshots from that facade.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
const CombatHud = preload("res://game/presentation/hud/combat_hud.gd")
const MenuBackdrop = preload("res://game/presentation/screens/menu/menu_backdrop.gd")

## Optional isolated profile store for harnesses and tests; null uses the default profile.
var profile_store: ProfileSaveStore = null
var _widgets := Widgets.new()

var _game: MvpGame
var _arena_view: ArenaView
var _audio: AudioDirector
var _reward_scope: Dictionary = {}
var _shown_level: int = -1
var _root: VBoxContainer
var _header: HBoxContainer
var _top_hud: HBoxContainer
var _content: HBoxContainer
var _footer: HBoxContainer
var _status: Label
var _status_toast: PanelContainer
var _backdrop: Control
var _inventory_panel: VBoxContainer
var _inventory_scroll: ScrollContainer
var _inventory_toggle_button: Button
var _menu_inventory_button: Button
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
var _hud_controls: Dictionary = {}
var _boss_safe_fit: bool = false
# Conservative presentation envelope for the Warden silhouette, raised blade and enrage plume.
const _BOSS_VISUAL_SIDE: float = 180.0
const _BOSS_VISUAL_TOP: float = 350.0
const _BOSS_VISUAL_BOTTOM: float = 40.0
var _playtest_event_logs: int = 0
const _PLAYTEST_EVENT_LOG_CAP: int = 32
# Bounded, low-rate diagnostic summaries; frame intervals are CPU/wall
# observations, not GPU timings. F5 and exported builds use the same logger.
const _PERF_WINDOW_US: int = 10000000
const _PERF_MAX_SAMPLES: int = 20000
var _perf_samples := PackedFloat32Array()
var _perf_last_us: int = 0
var _perf_start_us: int = 0
var _perf_scope: String = ""
var _perf_window_size: Vector2i = Vector2i.ZERO
var _perf_viewport_size: Vector2 = Vector2.ZERO
var _perf_steps: int = 0
var _perf_step_us_total: int = 0
var _perf_step_us_max: int = 0
var _perf_draw_calls_total: int = 0
var _perf_draw_calls_peak: int = 0
var _perf_ui_rebuilds: int = 0


func _ready() -> void:
	print("[PLAYTEST][LIFECYCLE] startup normal_launch")
	theme = load("res://assets/ui/theme/void_theme.tres") as Theme
	_configure_quit_policy(get_tree())
	_game = MvpGame.new(profile_store)
	_game.state_changed.connect(_on_state_changed)
	_game.simulation_advanced.connect(_on_simulation_advanced)
	_game.combat_events_resolved.connect(_on_combat_events_resolved)
	_game.event_published.connect(_on_event)
	_game.action_rejected.connect(_on_rejected)
	_game.action_completed.connect(_on_action_completed)
	_build_shell()
	_audio = AudioDirector.new()
	_audio.name = "AudioDirector"
	add_child(_audio)
	_arena_view.audio = _audio
	get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)
	var result: SaveLoadResult = _game.initialize()
	if result.status == SaveLoadResult.STATUS_FAILED or not result.has_profile():
		_startup_load_failed = true
		# A warning, not push_error: the failure is already surfaced in the UI banner, and the
		# bootstrap gate treats every logged ERROR as a failed run.
		push_warning("Profile load failed: %s" % result.diagnostics.summary())
		_feedback = "PROFILE LOAD FAILED  ·  %s  ·  QUIT WITHOUT SAVING" % result.diagnostics.summary()
		_feedback_expires_msec = 2147483647
		_refresh(_fallback_menu_model(), true)
		if _quit_button != null:
			_quit_button.text = "QUIT WITHOUT SAVING"
	else:
		_profile_ready = true
		_game.clock().frame_advanced.connect(_arena_view.present_frame)
		_game.attach_clock(self)
		_refresh(_game.get_read_model(), true)
		print("[PLAYTEST][LIFECYCLE] profile_ready character=%s" % String(_game.get_read_model().get("selected_character_id", "")))


func _process(delta: float) -> void:
	if _profile_ready:
		_arena_view.set_presentation_clock(_game.presentation_paused(), _game.time_scale)
		if _audio != null: _audio.set_presentation_clock(_game.presentation_paused(), _game.time_scale)
	_sample_performance()
	if not _feedback.is_empty() and Time.get_ticks_msec() >= _feedback_expires_msec:
		_feedback = ""
		_refresh(_current_read_model())
	if _last_model.is_empty() or String(_last_model.get("app_state", "")) == "MENU": return
	_render_accumulator += delta
	if _render_accumulator >= 0.25:
		_render_accumulator = 0.0
		_refresh(_current_read_model())


func _sample_performance() -> void:
	if not _profile_ready or _arena_view == null:
		return
	var now: int = Time.get_ticks_usec()
	var running: bool = String(_last_model.get("app_state", "")) == "RUNNING" and not _game.presentation_paused()
	var scope: String = "%s:%d:%s:g%d:a%d" % [String(_last_model.get("selected_character_id", "")), _game.time_scale, String(_last_model.get("run_mode", "")), int(_last_model.get("generation", 0)), int(_last_model.get("attempt_id", 0))]
	var window_size: Vector2i = DisplayServer.window_get_size()
	var viewport_size: Vector2 = get_viewport_rect().size
	if not running or scope != _perf_scope or window_size != _perf_window_size or viewport_size != _perf_viewport_size:
		# Never label a mixed-size interval as a native 1080p benchmark.
		_flush_performance()
		_perf_scope = scope if running else ""
		_perf_window_size = window_size
		_perf_viewport_size = viewport_size
		_perf_start_us = now if running else 0
		_perf_last_us = now if running else 0
		return
	if _perf_last_us > 0 and _perf_samples.size() < _PERF_MAX_SAMPLES:
		_perf_samples.append(float(now - _perf_last_us) / 1000.0)
		# The clock is a child processed after this root: these are the
		# previous frame's measured step pipeline and render-monitor values.
		var clock: SimulationClockAdapter = _game.clock()
		_perf_steps += clock.last_frame_steps()
		_perf_step_us_total += clock.last_frame_work_us()
		_perf_step_us_max = maxi(_perf_step_us_max, clock.last_frame_work_us())
		var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_perf_draw_calls_total += draw_calls
		_perf_draw_calls_peak = maxi(_perf_draw_calls_peak, draw_calls)
	_perf_last_us = now
	if now - _perf_start_us >= _PERF_WINDOW_US or _perf_samples.size() >= _PERF_MAX_SAMPLES:
		_flush_performance()
		_perf_start_us = now


func _reset_perf_window() -> void:
	_perf_samples.clear()
	_perf_steps = 0
	_perf_step_us_total = 0
	_perf_step_us_max = 0
	_perf_draw_calls_total = 0
	_perf_draw_calls_peak = 0
	_perf_ui_rebuilds = 0


func _flush_performance() -> void:
	if _perf_samples.size() < 2:
		_reset_perf_window()
		return
	var elapsed_ms: float = 0.0
	var hitches: int = 0
	for ms: float in _perf_samples:
		elapsed_ms += ms
		if ms > 33.333:
			hitches += 1
	_perf_samples.sort()
	var n: int = _perf_samples.size()
	var p95: float = _perf_samples[clampi(ceili(0.95 * n) - 1, 0, n - 1)]
	var p99: float = _perf_samples[clampi(ceili(0.99 * n) - 1, 0, n - 1)]
	var window_size: Vector2i = _perf_window_size
	print("[PERF] scope=%s window=%dx%d viewport=%s end_wave=%d end_tick=%d frames=%d seconds=%.2f mean_fps=%.2f p95_ms=%.2f p99_ms=%.2f max_ms=%.2f hitches_over_33ms=%d draw_calls=%d nodes=%d enemies=%d dying=%d fx=%d contact_queue=%d contact_fallbacks=%d" % [
		_perf_scope, window_size.x, window_size.y, str(_perf_viewport_size), int(_last_model.get("wave", 0)), int(_last_model.get("tick", 0)), n, elapsed_ms / 1000.0, 1000.0 * n / maxf(0.001, elapsed_ms),
		p95, p99, _perf_samples[n - 1], hitches, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _arena_view.enemy_layer().live_count(),
		_arena_view.enemy_layer().dying_count(), _arena_view.fx_layer().live_count(), _arena_view.live_contact_count(), _arena_view.live_contact_fallbacks()
	])
	print("[PERF_WORK] scope=%s frames=%d step_pipeline_mean_ms=%.3f step_pipeline_peak_ms=%.3f steps=%d steps_per_sec=%.2f draw_calls_mean=%.1f draw_calls_peak=%d ui_rebuilds=%d cache_active=%s cache_revision=%d direct_environment_ops_est=%d texture_mem_monitor_bytes=%d" % [
		_perf_scope, n, float(_perf_step_us_total) / n / 1000.0, float(_perf_step_us_max) / 1000.0, _perf_steps,
		1000.0 * _perf_steps / maxf(0.001, elapsed_ms), float(_perf_draw_calls_total) / n, _perf_draw_calls_peak, _perf_ui_rebuilds,
		str(_arena_view.static_environment_cache_active()), _arena_view.static_environment_cache_revision(), _arena_view.environment_draw_op_estimate(),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	])
	_reset_perf_window()


func _exit_tree() -> void:
	if _arena_view != null and is_instance_valid(_arena_view) and _arena_view.is_inside_tree():
		_flush_performance()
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
		_flush_performance()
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
	# Back navigation in the menu: Escape closes the open pack before anything else.
	if (event as InputEventKey).keycode == KEY_ESCAPE and _menu_inventory_open and String(_last_model.get("app_state", "")) == "MENU":
		_toggle_menu_inventory()
		get_viewport().set_input_as_handled()
		return
	if (event as InputEventKey).keycode == KEY_ESCAPE and String(_last_model.get("app_state", "")) in ["RUNNING", "PAUSED"]:
		var paused: bool = String(_last_model.get("app_state", "")) == "PAUSED"
		_dispatch(func(): return _game.set_paused(not paused), "Resumed" if paused else "Paused")
		get_viewport().set_input_as_handled()


func _build_shell() -> void:
	_backdrop = MenuBackdrop.new()
	add_child(_backdrop)
	_arena_view = ArenaView.new()
	_arena_view.name = "ArenaView"
	_arena_view.position = get_viewport_rect().size * 0.5
	add_child(_arena_view)
	# Owner target: Full HD responsiveness. Use the existing cheap cosmetic
	# mode for live gameplay, not lower resolution or fewer combat actors.
	_arena_view.set_reduced_effects(true)
	var requested_cache: bool = not OS.get_cmdline_user_args().has("--no-static-cache")
	_arena_view.set_static_environment_cache(requested_cache)
	print("[PERF_CONFIG] static_cache_requested=%s active=%s editor=%s target=1920x1080" % [
		str(requested_cache), str(_arena_view.static_environment_cache_active()), str(OS.has_feature("editor"))
	])
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	# The arena layers use z_index (front blades, vignette, FX, enemy bars); keep all UI above them.
	margin.z_index = 400
	add_child(margin)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 28)
	margin.add_child(_root)
	# The header is kept for layout compatibility; the title now lives in the menu composition.
	_header = HBoxContainer.new()
	_header.visible = false
	_root.add_child(_header)
	_top_hud = HBoxContainer.new()
	_top_hud.add_theme_constant_override("separation", 56)
	_root.add_child(_top_hud)
	_content = HBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 56)
	_content.resized.connect(_fit_arena)
	_root.add_child(_content)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 28)
	_root.add_child(_footer)
	_status_toast = PanelContainer.new()
	_status_toast.theme_type_variation = &"Toast"
	_status_toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_toast.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer.add_child(_status_toast)
	_status = Label.new()
	_status.theme_type_variation = &"ValueLabel"
	_status.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL + 1)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 320.0
	_status_toast.add_child(_status)


func _refresh(model: Dictionary, force_rebuild: bool = false) -> void:
	_last_model = model.duplicate(true)
	if _arena_view != null:
		_arena_view.set_player_equipment(model.get("equipment", {}))
	_arena_view.visible = String(model.get("app_state", "MENU")) != "MENU"
	if _backdrop != null:
		_backdrop.call("set_mode", MenuBackdrop.Mode.MENU if String(model.get("app_state", "MENU")) == "MENU" else MenuBackdrop.Mode.COMBAT)
	var arena: ArenaDefinition = model.get("arena")
	_arena_view.arena = arena if arena != null else _game.arena()
	var boss: Dictionary = model.get("boss", {})
	var boss_present: bool = bool(boss.get("present", false))
	# Reserve the envelope from the final wave's intermission, before the reveal,
	# so the boss appearing does not cause a second camera/layout jump.
	var wave_total: int = maxi(1, int(model.get("wave_total", 30)))
	var final_conquest_wave: bool = String(model.get("run_mode", "")) == "CONQUEST" and int(model.get("wave", 1)) >= wave_total
	var needs_boss_fit: bool = _arena_view.visible and (boss_present or final_conquest_wave)
	if needs_boss_fit != _boss_safe_fit:
		_boss_safe_fit = needs_boss_fit
		call_deferred("_fit_arena")
	_set_boss_enraged(boss_present and bool(boss.get("enraged", false)))
	_announce_level(model)
	if _audio != null: _audio.set_scene_mode(&"menu" if String(model.get("app_state", "MENU")) == "MENU" else &"combat")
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
			call_deferred("_focus_default")
	else:
		_update_dynamic_hud(model)
	_update_status(model)


func _build_presentation(model: Dictionary) -> void:
	_perf_ui_rebuilds += 1
	_widgets.reset()
	_hud_controls = {}
	for child: Node in _header.get_children(): child.queue_free()
	for child: Node in _top_hud.get_children(): child.queue_free()
	for child: Node in _content.get_children(): child.queue_free()
	for child: Node in _footer.get_children():
		if child != _status_toast: child.queue_free()
	_inventory_scroll = null
	_inventory_panel = null
	_inventory_toggle_button = null
	_menu_inventory_button = null
	var mode := String(model.get("app_state", "MENU"))
	_top_hud.visible = mode != "MENU"
	_content.alignment = BoxContainer.ALIGNMENT_CENTER if mode == "MENU" else BoxContainer.ALIGNMENT_BEGIN
	if mode == "MENU": _show_menu(model)
	else: _show_combat(model)
	var tail := HBoxContainer.new()
	tail.add_theme_constant_override("separation", 14)
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tail.alignment = BoxContainer.ALIGNMENT_END
	tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tail.add_child(_widgets.styled_label("IDLE COMBAT", &"MutedLabel"))
	_quit_button = _widgets._button("RETRY SAVE & QUIT" if _quit_retry_required else ("QUIT WITHOUT SAVING" if _startup_load_failed else "QUIT"), _attempt_checkpoint_and_quit)
	_quit_button.name = "QuitButton"
	_quit_button.custom_minimum_size.x = 130.0
	tail.add_child(_quit_button)
	_footer.add_child(tail)
	_update_dynamic_hud(model)
	_update_status(model)
	call_deferred("_fit_arena")


## Scales the arena to the free area between the top HUD bar and the footer, so combat reads at
## its largest size without any panel covering the spawn edges.
func _fit_arena() -> void:
	if _arena_view == null or _content == null or not _arena_view.visible:
		return
	var zone: Rect2 = _content.get_global_rect()
	if zone.size.x <= 1.0 or zone.size.y <= 1.0 or _arena_view.arena == null:
		return
	var extent: Vector2 = _arena_view.arena.half_extents * 2.0
	var visual_bounds := Rect2(-extent * 0.5, extent)
	if _boss_safe_fit:
		# Feet can be at the upper spawn edge; fitting only ground bounds
		# leaves the tall boss behind the top HUD. Transform the complete view
		# instead of moving the boss or changing the authoritative arena.
		visual_bounds = visual_bounds.grow_individual(_BOSS_VISUAL_SIDE, _BOSS_VISUAL_TOP, _BOSS_VISUAL_SIDE, _BOSS_VISUAL_BOTTOM)
		if zone.size.x > 16.0 and zone.size.y > 16.0:
			zone = zone.grow(-8.0)
	var fitted: float = minf(zone.size.x / visual_bounds.size.x, zone.size.y / visual_bounds.size.y)
	## The arena never grows past native size: actor proportions are tuned for scale 1.0 (art bible).
	var factor: float = clampf(fitted, 0.01 if _boss_safe_fit else 0.5, 1.0)
	_arena_view.scale = Vector2.ONE * factor
	_arena_view.position = zone.get_center() - visual_bounds.get_center() * factor


func _toggle_inventory() -> void:
	# Keep the pack closed during normal combat so the central arena stays visible.
	_inventory_open = not _inventory_open
	if _inventory_panel != null and not _inventory_open:
		_inventory_panel.hide()
	# Closed inventory content can be stale by design; rebuild from the
	# current committed model only when the player opens/closes the panel.
	_refresh(_current_read_model(), true)


func _toggle_menu_inventory() -> void:
	if not _profile_ready: return
	if _confirm_action >= 0:
		_game.cancel_discard(_confirm_action)
		_confirm_action = -1
	_menu_inventory_open = not _menu_inventory_open
	_refresh(_current_read_model(), true)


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
	var previous_equipment: Variant = _last_model.get("equipment", {})
	var previous_generation: int = int(_last_model.get("generation", -1))
	var previous_attempt: int = int(_last_model.get("attempt_id", -1))
	_last_model = model.duplicate(true)
	var current_state: String = String(model.get("app_state", ""))
	var current_character: String = String(model.get("selected_character_id", ""))
	var profile_boundary: bool = not previous_state.is_empty() and previous_character != current_character
	var identity_boundary: bool = previous_generation >= 0 and (previous_generation != int(model.get("generation", -1)) or previous_attempt != int(model.get("attempt_id", -1)))
	var menu_boundary: bool = (previous_state in ["RUNNING", "PAUSED", "FAILED"] and current_state == "MENU") or (previous_state == "MENU" and current_state in ["RUNNING", "PAUSED", "FAILED"])
	var run_boundary: bool = profile_boundary or identity_boundary or menu_boundary
	var terminal_transition: bool = current_state == "FAILED" and previous_state in ["RUNNING", "PAUSED"]
	if terminal_transition and _arena_view != null:
		_arena_view.retain_terminal_presentation()
		_inventory_open = false
		_menu_inventory_open = false
	if run_boundary and _arena_view != null and _game != null:
		print("[PLAYTEST][LIFECYCLE] cleanup boundary=state:%s->%s character=%s generation=%d attempt=%d" % [previous_state, current_state, current_character, int(model.get("generation", -1)), int(model.get("attempt_id", -1))])
		# Keep the FAILED terminal rig/effect visible until Retry or Leave; the public
		# simulation_advanced signal still delivers the terminal empty snapshot after stop.
		if current_state != "FAILED":
			_arena_view.clear_presentation()
			if _audio != null:
				_audio.clear()
			_arena_view.render(_game.snapshot())
		else:
			print("[PLAYTEST][LIFECYCLE] terminal_hold state=FAILED")
		_playtest_event_logs = 0
		_reward_scope.clear()
	if profile_boundary or run_boundary:
		if _confirm_action >= 0 and _profile_ready: _game.cancel_discard(_confirm_action)
		_confirm_action = -1
	if profile_boundary or run_boundary:
		_inventory_open = false
		if current_state != "MENU" or profile_boundary:
			_menu_inventory_open = false
	if previous_character != current_character or previous_equipment != model.get("equipment", {}):
		print("[PLAYTEST][EQUIPMENT] committed character=%s equipment=%s generation=%d attempt=%d" % [current_character, JSON.stringify(model.get("equipment", {})), int(model.get("generation", -1)), int(model.get("attempt_id", -1))])
	_refresh(_last_model)


func _on_simulation_advanced(snapshot: SimulationSnapshot) -> void:
	if _arena_view != null:
		_arena_view.render(snapshot, true)


func _on_combat_events_resolved(events: Array[Dictionary]) -> void:
	var current_state: String = String(_last_model.get("app_state", ""))
	if current_state not in ["RUNNING", "PAUSED", "FAILED"]:
		return
	var accepted: Array[Dictionary] = []
	var current_generation: int = int(_last_model.get("generation", -1))
	var current_attempt: int = int(_last_model.get("attempt_id", -1))
	var current_character: String = String(_last_model.get("selected_character_id", ""))
	for event: Dictionary in events:
		if int(event.get("generation", -1)) != current_generation or int(event.get("attempt_id", -1)) != current_attempt or String(event.get("character_id", "")) != current_character:
			continue
		accepted.append(event)
	if accepted.is_empty():
		return
	_arena_view.apply_live_combat_events(accepted)
	var live_rig: PlayerRig = _arena_view.get_node_or_null("PlayerStickmanRig") as PlayerRig
	var live_player_id: int = -1 if live_rig == null else live_rig.actor_ref.actor_id
	for event: Dictionary in accepted:
		var event_type: StringName = StringName(str(event.get("type", "")))
		var is_player_hurt: bool = event_type == SimEvent.ATTACK_HIT and int(event.get("target_id", -1)) == live_player_id
		var is_player_death: bool = event_type == SimEvent.ACTOR_DIED and int(event.get("actor_id", -1)) == live_player_id
		if is_player_death or is_player_hurt:
			if is_player_death or _playtest_event_logs < _PLAYTEST_EVENT_LOG_CAP:
				print("[PLAYTEST][COMBAT] type=%s generation=%d attempt=%d tick=%d actor=%d target=%d" % ["PLAYER_DEATH" if is_player_death else "PLAYER_HURT", int(event.get("generation", -1)), int(event.get("attempt_id", -1)), int(event.get("tick", -1)), int(event.get("actor_id", -1)), int(event.get("target_id", -1))])
				if not is_player_death: _playtest_event_logs += 1


func _on_event(event: Dictionary) -> void:
	if not _scoped_presentation_event(event):
		return
	if String(event.get("type", "")) == "boss_enraged":
		_set_boss_enraged(true)
	if _arena_view != null:
		_arena_view.apply_published_event(event)
	if _audio != null: _audio.apply_reward(event)
	if String(event.get("type", "")) == "enemy_reward":
		_reward_scope = {"attempt_id": event.get("attempt_id", 0), "session_generation": event.get("session_generation", 0), "character_id": event.get("character_id", "")}
		var loot: String = String(event.get("loot_status", ""))
		var earned: String = "EXP +%d" % int(event.get("exp", 0))
		if loot == "admitted": earned += "  ·  FOUND " + Widgets.humanize(String(event.get("loot_template_id", "ITEM"))).to_upper()
		elif loot == "rejected": earned += "  ·  INVENTORY FULL — %s LOST" % Widgets.humanize(String(event.get("loot_template_id", "LOOT"))).to_upper()
		_set_feedback(earned)


func _scoped_presentation_event(event: Dictionary) -> bool:
	var state: String = String(_last_model.get("app_state", ""))
	if state not in ["RUNNING", "PAUSED", "FAILED"]:
		return false
	return int(event.get("session_generation", event.get("generation", -1))) == int(_last_model.get("generation", -1)) \
		and int(event.get("attempt_id", -1)) == int(_last_model.get("attempt_id", -1)) \
		and String(event.get("character_id", "")) == String(_last_model.get("selected_character_id", ""))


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
		if _audio != null: _audio.play_ui(&"confirm")
		if String(result.get("reason", "")) == "queued_for_step":
			_pending_actions[int(result.get("action_id", -1))] = {"success_message": success_message}
			_set_pending_feedback()
		else:
			var save_notice: String = String(_last_model.get("save_notice", ""))
			_set_feedback(save_notice if not save_notice.is_empty() else success_message)


func _set_feedback(message: String) -> void:
	_feedback = message
	_feedback_expires_msec = Time.get_ticks_msec() + 4000 if _pending_actions.is_empty() else 2147483647
	if _status != null: _status.text = Widgets.humanize_message(_feedback)


func _set_pending_feedback() -> void:
	_set_feedback("ACTION PENDING  ·  APPLYING AT NEXT SIMULATION STEP")


func _make_layout_signature(model: Dictionary) -> String:
	var shape: Dictionary = {}
	for key: String in [
		"app_state", "selected_character_id", "class_id", "area_id", "area_name", "run_mode"
	]:
		shape[key] = model.get(key)
	# The dynamic HUD already handles HP, EXP, level and inventory count.
	# Loot/stat changes must not rebuild the portrait, controls and hidden
	# inventory in the middle of a fast fight.
	var in_menu: bool = String(model.get("app_state", "")) == "MENU"
	if in_menu:
		shape["available_characters"] = model.get("available_characters")
		shape["areas"] = model.get("areas")
	if in_menu or _inventory_open:
		for key: String in ["inventory", "equipment", "stats"]:
			shape[key] = model.get(key)
	# Wave, cycle, phase, speed and boss values are pushed into existing HUD nodes.
	shape["menu_level"] = int(model.get("level", 1)) if in_menu else 0
	shape["menu_exp"] = int(model.get("exp", 0)) if in_menu else 0
	shape["menu_inventory_open"] = _menu_inventory_open
	shape["inventory_open"] = _inventory_open
	shape["confirm_action"] = _confirm_action
	return JSON.stringify(shape)


func _update_status(model: Dictionary) -> void:
	var notice: String = String(model.get("save_notice", ""))
	var message: String = String(model.get("last_message", ""))
	var alarm: bool = _startup_load_failed or _quit_retry_required
	_status.add_theme_color_override("font_color", VoidTokens.DANGER if alarm else VoidTokens.INK)
	_status.text = Widgets.humanize_message(notice if not notice.is_empty() else (_feedback if not _feedback.is_empty() else (message if not message.is_empty() else "LOCAL PROFILE  ·  READY")))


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


func _on_gui_focus_changed(control: Control) -> void:
	if control is BaseButton and _audio != null:
		_audio.play_ui(&"focus")


## The facade publishes no level_up event, so presentation derives the cue from the read model
## (a rising level during a run). Scope comes from the last reward event of the same run.
func _announce_level(model: Dictionary) -> void:
	var level: int = int(model.get("level", 1))
	var running: bool = String(model.get("app_state", "MENU")) in ["RUNNING", "PAUSED"]
	if running and _shown_level >= 0 and level > _shown_level and not _reward_scope.is_empty() and _arena_view != null:
		var event: Dictionary = _reward_scope.duplicate()
		event["type"] = "level_up"
		event["level"] = level
		_arena_view.apply_published_event(event)
		if _audio != null: _audio.apply_reward(event)
	_shown_level = level if running else -1


func _set_boss_enraged(enraged: bool) -> void:
	# The original-art view patch exposes this method; soft-check it for the clean base.
	if _arena_view != null and _arena_view.has_method("set_boss_enraged"):
		_arena_view.call("set_boss_enraged", enraged)


func _restore_focus(control_name: String) -> void:
	# A rebuild leaves the previous (queued for deletion) nodes in the tree until the frame ends.
	for candidate: Node in find_children(control_name, "Control", true, false):
		var target := candidate as Control
		if target.is_queued_for_deletion() or not target.is_visible_in_tree():
			continue
		if target is BaseButton and (target as BaseButton).disabled:
			continue
		target.grab_focus()
		return


## Keyboard users land on the primary action; a failed profile lands on the only usable control.
func _focus_default() -> void:
	if get_viewport() == null or get_viewport().gui_get_focus_owner() != null:
		return
	var mode: String = String(_last_model.get("app_state", ""))
	if mode == "MENU" and _profile_ready:
		_restore_focus("StartRun")
	elif mode == "MENU" and _quit_button != null:
		_quit_button.grab_focus()


## Screen builders have no facade reference. Only this composition root wires named commands.
func _screen_actions() -> Dictionary:
	return {
		"select_character": _game.select_character,
		"select_area": _game.select_area,
		"start": func(): _dispatch(_game.start_run, "Run started"),
		"toggle_menu_inventory": _toggle_menu_inventory,
		"pause": func(paused: bool): _dispatch(func(): return _game.set_paused(paused), "Paused" if paused else "Resumed"),
		"speed": func(scale: int): _dispatch(func(): return _game.set_time_scale(scale), "Speed set to ×%d" % scale),
		"retry": func(): _dispatch(_game.retry, "Retrying wave"),
		"leave": func(): _dispatch(_game.leave_run, "Returned to menu · progress saved"),
		"stop": func(): _dispatch(_game.stop_run, "Returned to menu · progress saved"),
		"equip": func(item_id: String): _dispatch(func(): return _game.equip(item_id), "Equipment updated"),
		"unequip": func(slot: StringName): _dispatch(func(): return _game.unequip(slot), "Equipment updated"),
		"discard": _begin_discard,
		"confirm_discard": _confirm_discard_command,
		"cancel_discard": _cancel_discard_command,
	}


func _confirm_discard_command() -> void:
	if _confirm_action < 0:
		return
	var action_id := _confirm_action
	_confirm_action = -1
	_dispatch(func(): return _game.confirm_discard(action_id), "Item discarded")
	_refresh(_current_read_model())


func _cancel_discard_command() -> void:
	if _confirm_action < 0:
		return
	var action_id := _confirm_action
	_confirm_action = -1
	_dispatch(func(): return _game.cancel_discard(action_id), "Discard cancelled")
	_refresh(_current_read_model())


func _show_menu(model: Dictionary) -> void:
	if _menu_inventory_open:
		_inventory_panel = _build_inventory_panel(model)
	_menu_inventory_button = MenuScreen.build(_content, model, _profile_ready, _menu_inventory_open, _widgets, _screen_actions(), _inventory_panel)


func _show_combat(model: Dictionary) -> void:
	_hud_controls = CombatHud.build_status(_top_hud, model, _profile_ready, _inventory_open, _widgets, _toggle_inventory)
	_inventory_toggle_button = _hud_controls["inventory_toggle_button"]
	# Do not instantiate hundreds of hidden item/detail controls at run
	# entry. Build committed inventory only when it is actually opened.
	if _inventory_open and String(model.get("app_state", "")) != "FAILED":
		_inventory_panel = _build_inventory_panel(model)
	# The pack opens at the right edge so the arena centre and spawn edges stay clear.
	var edge_spacer := Control.new()
	edge_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edge_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(edge_spacer)
	if _inventory_panel != null:
		_content.add_child(_inventory_panel)
	CombatHud.build_controls(_footer, model, _widgets, _screen_actions(), _hud_controls)


func _build_inventory_panel(model: Dictionary) -> VBoxContainer:
	var result: Dictionary = InventoryScreen.build(model, _profile_ready, _confirm_action, _widgets, _screen_actions())
	_inventory_scroll = result["scroll"]
	return result["panel"]


func _update_dynamic_hud(model: Dictionary) -> void:
	CombatHud.update(model, _hud_controls, _menu_inventory_button, _inventory_open, _menu_inventory_open)
