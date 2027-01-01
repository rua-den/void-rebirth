extends Control
## Normal-launch MVP presentation. The facade is the only command boundary and all combat
## drawing consumes immutable snapshots from that facade.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const MenuScreen = preload("res://game/presentation/screens/menu/menu_screen.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")
const PlaytestTrace = preload("res://game/presentation/telemetry/playtest_trace.gd")
const AwaySummary = preload("res://game/presentation/screens/menu/away_summary.gd")
var _away_panel: AwaySummary
var _suspended := false
const Codex = preload("res://game/presentation/screens/menu/codex_screen.gd")
const PackPopup = preload("res://game/presentation/screens/inventory/pack_popup.gd")
const CombatHud = preload("res://game/presentation/hud/combat_hud.gd")
const SimulationDashboard = preload("res://game/presentation/hud/simulation_dashboard.gd")
const MenuBackdrop = preload("res://game/presentation/screens/menu/menu_backdrop.gd")
const ProjectileTrace = preload("res://game/presentation/telemetry/playtest_projectile_trace.gd")
const RankMenu = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_menu.gd")
const RankConfirmation = preload("res://game/presentation/mvp/rank_progression/v101_rank_profession_confirmation.gd")
const SkillCluster = preload("res://game/presentation/hud/skill_cluster.gd")
const SkillCooldownModel = preload("res://game/presentation/hud/skill_cooldown_model.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const ToastStrip = preload("res://game/presentation/hud/toast_strip.gd")
const ToastChips = preload("res://game/presentation/hud/toast_chips.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const IconRegistry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const LoopViewModel = preload("res://game/presentation/hud/loop_view_model.gd")
const LoopPanel = preload("res://game/presentation/hud/loop_panel.gd")
const AudioPanel = preload("res://game/presentation/hud/audio_panel.gd")
const LowHpVignette = preload("res://game/presentation/fx/low_hp_vignette.gd")
const UiMotion = preload("res://game/presentation/ui/shared/ui_motion.gd")
const NextGoalModel = preload("res://game/presentation/hud/next_goal_model.gd")
const FloorLootLayer = preload("res://game/presentation/hud/floor_loot_layer.gd")
const NextGoalBanner = preload("res://game/presentation/hud/next_goal_banner.gd")
const LoopToast = preload("res://game/presentation/hud/loop_toast.gd")
const SkillBuildScreen = preload("res://game/presentation/screens/skill_build/skill_build_screen.gd")
## Menu rows breathe; combat rows stay close so the arena keeps its height.
const _MENU_ROW_GAP: int = 28
const _COMBAT_ROW_GAP: int = 8
## Reserved for notices (goal chip, loop strip, toasts) between the HUD plates and the arena.
const _STATUS_ROW_HEIGHT: float = 60.0
## Above the Bounty Board's layer, so a claim made there is announced on top of it.
const _TOAST_LAYER: int = 50

## Composition output. Ordinary launch never accepts caller-provided stores.
var profile_store: ProfileSaveStore = null
## P0-WP04: true only when the real W2 opt-in launch composed the runtime (never for injected fixtures).
var _product_composed_runtime := false
## Bound V2 context for the original scene.
var v101_profile_runtime: V101ProfileRuntime = null
var _widgets := Widgets.new()

var _game: MvpGame
var _arena_view: ArenaView
const KillStreakModel = preload("res://game/presentation/hud/kill_streak_model.gd")
const KillStreakView = preload("res://game/presentation/hud/kill_streak_view.gd")
var _kill_streak := KillStreakModel.new()
var _kill_streak_view: KillStreakView
const _KILL_STREAK_SIZE := Vector2(260.0, 22.0)
## How long a standing message stays up in a fight (V101-D119).
const _STEADY_NOTICE_MSEC: int = 4000
var _audio: AudioDirector
var _audio_panel: AudioPanel
var _display_prefs: AudioPrefs
## Tests point this at their own file before adding the shell to the tree.
var audio_prefs_path: String = AudioPrefs.DEFAULT_PATH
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
## Typed (V2) Pack and Shared Stash: one centred modal mounted over the whole screen.
var _pack_popup: Control
var _codex: Codex
var _skill_tip_key: String = ""
var _skill_tip_text: String = ""
var _inventory_scroll: ScrollContainer
var _inventory_feedback: Label
var _inventory_toggle_button: Button
var _menu_inventory_button: Button
var _last_model: Dictionary = {}
# Simulation is a presentation choice only, never a saved game mode.
var _simulation_active := false
var _dashboard: SimulationDashboard
var _dashboard_model: Dictionary = {}
var _dashboard_elapsed := 0.0
var _dashboard_hidden: Dictionary = {}
var _restore_requested := false
var _restore_layout_signature := ""
var _layout_signature: String = ""
var _confirm_action: int = -1
var _salvage_prompt: Dictionary = {}
var _salvage_opener_rect := Rect2()
var _salvage_swallow_pointer: bool = false
var _feedback: String = ""
var _feedback_expires_msec: int = 0
var _steady_text: String = ""
var _steady_until_msec: int = 0
## A louder notice is up, so a claim toast waits its turn.
var _claim_blocked: bool = false
## A completion message of the model that already had its few seconds. Guidance and failure notices
## are never stored here, and it is forgotten as soon as the model says something else.
var _expired_message: String = ""
const _SKILL_QUEUED := "Skill queued"
## V101-D75: a pressed weapon active that has neither started nor been dropped yet.
var _skill_queued: bool = false
const _TRANSIENT_MESSAGES: PackedStringArray = ["Equipment updated", "Attribute point allocated",
	"Item salvaged", "Weapon swapped.", "Progress saved automatically.",
	"Returned to menu. Progress saved automatically.", "Skills updated"]
var _inventory_open: bool = false
var _menu_inventory_open: bool = false
var _attribute_step: int = 1 # V101-D105: a view choice, never saved.
var _profile_ready: bool = false
var _pending_actions: Dictionary = {}
var _render_accumulator: float = 0.0
var _render_fps_text: String = CombatHud.RENDER_FPS_UNAVAILABLE
var _quit_checkpointed: bool = false
var _startup_load_failed: bool = false
var _quit_retry_required: bool = false
var _quit_stale_profile: bool = false
var _quit_button: Button
var _hud_controls: Dictionary = {}
var _boss_safe_fit: bool = false
var _camera_fit_area: StringName = &""
var _arena_fit_queued := false
## Eases the arena zoom between the normal and boss-safe fits instead of snapping (presentation only).
var _camera := ArenaCameraFit.new()
var _camera_animate_next: bool = false
# Measured authored boss clip envelopes, rounded outward with presentation headroom.
# x = each side (both facings), y = above feet incl health bar, z = below feet.
# This also keeps the optional R01 art inside the established HUD clearance.
const _BOSS_FIT_BY_AREA := {
	&"area_01": Vector3(270.0, 370.0, 100.0),
	&"area_02": Vector3(130.0, 180.0, 40.0),
	&"area_03": Vector3(210.0, 315.0, 65.0),
	&"area_04": Vector3(210.0, 315.0, 65.0),
	&"area_05": Vector3(270.0, 370.0, 100.0),
	&"area_06": Vector3(210.0, 315.0, 65.0),
	&"area_07": Vector3(270.0, 370.0, 100.0),
	&"area_08": Vector3(270.0, 370.0, 100.0), # Rift can select other area bosses.
}
const _DEFAULT_BOSS_FIT := Vector3(270.0, 370.0, 100.0)
var _playtest_event_logs: int = 0
const _PLAYTEST_EVENT_LOG_CAP: int = 32
var _performance := PlaytestPerformanceSampler.new()
var _projectile_trace: ProjectileTrace
# Session-local cue for the last actual admitted reward, not a saved flag.
var _new_pack_item := ""
var _inspected_item := ""
var _inventory_inspection: Callable
## Fixed-size toast slot. `_status` is its plain-text line (also the accessibility fallback).
var _toast_strip: Control
var _toast_chips := ToastChips.new()
var _lost_owner: String = ""
var _feedback_chips: bool = false
var _shown_chip_revision: int = -1
var _skill_cooldown: SkillCooldownModel
var _skill_controls: Dictionary = {}
## Rank I skill build overlay, and the {character_id, profile_revision} of the build it shows.
var _skill_layer: CanvasLayer
var _skill_scope: Dictionary = {}
var _trace_skill_state: String = ""
var _rank_picker_scope: Dictionary = {}
var _rank_choice: StringName
var _rank_confirmation: V101RankProfessionConfirmation
var _rank_offer_id: int = -1
var _trace := PlaytestTrace.new()
var _session_log := ""
var _trace_state: String = ""
var _trace_wave: int = -1
var _trace_boss: bool = false
var _trace_skill_ready: bool = false
## Loop Director strip and settings; present only when the game hosts the Director.
var _loop_panel: LoopPanel
var _hud_status: HBoxContainer
var _low_hp: LowHpVignette
## Clickable run-only drops over the arena.
var _floor_loot: FloorLootLayer
## Next-goal chip (combat row and menu hero column) and the claim / milestone toast.
var _goals := NextGoalModel.new()
var _combat_goal: NextGoalBanner
var _guide := preload("res://game/presentation/mvp/session_guide.gd").new()
var _guide_button: Button
var _menu_goal: NextGoalBanner
var _traced_goal: String = ""
var _loop_toast: LoopToast

func _ready() -> void:
	if OS.has_feature("editor"):
		_projectile_trace = ProjectileTrace.new(_write_playtest_projectile)
	print("[PLAYTEST][LIFECYCLE] startup normal_launch")
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless" and get_tree().current_scene == self:
		_session_log = PlaytestTrace.start_session()
		if _session_log.is_empty():
			push_warning("Could not create a shareable playtest log. Check project write access.")
		else:
			print("[PLAYTEST] Session log: ", _session_log)
	PlaytestTrace.session_header()
	theme = load("res://assets/ui/theme/void_theme.tres") as Theme
	_configure_quit_policy(get_tree())
	var binding := ValidationResult.new()
	_bind_entry_profile(binding)
	if binding.is_valid() and (profile_store != null or v101_profile_runtime != null):
		# The product route plays every populated area; injected fixtures keep the Area 01 catalog.
		var areas: WorldCatalog = AreaCatalog.live() if _product_composed_runtime else null
		_game = MvpGame.new(profile_store, areas, null, Callable(), v101_profile_runtime)
		_game.async_boundary_checkpoint = _product_composed_runtime
		_game.state_changed.connect(_on_state_changed)
		_game.simulation_advanced.connect(_on_simulation_advanced)
		_game.combat_events_resolved.connect(_on_combat_events_resolved)
		_game.event_published.connect(_on_event)
		_game.action_rejected.connect(_on_rejected)
		_game.action_completed.connect(_on_action_completed)
		# The product route runs the loop; injected fixtures keep the plain W2 facade.
		if _product_composed_runtime:
			_game.host_loop()
	_build_shell()
	_audio = AudioDirector.new()
	_audio.name = "AudioDirector"
	add_child(_audio)
	_arena_view.audio = _audio
	AudioSynth.prewarm()
	_add_audio_panel()
	get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)
	if _game == null:
		_show_startup_failure(binding)
		return
	_initialize_host()


func _initialize_host() -> void:
	var result: SaveLoadResult = _game.initialize()
	if result.status == SaveLoadResult.STATUS_FAILED or not result.has_profile():
		if _product_composed_runtime and v101_profile_runtime.is_ready():
			_away_retry(_initialize_host)
		else:
			_show_startup_failure(result.diagnostics)
		return
	_profile_ready = true
	_guide.begin(_read_normal_model(), result.status == SaveLoadResult.STATUS_NEW_PROFILE)
	_game.clock().frame_advanced.connect(_arena_view.present_frame)
	_game.attach_clock(self)
	_refresh(_read_normal_model(), true)
	_show_away(_game.resume_on_launch)
	print("[PLAYTEST][LIFECYCLE] profile_ready character=%s" % String(_read_normal_model().get("selected_character_id", "")))


## Stored settings apply before the first sound and run; the card sits above the loop card.
func _add_audio_panel() -> void:
	var prefs := AudioPrefs.load_from(audio_prefs_path)
	_display_prefs = prefs
	prefs.apply_to(_audio)
	var forced := _launch_user_args().has("--reduced-effects")
	_arena_view.set_reduced_effects(forced or prefs.reduced_effects)
	_audio_panel = AudioPanel.new(_audio, prefs, forced, _session_log)
	_audio_panel.reduced_effects_changed.connect(_arena_view.set_reduced_effects)
	_audio_panel.reduced_effects_changed.connect(func(_on: bool) -> void: _apply_display_preferences())
	_audio_panel.z_index = 430
	_audio_panel.closed.connect(func() -> void: call_deferred("_restore_focus", "OpenAudioSettings"))
	_audio_panel.save_failed.connect(func() -> void:
		_set_feedback("Settings applied but could not be saved. Reopen Settings and close to retry."))
	add_child(_audio_panel)
	_audio_panel.display_changed.connect(_apply_display_preferences)
	_apply_display_preferences()


func _apply_display_preferences() -> void:
	_widgets.reduced_skill_effects = _launch_user_args().has("--reduced-effects") or _display_prefs.reduced_effects
	preload("res://game/presentation/ui/shared/vietnamese.gd").apply(_display_prefs.language)
	if v101_profile_runtime != null:
		v101_profile_runtime.configure_pickup(_display_prefs.pickup_rules())
	if _game != null:
		_game.configure_stop_on_full_pack(_display_prefs.stop_on_full_pack)
	PlaytestTrace.event("display", {"floor_items": _display_prefs.floor_items, "show_fps": _display_prefs.show_fps,
		"kill_streak": _display_prefs.kill_streak, "reduced_effects": _display_prefs.reduced_effects})
	_floor_loot.set_show_drops(_display_prefs.floor_items)
	_kill_streak_view.modulate.a = 1.0 if _display_prefs.kill_streak else 0.0
	var fps: Label = _hud_controls.get("render_fps")
	if is_instance_valid(fps):
		fps.visible = _debug_labels() or _display_prefs.show_fps


func _launch_user_args() -> PackedStringArray:
	return OS.get_cmdline_user_args()


func _launch_engine_args() -> PackedStringArray:
	return OS.get_cmdline_args()


## Product entry: validated W2 only. A subclass in the excluded test tree can
## replace this binding explicitly; no startup flag or setting selects a fixture.
func _bind_entry_profile(diag: ValidationResult) -> void:
	var launch := V101W2PlaytestPolicy.launch_mode(_launch_user_args(), diag, _launch_engine_args())
	if launch != V101W2PlaytestPolicy.Launch.W2_REWARD_OPT_IN or not diag.is_valid():
		profile_store = null
		v101_profile_runtime = null
		return
	if profile_store != null or v101_profile_runtime != null:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w2_reward_playtest", "launch",
			"Conflicting profile injection. Refusing to open another save namespace.")
		profile_store = null
		v101_profile_runtime = null
		return
	v101_profile_runtime = V101W2RewardComposer.create_rank1_candidate(diag)
	_product_composed_runtime = v101_profile_runtime != null


func _uses_v101_profile() -> bool:
	return v101_profile_runtime != null or profile_store == null \
		or profile_store.wire_version() == V101ProfileSaveCodec.SAVE_VERSION


func _show_startup_failure(diag: ValidationResult) -> void:
	_startup_load_failed = true
	if _game != null and _uses_v101_profile():
		# A refused V2 facade allocated its clock before loading, but never attached it.
		_game.session.dispose()
		_game = null
	# A warning, not push_error: the refusal is surfaced in the disabled menu.
	var detail := diag.summary()
	push_warning("Profile load failed: %s" % detail)
	if OS.has_feature("web"):
		var browser := JavaScriptBridge.get_interface("window")
		if browser != null and browser.voidRebirthShowProfileFailure != null:
			browser.voidRebirthShowProfileFailure(detail)
	_feedback = "PROFILE LOAD FAILED  ·  %s  ·  QUIT WITHOUT SAVING" % detail
	_feedback_expires_msec = 2147483647
	_refresh(_fallback_menu_model(), true)
	_quit_button.text = "QUIT WITHOUT SAVING"


func _process(delta: float) -> void:
	if _suspended or is_instance_valid(_away_panel):
		return
	if not _simulation_active and _camera.is_animating():
		_advance_arena_camera(delta)
	if _profile_ready:
		_game.poll_async_checkpoint() # Menu-state frames too; outcomes never wait for a run.
		_game.advance_loop(delta)
	if _simulation_active:
		_process_simulation(delta)
		return
	if _profile_ready:
		_update_loop_toast()
		_arbitrate_notices(delta)
		_arena_view.set_presentation_clock(_game.presentation_paused(), _game.time_scale)
		if _audio != null: _audio.set_presentation_clock(_game.presentation_paused(), _game.time_scale)
	_sample_performance()
	_trace.frame(delta, _trace_context())
	if not _feedback.is_empty() and Time.get_ticks_msec() >= _feedback_expires_msec:
		_feedback = ""
		var said := String(_last_model.get("last_message", ""))
		# "Found <template id>" repeats a reward the chips and card already showed.
		# A lost drop stays announced by the steady Pack note, not by the message line.
		_expired_message = said if _TRANSIENT_MESSAGES.has(said) or said.begins_with("Found ") \
			or said.ends_with(" attribute points allocated") \
			or (said.begins_with("Inventory full") and _toast_chips.lost_count() > 0) else ""
		_refresh(_current_read_model())
	if _last_model.is_empty() or String(_last_model.get("app_state", "")) == "MENU": return
	_render_accumulator += delta
	if _render_accumulator >= 0.25:
		_render_accumulator = 0.0
		_update_render_fps()
		_refresh(_current_read_model())


func _trace_context() -> Dictionary:
	if _simulation_active:
		return {"state": _dashboard_model.get("app_state", ""), "wave": _dashboard_model.get("wave", 0),
			"speed": _game.time_scale, "area": _dashboard_model.get("area_id", ""),
			"level": _dashboard_model.get("level", 0), "pack_count": _dashboard_model.get("pack_count", 0),
			"floor_count": _dashboard_model.get("session", {}).get("floor_pending", 0),
			"pack_open": false, "rendered_enemies": 0, "visual_mode": "simulation"}
	return {"state": String(_last_model.get("app_state", "")), "wave": int(_last_model.get("wave", 0)),
		"speed": _game.time_scale if _game != null else 0, "arena_scale": snappedf(_arena_view.scale.x, 0.001) if _arena_view != null else 0.0,
		"area": _last_model.get("area_id", ""), "family": _last_model.get("weapon_family", ""),
		"level": _last_model.get("level", 0), "pack_count": _last_model.get("inventory", []).size(),
		"floor_count": _last_model.get("floor_loot", []).size(),
		"pack_open": _inventory_open or _menu_inventory_open,
		"enemies": _arena_view.enemy_layer().live_count() if _arena_view != null else 0}


func _trace_model_changes(model: Dictionary) -> void:
	var state: String = String(model.get("app_state", ""))
	var wave: int = int(model.get("wave", 0))
	var boss_present: bool = bool(model.get("boss", {}).get("present", false))
	if state != _trace_state:
		PlaytestTrace.event("state", {"from": _trace_state, "to": state, "wave": wave, "level": int(model.get("level", 0))})
		_trace_state = state
	if wave != _trace_wave:
		PlaytestTrace.event("wave", {"area": model.get("area_id", ""), "family": model.get("weapon_family", ""), "wave": wave, "of": int(model.get("wave_total", 0)), "mode": String(model.get("run_mode", ""))})
		_trace_wave = wave
	if boss_present != _trace_boss:
		PlaytestTrace.event("boss", {"present": boss_present, "wave": wave})
		_trace_boss = boss_present


func _trace_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var pointer := event as InputEventMouseButton
		var hovered := get_viewport().gui_get_hovered_control()
		var row: Dictionary = {"button": pointer.button_index, "position": pointer.position, "double": pointer.double_click}
		if hovered != null:
			row["control"] = String(hovered.name)
			row["path"] = String(hovered.get_path()).trim_prefix(String(get_path()))
			if hovered is BaseButton:
				row["text"] = (hovered as Button).text if hovered is Button else ""
				row["disabled"] = (hovered as BaseButton).disabled
		PlaytestTrace.event("click", row)
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := event as InputEventKey
		var focus := get_viewport().gui_get_focus_owner()
		# Never log keys typed into text fields: the log is pasted into bug reports.
		if focus is LineEdit or focus is TextEdit or not PlaytestTrace.is_loggable_key(key.keycode):
			return
		PlaytestTrace.event("key", {"key": OS.get_keycode_string(key.keycode), "focus": String(focus.name) if focus != null else ""})


## This is a local render reading, not a simulation or telemetry sample.
func _read_render_fps() -> int:
	return 0 if DisplayServer.get_name() == "headless" else Engine.get_frames_per_second()


func _update_render_fps() -> void:
	var label: Label = _hud_controls.get("render_fps")
	if label == null:
		return
	var fps := _read_render_fps()
	_render_fps_text = "FPS %d" % fps if fps > 0 else CombatHud.RENDER_FPS_UNAVAILABLE
	if label.text != _render_fps_text:
		label.text = _render_fps_text


func _sample_performance() -> void:
	if not _profile_ready or _arena_view == null:
		return
	var model := _dashboard_model if _simulation_active else _last_model
	var running: bool = String(model.get("app_state", "")) == "RUNNING" and not _game.presentation_paused()
	_performance.sample(model, running, _game.time_scale, _game.clock(), _arena_view, get_viewport_rect().size,
		"simulation" if _simulation_active else "normal")


func _flush_performance() -> void:
	_performance.flush(_dashboard_model if _simulation_active else _last_model, _arena_view)

func _exit_tree() -> void:
	PlaytestTrace.flush()
	if not _session_log.is_empty():
		PlaytestTrace.finish_session()
	if _skill_screen() != null:
		_skill_layer.queue_free() # It hangs on the viewport, not on this scene.
	if _rank_offer_id > 0 and _game != null:
		_game.cancel_first_advancement(_rank_offer_id)
	if _projectile_trace != null:
		_projectile_trace.clear(&"scene_exit")
	if _arena_view != null and is_instance_valid(_arena_view) and _arena_view.is_inside_tree():
		_flush_performance()
	if _game != null and _profile_ready and not _quit_checkpointed:
		_game.request_quit_checkpoint()


func _away_retry(retry: Callable) -> void:
	_show_away(retry, true)


func _show_away(done: Callable, retry := false) -> void:
	var report := {"warning": "Could not save away rewards. Nothing changed. Retry to continue."} \
		if retry else _game.take_away_summary()
	if report.is_empty():
		done.call()
		return
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_away_panel = AwaySummary.new()
	add_child(_away_panel)
	_away_panel.setup(report, _widgets, func():
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_away_panel = null
		done.call()
		call_deferred("_focus_default"), retry)


func _resume_away() -> void:
	if not _game.resume_away():
		_away_retry(_resume_away)
		return
	_show_away(func():
		_suspended = false
		_game.clock().set_process(true))


func _notification(what: int) -> void:
	if _profile_ready and _product_composed_runtime and not is_instance_valid(_away_panel):
		if what == NOTIFICATION_APPLICATION_PAUSED and not _suspended:
			_suspended = _game.suspend_away()
			if _suspended:
				_game.clock().set_process(false)
		elif what == NOTIFICATION_APPLICATION_RESUMED and _suspended:
			_resume_away()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and (_game != null or _startup_load_failed):
		_attempt_checkpoint_and_quit()


func _configure_quit_policy(tree: SceneTree) -> void:
	if tree != null:
		tree.auto_accept_quit = false


func _attempt_checkpoint_and_quit() -> void:
	if not _profile_ready and is_instance_valid(_away_panel):
		_quit_checkpointed = true
		_quit_application()
		return
	if _quit_stale_profile:
		_flush_performance()
		_quit_checkpointed = true
		_quit_application()
		return
	if not _profile_ready:
		if _startup_load_failed:
			_quit_checkpointed = true
			_quit_application()
		else:
			_set_feedback("PROFILE UNAVAILABLE  ·  CANNOT SAVE BEFORE QUIT")
		return
	var result: SaveResult = _game.request_quit_checkpoint()
	if result.succeeded():
		_flush_performance()
		_quit_checkpointed = true
		_quit_application()
	elif result.diagnostics.has_code(ProfileSaveStore.CODE_V101_SAVE_CHANGED):
		_quit_stale_profile = true
		if _quit_button != null:
			_quit_button.text = "QUIT WITHOUT SAVING"
		if _simulation_active:
			_set_feedback("SAVE FAILED  ·  QUIT WITHOUT SAVING")
		else:
			_update_status(_last_model)
	else:
		_quit_checkpointed = false
		_quit_retry_required = true
		var detail: String = String((_dashboard_model if _simulation_active else _last_model).get("save_notice", ""))
		if detail.is_empty():
			detail = result.diagnostics.summary()
		if detail.is_empty():
			detail = "Persistence did not confirm the save"
		var retry_caption := "RETRY SAVE & QUIT"
		if bool(_last_model.get("v101", false)):
			retry_caption = "TRY CLOSING AGAIN" if _quit_button == null else "RETRY QUIT"
		_feedback = "SAVE FAILED  ·  %s  ·  %s" % [detail, retry_caption]
		_feedback_expires_msec = 2147483647
		if _quit_button != null:
			_quit_button.text = retry_caption
		if _simulation_active:
			_render_dashboard()
		else:
			_update_status(_last_model)


func _quit_application() -> void:
	PlaytestTrace.flush()
	get_tree().quit()


## Suppress the complete repeat press/release before GUI routing. The modal's
## default keyboard action remains Cancel; the opposite action requires a
## fresh pointer gesture away from the previous opener.
func _input(event: InputEvent) -> void:
	_trace_input(event)
	if _salvage_prompt.is_empty() or not event is InputEventMouseButton:
		return
	var pointer := event as InputEventMouseButton
	if pointer.button_index != MOUSE_BUTTON_LEFT:
		return
	if pointer.pressed:
		_salvage_swallow_pointer = pointer.double_click or _salvage_opener_rect.has_point(pointer.position)
	if _salvage_swallow_pointer or pointer.double_click or _salvage_opener_rect.has_point(pointer.position):
		get_viewport().set_input_as_handled()
	if not pointer.pressed:
		_salvage_swallow_pointer = false


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_away_panel):
		return
	if not DesktopInputAdapter.is_cancel_pressed(event):
		return
	if _audio_panel != null and _audio_panel.is_open():
		_audio_panel.close()
		get_viewport().set_input_as_handled()
		return
	if _loop_panel != null and _loop_panel.is_open():
		_loop_panel.close_settings()
		get_viewport().set_input_as_handled()
		return
	if not _salvage_prompt.is_empty():
		_cancel_pack_salvage(int(_salvage_prompt["action_id"]))
		get_viewport().set_input_as_handled()
		return
	if (PackPopup.cancel_preview(_pack_popup) or PackPopup.cancel_arrangement(_pack_popup)
			or PackPopup.cancel_item_card(_pack_popup)):
		get_viewport().set_input_as_handled()
		return
	if not _rank_picker_scope.is_empty():
		_close_rank_picker()
		get_viewport().set_input_as_handled()
		return
	if _simulation_active:
		_request_normal_presentation()
		get_viewport().set_input_as_handled()
		return
	# Back navigation in the menu: Escape closes the open pack before anything else.
	if _menu_inventory_open and String(_last_model.get("app_state", "")) == "MENU":
		_toggle_menu_inventory()
		get_viewport().set_input_as_handled()
		return
	var state := String(_last_model.get("app_state", ""))
	if bool(_last_model.get("v101", false)) and state in ["RUNNING", "PAUSED", "FAILED"]:
		if _inventory_open and state != "FAILED":
			_toggle_inventory()
		get_viewport().set_input_as_handled()
	elif state in ["RUNNING", "PAUSED"]:
		var paused: bool = state == "PAUSED"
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
	# The player's effects choice (_add_audio_panel) does not change this.
	_arena_view.set_calm_enemies(true)
	_arena_view.enemy_layer().use_two_forms()
	UiMotion.reduced = true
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
	_kill_streak_view = KillStreakView.new()
	_kill_streak_view.hide()
	_kill_streak_view.z_index = 401
	add_child(_kill_streak_view)
	_kill_streak_view.size = _KILL_STREAK_SIZE
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 28)
	margin.add_child(_root)
	# The header is kept for layout compatibility; the title now lives in the menu composition.
	_header = HBoxContainer.new()
	_header.visible = false
	_root.add_child(_header)
	_top_hud = HBoxContainer.new()
	_top_hud.add_theme_constant_override("separation", 28)
	_root.add_child(_top_hud)
	# Notices live here, never over the fight. The left slot holds the next-goal chip.
	_hud_status = HBoxContainer.new()
	_hud_status.name = "HudStatusRow"
	_hud_status.custom_minimum_size.y = _STATUS_ROW_HEIGHT
	_hud_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goal_slot := HBoxContainer.new()
	goal_slot.name = "NextGoalSlot"
	goal_slot.visible = false
	_combat_goal = NextGoalBanner.new()
	goal_slot.add_child(_combat_goal)
	_hud_status.add_child(goal_slot)
	_hud_status.visible = false
	_root.add_child(_hud_status)
	_content = HBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 56)
	_content.resized.connect(_request_arena_fit)
	_root.add_child(_content)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 28)
	_root.add_child(_footer)
	_status_toast = PanelContainer.new()
	_status_toast.theme_type_variation = &"Toast"
	# Fixed size: no message or chip change may resize the footer, the arena zone or its neighbours.
	_status_toast.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_status_toast.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer.add_child(_status_toast)
	_toast_strip = ToastStrip.new()
	_status_toast.add_child(_toast_strip)
	_status = _toast_strip.text_label
	# Above the arena, below every piece of UI.
	_low_hp = LowHpVignette.new()
	_low_hp.z_index = 390
	add_child(_low_hp)
	# After the HUD margin so its buttons take the pointer over the arena; before the popups.
	_floor_loot = FloorLootLayer.new()
	_floor_loot.pick_requested.connect(_pick_up_floor_item)
	_floor_loot.pick_all_requested.connect(_pick_up_all_floor_items)
	add_child(_floor_loot)
	_loop_panel = LoopPanel.new()
	_loop_panel.settings_closed.connect(_restore_after_rebuild.bind("OpenLoopSettings"))
	_loop_panel.z_index = 420
	add_child(_loop_panel)
	_hud_status.item_rect_changed.connect(func() -> void:
		if not _simulation_active:
			_loop_panel.place_strip(_hud_status.get_global_rect()))
	_loop_panel.go_pressed.connect(func(scope: Dictionary): _dispatch(
		func(): return _game.loop_go(scope), "Advancing after this farm cycle"))
	_loop_panel.stay_pressed.connect(func(scope: Dictionary): _dispatch(
		func(): return _game.loop_stay(scope), "Staying to farm"))
	_loop_panel.cancel_pressed.connect(func(scope: Dictionary): _dispatch(
		func(): return _game.loop_cancel_retry(scope), "Retry cancelled"))
	_loop_panel.setting_changed.connect(func(changes: Dictionary): _dispatch(
		func(): return _game.set_loop_settings(changes), "Setting saved"))
	var toast_layer := CanvasLayer.new()
	toast_layer.name = "LoopToastLayer"
	toast_layer.layer = _TOAST_LAYER
	add_child(toast_layer)
	_loop_toast = LoopToast.new()
	_loop_toast.theme = theme # A CanvasLayer does not pass the theme on.
	toast_layer.add_child(_loop_toast)


## Mode lifecycle is owned by the shell. The game and its clock keep all
## existing listeners except these four presentation consumers.
func _disconnect_normal_presentation() -> void:
	_game.state_changed.disconnect(_on_state_changed)
	_game.simulation_advanced.disconnect(_on_simulation_advanced)
	_game.combat_events_resolved.disconnect(_on_combat_events_resolved)
	_game.clock().frame_advanced.disconnect(_arena_view.present_frame)


func _connect_normal_presentation() -> void:
	_game.state_changed.connect(_on_state_changed)
	_game.simulation_advanced.connect(_on_simulation_advanced)
	_game.combat_events_resolved.connect(_on_combat_events_resolved)
	_game.clock().frame_advanced.connect(_arena_view.present_frame)


func _enter_simulation() -> void:
	if _simulation_active or not _profile_ready or not _product_composed_runtime:
		return
	if (_suspended or is_instance_valid(_away_panel) or _inventory_open or _menu_inventory_open
			or is_instance_valid(_pack_popup) or is_instance_valid(_codex) or _skill_screen() != null
			or not _rank_picker_scope.is_empty() or not _salvage_prompt.is_empty() or _confirm_action >= 0
			or _skill_queued or not _pending_actions.is_empty() or _quit_retry_required
			or (_audio_panel != null and _audio_panel.is_open()) or (_loop_panel != null and _loop_panel.is_open())):
		_set_feedback("Close open panels and wait for pending actions.")
		return
	var current := _game.get_simulation_dashboard_model()
	if not current.get("available", false) or not current.get("live_attempt_available", false):
		return
	_flush_performance()
	_performance.reset_mode()
	_simulation_active = true
	_dashboard_model = current
	_dashboard_elapsed = 0.0
	_disconnect_normal_presentation()
	_game.simulation_dashboard_changed.connect(_on_dashboard_changed)
	_camera.reset()
	_camera_animate_next = false
	_arena_fit_queued = false
	_arena_view.clear_presentation()
	_floor_loot.update([], false, false)
	_reset_kill_streak()
	_loop_toast.reset()
	_toast_chips.clear()
	_toast_strip.clear()
	_reward_scope.clear()
	_shown_level = -1
	_new_pack_item = ""
	_feedback = ""
	_feedback_chips = false
	_expired_message = ""
	if _audio != null:
		_audio.quiet_combat_presentation()
	if _projectile_trace != null:
		_projectile_trace.clear(&"simulation_enter")
	# Retain process modes and visibility for actual menu/normal return.
	for control: Node in [_root.get_parent(), _arena_view, _backdrop, _low_hp,
			_floor_loot, _loop_panel, _kill_streak_view, _loop_toast.get_parent()]:
		_dashboard_hidden[control] = [control.process_mode, control.get("visible")]
		control.set("visible", false)
		control.process_mode = Node.PROCESS_MODE_DISABLED
	_last_model.clear()
	if not is_instance_valid(_dashboard):
		_dashboard = SimulationDashboard.new()
		add_child(_dashboard)
		_dashboard.setup(_widgets, {"normal": _request_normal_presentation, "speed": _simulation_speed,
			"resume": _simulation_resume, "retry": _simulation_retry, "menu": _simulation_menu})
	_dashboard.show()
	_render_dashboard()
	_dashboard.find_child("SimulationCycleSpeed", true, false).grab_focus()
	PlaytestTrace.event("visual_mode", {"mode": "simulation", "attempt": current.get("attempt_id"),
		"generation": current.get("generation")})


func _on_dashboard_changed(model: Dictionary) -> void:
	if not _simulation_active:
		return
	var boundary: bool = (model.get("app_state") != _dashboard_model.get("app_state")
		or model.get("time_scale") != _dashboard_model.get("time_scale")
		or model.get("generation") != _dashboard_model.get("generation")
		or model.get("attempt_id") != _dashboard_model.get("attempt_id")
		or model.get("run_mode") != _dashboard_model.get("run_mode"))
	if boundary:
		_flush_performance()
		_performance.reset_mode()
	var immediate: bool = (model.get("app_state") != _dashboard_model.get("app_state")
		or model.get("time_scale") != _dashboard_model.get("time_scale")
		or model.get("generation") != _dashboard_model.get("generation")
		or model.get("attempt_id") != _dashboard_model.get("attempt_id")
		or model.get("save_notice") != _dashboard_model.get("save_notice")
		or model.get("presentation_paused") != _dashboard_model.get("presentation_paused"))
	if model.get("app_state") == "MENU" and _dashboard_model.get("app_state") != "MENU":
		# The real menu boundary supersedes transient hidden-run feedback. An
		# explicit Return to Menu publishes synchronously before _dispatch sets
		# its fresh success feedback; do not clear that in the deferred teardown.
		_feedback = ""
		_feedback_chips = false
		_expired_message = ""
	_dashboard_model = model
	if model.get("app_state") == "MENU":
		call_deferred("_end_simulation_menu")
	elif immediate:
		_render_dashboard()


func _render_dashboard() -> void:
	if _simulation_active and is_instance_valid(_dashboard):
		_dashboard.update_model(_dashboard_model, _feedback, not _pending_actions.is_empty() or _restore_requested,
			not _suspended and (bool(_dashboard_model.get("live_attempt_available", false))
				or bool(_dashboard_model.get("terminal_attempt_available", false))))


func _process_simulation(delta: float) -> void:
	if not _feedback.is_empty() and _pending_actions.is_empty() and Time.get_ticks_msec() >= _feedback_expires_msec:
		_feedback = ""
		_render_dashboard()
	_dashboard_elapsed += delta
	if _dashboard_elapsed >= 0.25:
		_dashboard_elapsed = 0.0
		_dashboard_model = _game.get_simulation_dashboard_model()
		_render_dashboard()
	if not _restore_requested:
		_sample_performance()
	_trace.frame(delta, _trace_context())


func _simulation_speed() -> void:
	if _simulation_active and _dashboard_model.get("live_attempt_available", false) and _pending_actions.is_empty():
		var next := int(_dashboard_model.get("time_scale", 1)) % 4 + 1
		_dispatch(func(): return _game.set_time_scale(next), "Speed set to ×%d" % next)


func _simulation_retry() -> void:
	if _simulation_active and _dashboard_model.get("terminal_attempt_available", false) and _pending_actions.is_empty():
		_dispatch(_game.retry, "Retrying wave")


func _simulation_resume() -> void:
	if _simulation_active and not _restore_requested and not _suspended and not is_instance_valid(_away_panel) \
			and _dashboard_model.get("app_state") == "PAUSED" and _pending_actions.is_empty():
		_dispatch(func(): return _game.set_paused(false), "Resumed")


func _simulation_menu() -> void:
	if _simulation_active and _pending_actions.is_empty():
		_dispatch(_game.return_to_menu, "Returned to menu. Progress saved automatically.")


func _request_normal_presentation() -> void:
	if not _simulation_active or _restore_requested or not _pending_actions.is_empty() or _suspended or is_instance_valid(_away_panel):
		return
	# Close the warmed Simulation window before any normal layout work,
	# including the deferred staging frame and silent actor/FX hydration.
	_flush_performance()
	_performance.reset_mode()
	_restore_requested = true
	_render_dashboard()
	call_deferred("_prepare_normal_restore")


## Prepare the normal layout behind an opaque dashboard. The arena and all
## visual listeners stay disabled; the simulation continues at its own speed.
func _prepare_normal_restore() -> void:
	if not _simulation_active or not _restore_requested:
		return
	if _suspended or is_instance_valid(_away_panel):
		_block_normal_restore()
		return
	_dashboard_model = _game.get_simulation_dashboard_model()
	if _dashboard_model.get("app_state") == "MENU":
		_end_simulation_menu()
		return
	if not _dashboard_model.get("live_attempt_available", false) and not _dashboard_model.get("terminal_attempt_available", false):
		_block_normal_restore()
		return
	var model := _read_normal_model()
	_root.get_parent().show()
	_refresh(model, true, true)
	_restore_layout_signature = _make_layout_signature(model)
	get_tree().process_frame.connect(_finish_normal_restore, CONNECT_ONE_SHOT)


## The first visible frame uses the freshest same-frame ordinary and current
## cue snapshots. A changed run layout is never applied to a stale attempt.
func _finish_normal_restore() -> void:
	if not _simulation_active or not _restore_requested:
		return
	if _suspended or is_instance_valid(_away_panel):
		_block_normal_restore()
		return
	_dashboard_model = _game.get_simulation_dashboard_model()
	if _dashboard_model.get("app_state") == "MENU":
		_end_simulation_menu()
		return
	var model := _read_normal_model()
	if _make_layout_signature(model) != _restore_layout_signature:
		# A run boundary during layout allows one fresh stage, not an old pose.
		# The owner can explicitly retry once that transition finishes.
		_block_normal_restore()
		return
	var live := bool(_dashboard_model.get("live_attempt_available", false))
	var terminal := bool(_dashboard_model.get("terminal_attempt_available", false))
	var current := _game.snapshot(true)
	var cues := _game.snapshot_visual_state() if live else {}
	if live:
		if (cues.get("status") != &"ok" or cues.get("character_id") != model.get("selected_character_id")
				or cues.get("attempt_id") != model.get("attempt_id") or cues.get("generation") != model.get("generation")
				or current.tick != model.get("tick")):
			_block_normal_restore()
			return
		var capacity := _arena_view.current_restore_capacity(cues, _game.time_scale)
		if not bool(capacity.ok):
			capacity.merge({"selected": 0, "omitted": int(capacity.authoritative),
				"attempt": int(cues.attempt_id), "tick": int(cues.next_tick)})
			PlaytestTrace.event("visual_restore_capacity_hold", capacity)
			_block_normal_restore("Too many active threats to restore safely.")
			return
		if not _game.prime_current_visual_projection(current, cues):
			_block_normal_restore()
			return
	if not live and not terminal:
		_block_normal_restore()
		return
	_bind_player_visuals(model)
	if _audio != null:
		_audio.clear()
		_audio.set_presentation_clock(_game.presentation_paused(), _game.time_scale)
		_audio.set_area(StringName(model.get("area_id", "area_01")))
	var report: Dictionary = {"ok": true, "terminal": true}
	_pass_stage_wave(model)
	if live:
		report = _arena_view.restore_current(current, cues, _game.presentation_paused(),
			_game.time_scale, bool(model.get("boss", {}).get("enraged", false)))
	else:
		# Terminal snapshot can be empty. No dead body or last hit is fabricated.
		_arena_view.clear_presentation()
		_arena_view.render(current, false)
	if not report.get("ok", false):
		_block_normal_restore()
		return
	_performance.reset_mode() # The staged normal rebuild is not a warmed frame.
	_game.simulation_dashboard_changed.disconnect(_on_dashboard_changed)
	_simulation_active = false
	_restore_requested = false
	_dashboard_model.clear()
	_restore_shell_visibility()
	_connect_normal_presentation()
	_reward_scope.clear()
	_shown_level = int(model.get("level", 1))
	_feedback = ""
	_feedback_chips = false
	_render_accumulator = 0.0
	_camera_fit_area = &""
	_camera.reset()
	_camera_animate_next = false
	_arena_fit_queued = false
	_refresh(model)
	_fit_arena()
	_loop_panel.place_strip(_hud_status.get_global_rect())
	if _projectile_trace != null:
		_projectile_trace.observe_model(model)
	PlaytestTrace.event("visual_restore", report)
	PlaytestTrace.event("visual_mode", {"mode": "normal", "attempt": model.get("attempt_id"),
		"generation": model.get("generation")})
	_focus_default()


func _block_normal_restore(message: String = "Visual restore is unavailable.") -> void:
	_performance.reset_mode()
	_restore_requested = false
	_restore_layout_signature = ""
	_root.get_parent().hide()
	_arena_view.hide()
	_arena_view.clear_presentation()
	_last_model.clear()
	_layout_signature = ""
	_set_feedback(message)


func _restore_shell_visibility() -> void:
	for control: Node in _dashboard_hidden:
		if is_instance_valid(control):
			var previous: Array = _dashboard_hidden[control]
			control.process_mode = int(previous[0])
			control.set("visible", bool(previous[1]))
	_dashboard_hidden.clear()
	_dashboard.hide()


func _end_simulation_menu() -> void:
	if not _simulation_active or _dashboard_model.get("app_state") != "MENU":
		return
	_flush_performance()
	_performance.reset_mode()
	_game.simulation_dashboard_changed.disconnect(_on_dashboard_changed)
	_simulation_active = false
	_restore_requested = false
	_dashboard_model.clear()
	_restore_shell_visibility()
	_connect_normal_presentation()
	_layout_signature = ""
	_camera_fit_area = &""
	_shown_level = -1
	_reward_scope.clear()
	_arena_view.clear_presentation()
	if _audio != null:
		_audio.clear()
	_refresh(_read_normal_model(), true)
	PlaytestTrace.event("visual_mode", {"mode": "normal", "reason": "menu"})


func _refresh(model: Dictionary, force_rebuild: bool = false, staging_restore: bool = false) -> void:
	if _simulation_active and not staging_restore:
		return
	_guide.observe(model)
	_note_pack_room(model)
	_last_model = model.duplicate(true)
	_trace_model_changes(model)
	_sync_skill_screen(model) # Before any rebuild: a run must not start under the overlay.
	if String(model.get("app_state", "")) != "RUNNING":
		_render_fps_text = CombatHud.RENDER_FPS_UNAVAILABLE
	if _arena_view != null:
		_bind_player_visuals(model)
	var show_arena := String(model.get("app_state", "MENU")) != "MENU"
	_arena_view.visible = show_arena and not staging_restore
	if not show_arena:
		_camera.reset()
		_camera_fit_area = &""
		_boss_safe_fit = false
		_arena_view.scale = Vector2.ONE
		if is_inside_tree():
			_arena_view.position = get_viewport_rect().size * 0.5
	if _backdrop != null:
		_backdrop.call("set_mode", MenuBackdrop.Mode.MENU if String(model.get("app_state", "MENU")) == "MENU" else MenuBackdrop.Mode.COMBAT)
	var arena: ArenaDefinition = model.get("arena")
	if arena != null or _game != null:
		_arena_view.arena = arena if arena != null else _game.arena()
	_arena_view.set_area(StringName(model.get("area_id", "area_01")))
	var boss: Dictionary = model.get("boss", {})
	var boss_present: bool = bool(boss.get("present", false))
	# A conquest's camera is composed once per stage, not when the boss appears.
	# Keep it while the failure/retry/result screen retains the arena, including
	# automatic same-area transitions to farming. A separately started farm is
	# boss-free and can use its larger ground-only framing.
	var fit_area := StringName(model.get("area_id", "area_01"))
	var run_mode := String(model.get("run_mode", ""))
	if show_arena and _camera_fit_area != fit_area:
		_camera_fit_area = fit_area
		_camera.reset()
		_boss_safe_fit = run_mode != "FARM" or boss_present
		_camera_animate_next = false
		_request_arena_fit()
	elif show_arena and boss_present and not _boss_safe_fit:
		# Defensive rare case: reserve clearance if a boss is introduced in
		# a previously boss-free route; then do not oscillate on death.
		_boss_safe_fit = true
		_camera_animate_next = _camera.has_value()
		_request_arena_fit()
	if not staging_restore:
		_set_boss_enraged(boss_present and bool(boss.get("enraged", false)))
		_announce_level(model)
	if not staging_restore and _audio != null:
		_audio.set_area(StringName(model.get("area_id", "area_01")))
		_audio.set_scene_mode(&"menu" if String(model.get("app_state", "MENU")) == "MENU" else &"combat")
	var signature: String = _make_layout_signature(model)
	if force_rebuild or signature != _layout_signature:
		var old_scroll: int = 0 if _inventory_scroll == null else _inventory_scroll.scroll_vertical
		var focused: Control = get_viewport().gui_get_focus_owner()
		var focus_name: String = String(focused.name) if focused != null and is_ancestor_of(focused) else ""
		PlaytestTrace.event("ui_rebuild", {"forced": force_rebuild, "state": String(model.get("app_state", "")), "wave": int(model.get("wave", 0)), "signature_changed": signature != _layout_signature})
		_layout_signature = signature
		_build_presentation(model)
		if _inventory_scroll != null:
			_inventory_scroll.set_deferred("scroll_vertical", old_scroll)
		call_deferred("_restore_after_rebuild", focus_name)
	else:
		_update_dynamic_hud(model)
	if not staging_restore:
		_update_floor_loot(model)
		_update_loop_panel(model)
	_update_status(model)
	_update_goal(model)
	_arbitrate_notices(0.0)


## Drops show while the run is on. A defeat keeps them for the retry, but nothing can be picked
## up until it starts.
func _update_floor_loot(model: Dictionary) -> void:
	if _floor_loot == null:
		return
	var rows: Array = model.get("floor_loot", [])
	var pushed_out := _floor_loot.update(rows, String(model.get("app_state", "")) in ["RUNNING", "PAUSED"],
		model.get("inventory", []).size() >= Widgets.pack_capacity(model))
	_toast_chips.note_floor(rows.size(), pushed_out)
	_place_floor_loot()


func _place_floor_loot() -> void:
	if (_floor_loot == null or not _floor_loot.visible or _arena_view == null or _content == null
			or _toast_strip == null):
		return
	var keep_out: Array[Rect2] = []
	for area: Rect2 in ToastStrip.floating_rects():
		keep_out.append(Rect2(area.position + _toast_strip.global_position, area.size))
	_floor_loot.place(_arena_view.position, _arena_view.scale.x, _content.get_global_rect(), keep_out)


func _pick_up_floor_item(floor_id: int) -> void:
	if _game == null or not _profile_ready:
		return
	var found := ""
	for row: Dictionary in _last_model.get("floor_loot", []):
		if int(row["floor_id"]) == floor_id:
			found = _loot_name(String(row["template_id"]))
	var result := _game.pick_up_floor_loot(floor_id)
	if not result.get("accepted", false):
		_set_feedback(_floor_rejection(StringName(result.get("reason", ""))))
		return
	_new_pack_item = String(result["item_instance_id"])
	if _audio != null:
		_audio.play_ui(&"confirm")
	_set_feedback("Picked up %s." % found)


func _pick_up_all_floor_items() -> void:
	if _game == null or not _profile_ready:
		return
	var result := _game.pick_up_all_floor_loot()
	if not result.get("accepted", false):
		_set_feedback(_floor_rejection(StringName(result.get("reason", ""))))
		return
	if _audio != null:
		_audio.play_ui(&"confirm")
	var picked := int(result["picked"])
	var left := int(result["left"])
	_set_feedback("Picked up %d %s." % [picked, "item" if picked == 1 else "items"] if left == 0
		else "Picked up %d. Pack full: %d left on the floor." % [picked, left])
	# The button leaves with the last drop; keyboard focus must not be lost with it.
	call_deferred("_focus_default")


func _floor_rejection(reason: StringName) -> String:
	match reason:
		&"pack_full":
			return "Pack is full. Salvage an item, then pick it up."
		&"floor_item_gone":
			return "That drop is gone."
	return "Could not pick up. Try again."


## The chip of the screen that is up; the menu's is built into each new menu.
func _update_goal(model: Dictionary) -> void:
	if _combat_goal == null:
		return
	var view := _goals.current(model, Time.get_ticks_msec())
	var in_menu := String(model.get("app_state", "MENU")) == "MENU"
	_combat_goal.show_goal({} if in_menu else view)
	if in_menu:
		_combat_goal.forget()
	else:
		_combat_goal.announce(view, model)
	(_combat_goal.get_parent() as Control).visible = _combat_goal.visible and _combat_goal.seconds_left > 0.0
	if in_menu and is_instance_valid(_menu_goal):
		_menu_goal.show_goal(view)
	var goal := String(view.get("id", ""))
	if goal != _traced_goal:
		_traced_goal = goal
		PlaytestTrace.event("next_goal_changed", {"goal_id": goal})


## V101-D119: one notice at a time in a fight. Louder first: a save failure, a strip with an offer
## or countdown, a message or warning, a claim toast, the quest banner, rewards and the standing
## lost note, a plain status.
## The quieter ones keep their state and come back; the banner's seconds run only while it is up.
func _arbitrate_notices(delta: float) -> void:
	if _loop_panel == null or _toast_strip == null or _combat_goal == null:
		return
	_place_kill_streak()
	var state := String(_last_model.get("app_state", "MENU"))
	var fighting := state in ["RUNNING", "PAUSED"]
	var alarm: bool = _startup_load_failed or _quit_retry_required or _quit_stale_profile \
		or not String(_last_model.get("save_notice", "")).is_empty()
	var strip := _loop_panel.notice_rank()
	var footer: int = _toast_strip.call("notice_rank")
	var strip_wins := strip == 2 and not alarm
	var footer_wins := not strip_wins and (footer == 4 or (alarm and footer > 0))
	var busy := strip_wins or footer_wins
	if _claim_blocked != (fighting and busy):
		_claim_blocked = fighting and busy
		_update_loop_toast()
	var claim := _loop_toast != null and _loop_toast.visible
	# A defeat keeps its own message and countdown: no quest banner beside them.
	var goal := not state in ["MENU", "FAILED"] and _combat_goal.visible and _combat_goal.seconds_left > 0.0 \
		and not (fighting and (busy or claim))
	if goal:
		_combat_goal.seconds_left -= delta
	(_combat_goal.get_parent() as Control).visible = goal
	# Reward chips, and the standing note of what a full Pack has cost, yield to the short notices.
	var chips := footer in [1, 2] and not (strip_wins or claim or goal)
	# A loss is read even beside a strip's offer (V101-D112): the footer and the strip do not overlap.
	var loss: bool = strip_wins and _toast_strip.call("has_loss_warning")
	_status_toast.modulate.a = 1.0 if not fighting or footer_wins or chips or loss else 0.0
	# An offer's buttons stay clickable, so the strip that holds them is never only invisible.
	_loop_panel.set_notice_shown(not fighting or strip == 2
		or (strip == 1 and footer == 0 and not claim and not goal))


## A small line under the wallet (V101-D119).
func _place_kill_streak() -> void:
	var plate: Variant = _hud_controls.get("side_plate")
	if not _kill_streak_view.visible or not is_instance_valid(plate):
		return
	var rect := (plate as Control).get_global_rect()
	_kill_streak_view.position = Vector2(rect.end.x - _KILL_STREAK_SIZE.x, rect.end.y + 7.0)
	_kill_streak_view.size = _KILL_STREAK_SIZE


## Keeps the toast outside the fight zone: the right end of the combat status row, or beside the
## footer toast in the menu and on the Bounty Board opened from it. The open combat Pack reaches
## the status row, so toasts wait until it closes; so they do under the skill screen's cards.
func _update_loop_toast() -> void:
	if _loop_toast == null:
		return
	_loop_toast.set_held(_inventory_open or _skill_screen() != null or _claim_blocked, Time.get_ticks_msec())
	if not _loop_toast.visible:
		return
	var width: float = _loop_toast.custom_minimum_size.x
	if _hud_status.visible:
		var row := _hud_status.get_global_rect()
		_loop_toast.position = Vector2(row.end.x - width, row.end.y - _loop_toast.size.y) # Under the streak.
	else:
		var footer := _status_toast.get_global_rect()
		_loop_toast.position = Vector2(footer.end.x + 20.0, footer.get_center().y - _loop_toast.size.y * 0.5)


func _update_loop_panel(model: Dictionary) -> void:
	if _loop_panel != null:
		_loop_panel.update(model, _inventory_open or _menu_inventory_open or not _rank_picker_scope.is_empty())


func _build_presentation(model: Dictionary) -> void:
	_performance.note_ui_rebuild()
	_widgets.reset()
	var mode := String(model.get("app_state", "MENU"))
	_hold_footer_height(mode)
	var pack_focus := PackPopup.focus_anchor(_pack_popup)
	var carried := CombatHud.carry(_hud_controls)
	_hud_controls = {}
	_skill_controls = {}
	if is_instance_valid(_pack_popup):
		remove_child(_pack_popup)
		_pack_popup.queue_free()
	_pack_popup = null
	_menu_goal = null
	# Old+new container children must not share layout for a frame. That
	# temporarily doubled the free-zone width while rebuilding an open Pack
	# or changing RUNNING/FAILED. Detach immediately; defer actual destruction
	# until signal callbacks have returned, preserving safe activation semantics.
	# The menu has no visible arena to fit. Keep its published controls alive
	# until the frame boundary as before, so a synchronous profile refresh
	# (e.g. equip) does not hand input an unlaid replacement StartRun control.
	for holder: Control in [_header, _top_hud, _content, _footer]:
		for child: Node in holder.get_children():
			if child == _status_toast:
				continue
			if mode != "MENU":
				holder.remove_child(child)
			child.queue_free()
	_inventory_scroll = null
	_inventory_panel = null
	_inventory_feedback = null
	_inventory_inspection = Callable()
	_inventory_toggle_button = null
	_menu_inventory_button = null
	_footer.add_theme_constant_override("separation", 28 if mode == "MENU" else 16)
	# In a fight the toast slot and the utility row take the same room, which centres the skill bar.
	_status_toast.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if mode == "MENU" else Control.SIZE_EXPAND
	_status_toast.modulate.a = 1.0
	_top_hud.visible = mode != "MENU"
	_hud_status.visible = mode != "MENU"
	_root.add_theme_constant_override("separation", _MENU_ROW_GAP if mode == "MENU" else _COMBAT_ROW_GAP)
	_content.alignment = BoxContainer.ALIGNMENT_CENTER if mode == "MENU" else BoxContainer.ALIGNMENT_BEGIN
	if mode == "MENU": _show_menu(model)
	else: _show_combat(model, carried)
	if _pack_popup != null:
		add_child(_pack_popup)
		PackPopup.set_focus_anchor(_pack_popup, pack_focus)
		if is_instance_valid(_codex):
			# GUI hit testing follows tree order, even when the Codex draws above Pack.
			move_child(_codex, -1)
		_show_pack_hint(PackPopup.selection(_pack_popup))
	var tail := HBoxContainer.new()
	tail.add_theme_constant_override("separation", 14)
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL if mode == "MENU" else Control.SIZE_SHRINK_END
	tail.alignment = BoxContainer.ALIGNMENT_END
	tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if bool(model.get("w2_playtest", false)):
		var rewards_on: bool = model.get("w2_reward_mode") == "approved_trial"
		var marker := _widgets.styled_label(
			"W2 REWARD PLAYTEST · MASTERY ON" if rewards_on else "W2 PLAYTEST · NO LOOT / XP", &"MutedLabel")
		marker.name = "W2PlaytestNotice"
		marker.visible = _debug_labels()
		# Debug caption: small and quiet so it never competes with the HUD.
		marker.add_theme_font_size_override("font_size", VoidTokens.FONT_MIN)
		marker.modulate = Color(1.0, 1.0, 1.0, 0.7)
		marker.tooltip_text = (("Loot, wallet, XP and Mastery gains are saved in this trial. "
			+ ("Rank I plays Areas 01-03 and unlocks Cinder Steppe; eligible Base characters can choose a profession in the menu."
				if v101_profile_runtime.uses_reward_playtest_rank1() else "Rank I is off.")) if rewards_on
			else "Isolated five-weapon test. Loot, XP and Mastery are not enabled.")
		tail.add_child(marker)
	else:
		tail.add_child(_widgets.styled_label("IDLE COMBAT", &"MutedLabel"))
	var typed: bool = bool(model.get("v101", false))
	_guide_button = null
	if mode == "MENU" and typed and _profile_ready and _rank_picker_scope.is_empty() and not model.get("w2_rank1_read_only", false):
		_guide_button = _widgets._button(_guide.caption(model), _toggle_guide)
		_guide_button.name = "SessionGuide"
		tail.add_child(_guide_button)
	# In a fight these join the one utility row (V101-D119); the menu keeps them in its footer.
	var utility: bool = mode != "MENU" and _hud_controls.has("utility_row")
	if model.has("loop") and _loop_panel != null:
		var settings_button: Button = _widgets.icon_button("auto_run", "Auto run settings", _loop_panel.toggle_settings, 24.0) \
			if utility else _widgets._button("AUTO RUN", _loop_panel.toggle_settings)
		settings_button.name = "OpenLoopSettings"
		settings_button.tooltip_text = "Auto run settings"
		if utility:
			CombatHud.add_utility(_hud_controls, settings_button)
		else:
			tail.add_child(settings_button)
	if _audio_panel != null:
		var opener: Button = _audio_panel.make_opener(_widgets)
		if utility:
			CombatHud.add_utility(_hud_controls, opener)
		else:
			tail.add_child(opener)
	_quit_button = null
	if mode == "MENU" or not typed:
		var retry_caption := "RETRY QUIT" if typed else "RETRY SAVE & QUIT"
		var quit_caption := "QUIT WITHOUT SAVING" if _startup_load_failed or _quit_stale_profile else "QUIT"
		_quit_button = _widgets._button(retry_caption if _quit_retry_required and not _quit_stale_profile
			else quit_caption, _attempt_checkpoint_and_quit)
		_quit_button.name = "QuitButton"
		_quit_button.custom_minimum_size.x = 130.0
		tail.add_child(_quit_button)
	# An empty tail would still take a separation and push the skill bar off centre.
	tail.visible = mode == "MENU" or tail.get_children().any(func(child: Control) -> bool: return child.visible)
	_footer.add_child(tail)
	_update_dynamic_hud(model)
	_update_status(model)
	_request_arena_fit()


## Defeat drops skill controls for Base and ranked characters. Preserve the actual
## running footer height (including compact/mobile layout), not the visibility of
## a class strip. Keep the logical reserve through resize and retry: releasing
## it while FAILED would shrink the footer, then jump again upon retry. The
## actual menu boundary releases the hold; compact layouts can still grow.
func _hold_footer_height(mode: String) -> void:
	if mode == "MENU":
		_footer.custom_minimum_size.y = 0.0
	elif mode == "FAILED":
		_footer.custom_minimum_size.y = maxf(_footer.custom_minimum_size.y, _footer.size.y)


## Developer captions (playtest marker, FPS) stay hidden in normal play: launch with `-- --debug-hud`.
func _debug_labels() -> bool:
	return _launch_user_args().has("--debug-hud")


## Coalesce resize/rebuild requests after containers have settled. In particular,
## do not retarget from an intermediate minimum size produced by reparenting.
func _request_arena_fit() -> void:
	if _simulation_active or _arena_fit_queued or not is_inside_tree():
		return
	_arena_fit_queued = true
	# A one-shot signal connected directly to this instance is automatically
	# disconnected on destruction. A suspended await could resume after the
	# scene had been freed (cold re-open/quit and integration fixtures).
	get_tree().process_frame.connect(_fit_after_layout, CONNECT_ONE_SHOT)


func _fit_after_layout() -> void:
	_arena_fit_queued = false
	if is_inside_tree() and not _simulation_active:
		_fit_arena()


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
		var margin: Vector3 = _BOSS_FIT_BY_AREA.get(_camera_fit_area, _DEFAULT_BOSS_FIT)
		visual_bounds = visual_bounds.grow_individual(margin.x, margin.y, margin.x, margin.z)
		if zone.size.x > 16.0 and zone.size.y > 16.0:
			zone = zone.grow(-8.0)
	## The arena never grows past native size: actor proportions are tuned for scale 1.0 (art bible).
	var factor: float = ArenaCameraFit.fit_scale(zone, visual_bounds, 0.01 if _boss_safe_fit else 0.5)
	var before_scale: float = _camera.target_scale() if _camera.has_value() else _arena_view.scale.x
	var animate: bool = _camera_animate_next
	_camera_animate_next = false
	var target_position: Vector2 = ArenaCameraFit.fit_position(zone, visual_bounds, factor)
	_camera.retarget(factor, target_position, animate)
	_apply_arena_camera()
	if not is_equal_approx(before_scale, factor):
		PlaytestTrace.event("arena_fit", {"scale_before": snappedf(before_scale, 0.001), "scale_after": snappedf(factor, 0.001), "boss_safe": _boss_safe_fit, "animated": _camera.is_animating(), "zone": zone.size, "position": target_position})


func _advance_arena_camera(delta: float) -> void:
	var was_animating: bool = _camera.is_animating()
	if _camera.advance(delta):
		_apply_arena_camera()
	if was_animating and not _camera.is_animating():
		PlaytestTrace.event("arena_fit_done", {"scale": snappedf(_camera.current_scale(), 0.001), "position": _arena_view.position})


func _apply_arena_camera() -> void:
	if _arena_view == null or not _camera.has_value():
		return
	_arena_view.scale = Vector2.ONE * _camera.current_scale()
	_arena_view.position = _camera.current_position()
	if is_inside_tree():
		var viewport := get_viewport_rect()
		var view_scale := maxf(_arena_view.scale.x, 0.01)
		_arena_view.set_camera_exterior(Rect2(
			(viewport.position - _arena_view.position) / view_scale,
			viewport.size / view_scale))
	_place_floor_loot()


func _toggle_inventory() -> void:
	if _simulation_active:
		return
	# Keep the pack closed during normal combat so the central arena stays visible.
	_inventory_open = not _inventory_open
	if not _inventory_open:
		_inspected_item = ""
		_clear_pack_salvage()
	if _inventory_panel != null and not _inventory_open:
		_inventory_panel.hide()
	if _pack_popup != null and not _inventory_open:
		_pack_popup.hide()
	# Closed inventory content can be stale by design; rebuild from the
	# current committed model only when the player opens/closes the panel.
	_refresh(_current_read_model(), true)
	_update_loop_toast() # Held before the next event, shown again as soon as the Pack closes.
	if _inventory_open:
		UiMotion.fade_in(_pack_popup)
	_settle_pack_focus(_inventory_open, "CombatInventory")


func _toggle_menu_inventory() -> void:
	if _simulation_active:
		return
	if not _profile_ready or bool(_last_model.get("w2_rank1_read_only", false)): return
	if _skill_screen() != null: return # Two modals pulling focus from each other never stop.
	_reset_rank_picker()
	if _confirm_action >= 0:
		_game.cancel_discard(_confirm_action)
		_confirm_action = -1
	_menu_inventory_open = not _menu_inventory_open
	if not _menu_inventory_open:
		_inspected_item = ""
		_clear_pack_salvage()
	var model := _current_read_model()
	if not _swap_menu_pack_in_place(model):
		_refresh(model, true)
	if _menu_inventory_open:
		UiMotion.fade_in(_pack_popup)
	_settle_pack_focus(_menu_inventory_open, "MenuInventory")


## Opening or closing the typed menu Pack only mounts or frees the modal: when nothing else the
## menu shows has changed, the menu underneath is kept instead of being built again.
func _swap_menu_pack_in_place(model: Dictionary) -> bool:
	if (not bool(model.get("v101", false)) or String(model.get("app_state", "")) != "MENU"
			or bool(model.get("w2_rank1_read_only", false)) or not _rank_picker_scope.is_empty()
			or (_menu_inventory_open == is_instance_valid(_pack_popup))):
		return false
	var wanted := _menu_inventory_open
	_menu_inventory_open = not wanted
	var unchanged := _make_layout_signature(model) == _layout_signature
	_menu_inventory_open = wanted
	if not unchanged:
		return false
	_last_model = model.duplicate(true)
	_layout_signature = _make_layout_signature(model)
	for rank_name: String in ["OpenFirstAdvancement", "OpenRankUp"]:
		var rank_button := _content.find_child(rank_name, true, false) as Button
		if rank_button != null:
			rank_button.visible = not wanted
	if wanted:
		_inventory_panel = _build_inventory_panel(model)
		add_child(_pack_popup)
		_show_pack_hint(PackPopup.selection(_pack_popup))
	else:
		remove_child(_pack_popup)
		_pack_popup.queue_free()
		_pack_popup = null
		_inventory_scroll = null
		_inventory_panel = null
		_inventory_feedback = null
		_inventory_inspection = Callable()
	_update_dynamic_hud(model)
	_update_status(model)
	_update_loop_panel(model)
	return true


## The typed Pack is a modal: opening moves keyboard focus into it and closing returns it to the
## control that opened it. Deferred so it runs after the rebuild's own focus restoration.
func _settle_pack_focus(opened: bool, opener: String) -> void:
	if opened:
		if _pack_popup != null:
			call_deferred("_focus_pack_popup")
	else:
		call_deferred("_restore_focus", opener)


func _focus_pack_popup() -> void:
	if not is_instance_valid(_pack_popup):
		return
	var target := PackPopup.default_focus(_pack_popup)
	if target != null and _can_focus(target):
		target.grab_focus()


func _begin_discard(item_id: String) -> void:
	if not _profile_ready: return
	var result: Dictionary = _game.discard(item_id)
	if result.get("reason") == &"confirmation_required":
		_confirm_action = int(result.action_id)
		_set_feedback("Confirm permanent discard?")
		_refresh(_current_read_model(), true)


func _on_state_changed(model: Dictionary) -> void:
	if _simulation_active:
		return
	if _projectile_trace != null:
		_projectile_trace.observe_model(model)
	var previous_state: String = String(_last_model.get("app_state", ""))
	var previous_character: String = String(_last_model.get("selected_character_id", ""))
	var previous_equipment: Variant = _last_model.get("equipment", {})
	var previous_generation: int = int(_last_model.get("generation", -1))
	var previous_attempt: int = int(_last_model.get("attempt_id", -1))
	_last_model = model.duplicate(true)
	var current_state: String = String(model.get("app_state", ""))
	var current_character: String = String(model.get("selected_character_id", ""))
	var current_rank_scope: Dictionary = model.get("w2_rank1_scope", model.get("rank_up", {}).get("scope", {}))
	if not _rank_picker_scope.is_empty() and not RankMenu.matches_scope(current_rank_scope, _rank_picker_scope):
		_reset_rank_picker()
	if not _salvage_prompt.is_empty() and not _salvage_prompt_holds(model):
		_clear_pack_salvage()
	var profile_boundary: bool = not previous_state.is_empty() and previous_character != current_character
	if profile_boundary or (not _new_pack_item.is_empty() and not _pack_has_item(model, _new_pack_item)):
		_new_pack_item = ""
	var identity_boundary: bool = previous_generation >= 0 and (previous_generation != int(model.get("generation", -1)) or previous_attempt != int(model.get("attempt_id", -1)))
	var menu_boundary: bool = (previous_state in ["RUNNING", "PAUSED", "FAILED"] and current_state == "MENU") or (previous_state == "MENU" and current_state in ["RUNNING", "PAUSED", "FAILED"])
	var run_boundary: bool = profile_boundary or identity_boundary or menu_boundary
	var terminal_transition: bool = current_state == "FAILED" and previous_state in ["RUNNING", "PAUSED"]
	if run_boundary:
		if is_instance_valid(_codex):
			focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
			_codex.queue_free()
			_codex = null
		_camera.reset()
		_camera_animate_next = false
	if terminal_transition and _arena_view != null:
		_arena_view.retain_terminal_presentation()
		_inventory_open = false
		_menu_inventory_open = false
	if terminal_transition and not _feedback_chips and _pending_actions.is_empty() and not _quit_retry_required:
		_feedback = "" # An earlier action ("Run started") says nothing about the defeat.
	if run_boundary and _arena_view != null and _game != null:
		print("[PLAYTEST][LIFECYCLE] cleanup boundary=state:%s->%s character=%s generation=%d attempt=%d" % [previous_state, current_state, current_character, int(model.get("generation", -1)), int(model.get("attempt_id", -1))])
		if current_state == "MENU" and bool(model.get("v101", false)):
			_quit_retry_required = false
		# Keep the FAILED terminal rig/effect visible until Retry or exiting the run; the public
		# simulation_advanced signal still delivers the terminal empty snapshot after stop.
		if current_state != "FAILED":
			_arena_view.clear_presentation()
			if _audio != null:
				_audio.clear()
			_bind_player_visuals(model)
			_pass_stage_wave(model)
			_arena_view.render(_game.snapshot())
		else:
			print("[PLAYTEST][LIFECYCLE] terminal_hold state=FAILED")
		_playtest_event_logs = 0
		_reward_scope.clear()
	if profile_boundary and _loop_toast != null:
		_loop_toast.reset() # Another character's claims are not this one's.
	if profile_boundary or run_boundary:
		if _confirm_action >= 0 and _profile_ready: _game.cancel_discard(_confirm_action)
		_confirm_action = -1
	if run_boundary or terminal_transition:
		_reset_kill_streak()
		_inspected_item = ""
		_skill_queued = false
	if profile_boundary or run_boundary:
		_inventory_open = false
		if current_state != "MENU" or profile_boundary:
			_menu_inventory_open = false
	if previous_character != current_character or previous_equipment != model.get("equipment", {}):
		print("[PLAYTEST][EQUIPMENT] committed character=%s equipment=%s generation=%d attempt=%d" % [current_character, JSON.stringify(model.get("equipment", {})), int(model.get("generation", -1)), int(model.get("attempt_id", -1))])
	_refresh(_last_model)


func _bind_player_visuals(model: Dictionary) -> void:
	_arena_view.set_typed_player_family(StringName(model.get("weapon_family", "")) if model.get("v101", false) else &"")
	_arena_view.set_player_equipment(model.get("equipment", {}))


## V101-D107: an ordinary enemy's look is fixed at spawn, so the layer learns the stage wave before
## each snapshot is drawn. Read from the run itself: a new wave can spawn before the next read
## model. Rift has no stage wave and stays painted.
func _pass_stage_wave(model: Dictionary) -> void:
	var rift := String(model.get("run_mode", "")) == "RIFT"
	_arena_view.enemy_layer().set_stage_wave(0 if rift else _game.director.run.wave)


func _on_simulation_advanced(snapshot: SimulationSnapshot) -> void:
	if _simulation_active:
		return
	_pass_stage_wave(_last_model)
	CombatPresentationBridge.observe_snapshot(_arena_view, snapshot)
	var count := _kill_streak.count
	_kill_streak.advance(snapshot.tick - 1)
	if _kill_streak.count != count and _kill_streak_view != null:
		_kill_streak_view.show_count(_kill_streak.count)


func _reset_kill_streak() -> void:
	_kill_streak.reset()
	if _kill_streak_view != null:
		_kill_streak_view.show_count(0)


func _write_playtest_projectile(row: Dictionary) -> void:
	print("[PLAYTEST][PROJECTILE] " + JSON.stringify(row))


func _on_combat_events_resolved(events: Array[Dictionary]) -> void:
	if _simulation_active:
		return
	if _projectile_trace != null:
		_projectile_trace.observe_events(events)
	var accepted: Array[Dictionary] = CombatPresentationBridge.apply_resolved(_arena_view, events, _last_model)
	if accepted.is_empty():
		return
	var live_player_id: int = _arena_view.player_actor_id()
	for event: Dictionary in accepted:
		var event_type: StringName = StringName(str(event.get("type", "")))
		var is_player_hurt: bool = (event_type == SimEvent.ATTACK_HIT
			and int(event.get("target_id", -1)) == live_player_id
			and (not event.get("typed", false) or int(event.get("applied_damage", 0)) > 0))
		var is_player_death: bool = event_type == SimEvent.ACTOR_DIED and int(event.get("actor_id", -1)) == live_player_id
		if is_player_death:
			_reset_kill_streak()
		if (event_type == SimEvent.ATTACK_HIT and event.get("killed", false)
				and live_player_id > 0 and int(event.get("actor_id", -1)) == live_player_id
				and int(event.get("target_id", -1)) != live_player_id
				and String(_last_model.get("app_state", "")) in ["RUNNING", "PAUSED"]):
			var milestone := _kill_streak.record_kill(int(event.get("tick", -1)))
			_kill_streak_view.show_count(_kill_streak.count, milestone > 0, _arena_view.fx_layer().is_reduced())
			if milestone > 0 and _audio != null:
				_audio.play_streak(milestone)
		if is_player_death or is_player_hurt:
			if is_player_death or _playtest_event_logs < _PLAYTEST_EVENT_LOG_CAP:
				print("[PLAYTEST][COMBAT] type=%s generation=%d attempt=%d tick=%d actor=%d target=%d" % ["PLAYER_DEATH" if is_player_death else "PLAYER_HURT", int(event.get("generation", -1)), int(event.get("attempt_id", -1)), int(event.get("tick", -1)), int(event.get("actor_id", -1)), int(event.get("target_id", -1))])
				if not is_player_death: _playtest_event_logs += 1


static func _pack_has_item(model: Dictionary, id: String) -> bool:
	for item: Dictionary in model.get("inventory", []):
		if String(item.get("item_instance_id", "")) == id:
			return true
	return false


func _on_event(event: Dictionary) -> void:
	if _simulation_active:
		# Keep the actual accepted owner event in the diagnostic stream, not a
		# reconstructed scope from an earlier normal frame. No visual/audio replay.
		PlaytestTrace.event("simulation_event", {"type": event.get("type", ""),
			"character": event.get("character_id", ""), "generation": event.get("session_generation", -1),
			"attempt": event.get("attempt_id", -1), "spawn": event.get("spawn_id", ""),
			"exp": event.get("exp", 0), "wallet_credit": event.get("wallet_credit", {}),
			"loot": event.get("loot_status", "")})
		return
	if _audio != null and String(event.get("type", "")) == "chest_opened":
		_audio.play_ui(&"rare")
	# Claims and milestones belong to the profile, not to an attempt: they also arrive in the menu.
	if _loop_toast != null and _loop_toast.push(event, Time.get_ticks_msec()):
		PlaytestTrace.event("loop_toast", {"text": _loop_toast.plain_text()})
		_update_loop_toast()
		return
	if not _scoped_presentation_event(event):
		return
	if String(event.get("type", "")) == "boss_enraged":
		_set_boss_enraged(true)
	if _arena_view != null:
		var shown := event
		if event.get("loot_status") == "rejected" and (_pack_refused(event) or event.get("loot_rejection_reason") == "manual_pickup"):
			shown = event.duplicate()
			shown["loot_quiet"] = true # The floor tag or full pack card already covers it.
		_arena_view.apply_published_event(shown)
	if _audio != null: _audio.apply_reward(event)
	if String(event.get("type", "")) == "enemy_reward":
		_reward_scope = {"attempt_id": event.get("attempt_id", 0), "session_generation": event.get("session_generation", 0), "character_id": event.get("character_id", "")}
		var loot: String = String(event.get("loot_status", ""))
		if loot == "admitted" and bool(_last_model.get("v101", false)):
			var admitted_id := String(event.get("loot_item_instance_id", ""))
			if not admitted_id.is_empty():
				_new_pack_item = admitted_id
		var earned: String = "EXP +%s" % Widgets.progression_points(
			int(event.get("exp", 0)), int(event.get("exp_scale", 1)))
		if loot == "admitted": earned += "  ·  FOUND " + _loot_name(String(event.get("loot_template_id", "ITEM"))).to_upper()
		elif loot == "rejected":
			var full: bool = event.get("loot_rejection_reason") == String(V101ProfileItems.CODE_FULL)
			if event.get("loot_rejection_reason") == "manual_pickup":
				pass # Visible on the ground.
			elif event.has("loot_floor_id"):
				earned += "  ·  INVENTORY FULL — %s ON THE FLOOR" % _loot_name(String(event.get("loot_template_id", "LOOT"))).to_upper()
			elif full or _last_model.get("w2_reward_mode") != "approved_trial":
				earned += "  ·  INVENTORY FULL — %s LOST" % _loot_name(String(event.get("loot_template_id", "LOOT"))).to_upper()
			else:
				earned += "  ·  LOOT NOT STORED"
		if _last_model.get("w2_reward_mode") == "approved_trial":
			var wallet: Dictionary = event.get("wallet_credit", {})
			if int(wallet.get("gold", 0)) > 0:
				earned += "  ·  GOLD +%d" % int(wallet["gold"])
			if int(wallet.get("cogs", 0)) > 0:
				earned += "  ·  COGS +%d" % int(wallet["cogs"])
			if int(wallet.get("capped_gold", 0)) > 0 or int(wallet.get("capped_cogs", 0)) > 0:
				earned += "  ·  WALLET LIMIT"
		_set_feedback(earned, true)
		_toast_reward(event, "" if event.get("loot_rejection_reason") == "manual_pickup" else loot)


## Reward chips: EXP, gold, cogs and the found weapon as icons in the fixed toast slot. Rapid kills
## coalesce; the plain-text form stays in `_status` and the tooltip.
func _toast_reward(event: Dictionary, loot: String) -> void:
	var rewards_on: bool = _last_model.get("w2_reward_mode") == "approved_trial"
	var wallet: Dictionary = event.get("wallet_credit", {}) if rewards_on else {}
	var template := String(event.get("loot_template_id", ""))
	var item := {}
	var warn: StringName = &""
	if loot == "admitted" or loot == "rejected":
		# A refused item has no instance id; the card still names it.
		var item_id := String(event.get("loot_item_instance_id", ""))
		item = {"id": item_id if not item_id.is_empty() else template,
			"family": IconRegistry.family_of_template(template), "name": _loot_name(template)}
		var worn := Wearables.slot_of(StringName(template))
		if worn != &"":
			item["worn"] = true
			item["icon"] = Wearables.icon(StringName(template), Wearables.tier_of(StringName(template)), worn)
	if loot == "rejected":
		if event.has("loot_floor_id"):
			warn = ToastChips.WARN_FLOOR
			item["quality"] = String(event.get("loot_quality_id", ""))
		else:
			warn = ToastChips.WARN_FULL if _pack_refused(event) else ToastChips.WARN_NOT_STORED
	var capped := int(wallet.get("capped_gold", 0)) > 0 or int(wallet.get("capped_cogs", 0)) > 0
	_toast_chips.push_reward(Time.get_ticks_msec(), int(event.get("exp", 0)), int(event.get("exp_scale", 1)),
		item, int(wallet.get("gold", 0)), int(wallet.get("cogs", 0)), warn, capped)
	PlaytestTrace.event("toast_chips", {"text": _toast_chips.plain_text(), "revision": _toast_chips.revision()})
	_update_status(_last_model)


## A refused drop whose reason is a full Pack (the only reason the stock rules have).
func _pack_refused(event: Dictionary) -> bool:
	if event.get("loot_rejection_reason") == "manual_pickup":
		return false
	return event.get("loot_rejection_reason") == String(V101ProfileItems.CODE_FULL) \
		or _last_model.get("w2_reward_mode") != "approved_trial"


## The count of refused drops starts over once a published model shows room in the Pack.
func _note_pack_room(model: Dictionary) -> void:
	if model.is_empty():
		return
	var owner := String(model.get("selected_character_id", ""))
	if _toast_chips.lost_count() > 0 and (owner != _lost_owner
			or model.get("inventory", []).size() < Widgets.pack_capacity(model)):
		_toast_chips.note_room()
	_lost_owner = owner


## The steady note while the Pack stays full.
func _update_pack_loss(model: Dictionary) -> void:
	if _toast_strip == null:
		return
	_toast_strip.call("set_pack_loss", "" if String(model.get("app_state", "")) == "MENU" \
		else _toast_chips.pack_loss_text(), _toast_chips.lost_count() == 1 and _toast_chips.pushed_out_count() == 0)


static func _loot_name(template: String) -> String:
	return preload("res://game/presentation/ui/shared/item_names.gd").of(template)


func _scoped_presentation_event(event: Dictionary) -> bool:
	return CombatPresentationBridge.matches_published(event, _last_model)

func _on_rejected(_id: int, command: StringName, reason: StringName) -> void:
	if command == &"live_weapon_swap":
		# Immediate rejection is handled by the captured command; its settled
		# failure is handled exactly once by action_completed below.
		return
	if command == &"skill":
		return # The skill screen says why.
	if command == &"set_paused":
		match reason:
			&"pack_full":
				_set_feedback("Make room in the Pack before resuming.")
				return
			&"checkpoint_pending":
				_set_feedback("Saving the completed Farm wave.")
				return
			&"save_failed":
				_set_feedback("Could not save the Farm wave. Press Resume to retry.")
				return
	if command == &"return_to_menu" and reason == &"save_failed":
		_set_feedback(String((_dashboard_model if _simulation_active else _last_model).get("save_notice", "Could not checkpoint. Try Return to Menu again.")))
		return
	if command == &"loop_advance" and reason == &"area_not_open":
		_set_feedback(_game.last_message) # Nothing failed to save; say it as the game did.
		return
	if command in [&"pick_up_floor_loot", &"pick_up_all_floor_loot", &"salvage_pack_now"]:
		return # Their handlers word the refusal.
	if command == &"w2_weapon_active":
		_set_feedback(_weapon_active_rejection(reason))
		return
	_set_feedback(_rejection_text(command, reason))


## Loadout, Stash and salvage rejections in player words. Other commands keep their code.
func _rejection_text(command: StringName, reason: StringName) -> String:
	if command == &"create_character":
		return "All five character slots are in use." if reason == V101ProfileRuntime.CODE_ROSTER_FULL \
			else "Character was not created. Nothing changed."
	var verbs: Dictionary = {&"equip": "equip that item", &"unequip": "unequip that item",
		&"deposit": "store that item", &"withdraw": "take that item", &"stash": "move that item",
		&"discard": "discard that item", &"confirm_discard": "discard that item",
		&"request_pack_salvage": "salvage that item", &"confirm_pack_salvage": "salvage that item"}
	if not verbs.has(command):
		return "%s REJECTED  ·  %s" % [String(command).to_upper(), String(reason).replace("_", " ").to_upper()]
	match reason:
		V101ProfileItems.CODE_FULL:
			return "Shared Stash is full. Take an item out first." if command == &"deposit" \
				else "Pack is full. Free a slot first."
		V101ProfileItems.CODE_BOUNDARY:
			return InventoryScreen.LOADOUT_LOCK_MESSAGE
		V101LoadoutTransaction.CODE_SCOPE:
			return "Pack changed. Pick the item again to change gear."
		V101ProfileItems.CODE_INELIGIBLE:
			return "This character cannot use that item."
		&"item_equipped":
			return "Unequip that item before discarding it."
		&"salvage_wallet_limit":
			return "Wallet has no room for the payout. Item kept."
		&"salvage_not_saved":
			return "Salvage was not saved. Item kept; try again."
	return "Could not %s. Try again." % verbs[command]


## The skill button can lose a race with auto-cast or an attack; say it in player words.
func _weapon_active_rejection(reason: StringName) -> String:
	var family := String(_last_model.get("weapon_family", ""))
	var skill := "%s skill" % (SkillFacts.family_name(StringName(family)) if not family.is_empty() else "Weapon")
	if reason == ActionScheduler.QUEUE_FULL:
		return "%s not added: another action is already queued." % skill
	if reason == IntentRejection.ON_COOLDOWN:
		return "%s is still cooling down." % skill
	return "%s cannot be used right now." % skill


func _on_action_completed(action_id: int, command: StringName, succeeded: bool, reason: StringName) -> void:
	var pending: Dictionary = _pending_actions.get(action_id, {})
	if pending.is_empty(): return
	_pending_actions.erase(action_id)
	if command == &"live_weapon_swap":
		if succeeded and _audio != null:
			_audio.play_ui(&"confirm")
		var newer_save_notice: String = String((_dashboard_model if _simulation_active else _last_model).get("save_notice", ""))
		_set_feedback(("Weapon swapped." if newer_save_notice.is_empty() else newer_save_notice)
			if succeeded else _live_weapon_rejection(reason))
		_show_pack_feedback(succeeded)
		return
	var completion: String = ""
	if succeeded:
		var save_notice: String = String((_dashboard_model if _simulation_active else _last_model).get("save_notice", ""))
		completion = save_notice if not save_notice.is_empty() else String(pending.get("success_message", "Action completed"))
	else:
		completion = _rejection_text(command, reason)
	if not _pending_actions.is_empty():
		completion += "  ·  %d OTHER ACTION(S) PENDING" % _pending_actions.size()
	_set_feedback(completion)
	if command in [&"equip", &"unequip"]:
		_show_pack_feedback(succeeded)


## Called by the row builder, never again at click time. Only this control
## owns the detached, exact view it originally displayed.
func _capture_live_weapon_swap(item_id: String) -> Callable:
	var view := _game.live_weapon_swap_view(StringName(item_id))
	return Callable() if view.is_empty() else _request_live_weapon_swap.bind(view.duplicate())


func _request_live_weapon_swap(view: Dictionary) -> void:
	var result := _game.request_live_weapon_swap(view)
	var queued: bool = bool(result.get("accepted", false))
	if queued:
		# The existing completion consumer needs a nonempty pending receipt.
		_pending_actions[int(result.action_id)] = {"success_message": "Weapon swapped."}
		_set_feedback(InventoryScreen.LIVE_SWAP_QUEUED)
		_refresh(_current_read_model())
	else:
		_set_feedback(_live_weapon_rejection(StringName(result.get("reason", ""))))
	_show_pack_feedback(queued)


func _live_weapon_rejection(reason: StringName) -> String:
	match reason:
		&"stale_weapon_view":
			return "Pack changed. Pick the weapon again."
		&"weapon_swap_pending":
			return InventoryScreen.LIVE_SWAP_QUEUED
		&"actor_unavailable":
			return "Swap cancelled. The run ended."
		&"run_transition_busy":
			return "Swap unavailable. Try again."
		_:
			return "Weapon swap failed. Try again."


func _dispatch(action: Callable, success_message: String, show_in_pack: bool = false) -> void:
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
			var save_notice: String = String((_dashboard_model if _simulation_active else _last_model).get("save_notice", ""))
			_set_feedback(save_notice if not save_notice.is_empty() else success_message)
	if show_in_pack:
		_show_pack_feedback(bool(result.get("accepted", false)))


func _show_pack_feedback(accepted: bool) -> void:
	if _simulation_active:
		return
	if is_instance_valid(_inventory_feedback):
		_inventory_feedback.text = _feedback
		_inventory_feedback.add_theme_color_override("font_color", VoidTokens.INK if accepted else VoidTokens.DANGER)
		_inventory_feedback.show()


func _set_feedback(message: String, as_chips: bool = false) -> void:
	_feedback = message
	_feedback_chips = as_chips
	PlaytestTrace.event("feedback", {"text": message})
	_feedback_expires_msec = Time.get_ticks_msec() + 4000 if _pending_actions.is_empty() else 2147483647
	if _simulation_active:
		_dashboard_model = _game.get_simulation_dashboard_model()
		_render_dashboard()
		return
	if _status != null: _status.text = Widgets.humanize_message(_feedback)
	if not as_chips:
		_present_toast_text(_status.text if _status != null else "")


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
		shape["can_start"] = model.get("can_start")
		shape["rank_picker"] = not _rank_picker_scope.is_empty()
		shape["rank_read_only"] = model.get("w2_rank1_read_only", false)
		shape["profile_revision"] = model.get("profile_revision")
		shape["available_characters"] = model.get("available_characters")
		shape["areas"] = model.get("areas")
	if in_menu or _inventory_open:
		for key: String in ["inventory", "equipment", "stats"]:
			shape[key] = model.get(key)
	if (_inventory_open or _menu_inventory_open) and bool(model.get("v101", false)):
		shape["new_pack_item"] = _new_pack_item
	if _inventory_open and bool(model.get("v101", false)):
		for key: String in ["live_weapon_enabled", "live_weapon_pending_item", "live_weapon_epoch"]:
			shape[key] = model.get(key)
	# Wave, cycle, phase, speed and boss values are pushed into existing HUD nodes.
	shape["menu_level"] = int(model.get("level", 1)) if in_menu else 0
	shape["menu_exp"] = int(model.get("exp", 0)) if in_menu else 0
	shape["menu_inventory_open"] = _menu_inventory_open
	shape["inventory_open"] = _inventory_open
	shape["confirm_action"] = _confirm_action
	if (_menu_inventory_open or _inventory_open) and bool(model.get("v101", false)):
		shape["salvage_confirmation"] = _salvage_prompt.get("action_id", -1)
	return JSON.stringify(shape)


func _toggle_guide() -> void:
	_guide.toggle(_last_model)
	_guide_button.text = _guide.caption(_last_model)
	_update_status(_last_model)


func _show_pack_hint(selection: Dictionary) -> void:
	if not is_instance_valid(_pack_popup):
		return
	var label := _pack_popup.find_child("GuideHint", true, false) as Label
	if label != null:
		label.text = _guide.pack_hint(_last_model, selection)
		label.visible = not label.text.is_empty()


func _update_status(model: Dictionary) -> void:
	_update_pack_loss(model)
	var notice: String = String(model.get("save_notice", ""))
	var message: String = String(model.get("last_message", ""))
	var defeat_line := LoopViewModel.footer(model)
	if not defeat_line.is_empty() and message == MvpGame.RUN_FAILED_LINE:
		message = defeat_line
	if message != _expired_message:
		_expired_message = ""
	elif not message.is_empty():
		message = ""
	var alarm: bool = _startup_load_failed or _quit_retry_required or _quit_stale_profile
	_status.add_theme_color_override("font_color", VoidTokens.DANGER if alarm else VoidTokens.INK)
	if _quit_stale_profile:
		_status.text = "SAVE CHANGED · CLOSE AGAIN WITHOUT SAVING, THEN REOPEN THE GAME"
		_present_toast_text(_status.text)
		return
	# A first lost item hidden behind a save notice is named when the notice ends.
	if not notice.is_empty():
		_toast_chips.hold_loss()
	elif String(model.get("app_state", "")) != "MENU" and (_feedback.is_empty() or _feedback_chips) \
			and _toast_chips.release_loss(Time.get_ticks_msec()):
		# Renewed even over live reward feedback: the named card gets its full reading time.
		var note := _toast_chips.pack_loss_text() # Empty while the drop only waits on the floor.
		_set_feedback(note if not note.is_empty() else "Pack full", true)
	var plain := Widgets.humanize_message(notice if not notice.is_empty() else (_feedback if not _feedback.is_empty() else message))
	if plain.is_empty() and not alarm and not is_instance_valid(_pack_popup) and _rank_picker_scope.is_empty():
		plain = _guide.hint(model, not _new_pack_item.is_empty())
	var app_state := String(model.get("app_state", ""))
	if app_state == "MENU":
		_steady_text = ""
	elif app_state in ["RUNNING", "PAUSED"] and _feedback.is_empty() and notice.is_empty() and not alarm:
		# In a fight a standing message is a notice like any other: it leaves after a while.
		var now := Time.get_ticks_msec()
		if plain != _steady_text:
			_steady_text = plain
			_steady_until_msec = now + _STEADY_NOTICE_MSEC
		elif now >= _steady_until_msec:
			plain = ""
	_status.text = plain
	if _feedback_chips and not _feedback.is_empty() and notice.is_empty():
		_present_toast_chips()
	else:
		_present_toast_text(plain)
	_arbitrate_notices(0.0)


## Plain messages are one clipped line in the fixed slot; empty text hides the toast.
func _present_toast_text(plain: String) -> void:
	if _toast_strip == null:
		return
	_shown_chip_revision = -1
	_toast_strip.call("show_text", plain)


## Chips are pushed to the strip once per coalesced update; a periodic refresh never restarts the fade.
func _present_toast_chips() -> void:
	_toast_chips.resolve_qualities(_last_model.get("inventory", []))
	if _toast_strip == null or _toast_chips.revision() == _shown_chip_revision:
		return
	_shown_chip_revision = _toast_chips.revision()
	var now := Time.get_ticks_msec()
	_toast_strip.call("show_chips", _toast_chips.view(now), _toast_chips.plain_text(),
		float(ToastChips.HOLD_MSEC) / 1000.0)


func _current_read_model() -> Dictionary:
	if not _profile_ready:
		return _fallback_menu_model()
	if _simulation_active:
		return _dashboard_model
	return _read_normal_model()


func _read_normal_model() -> Dictionary:
	return _game.get_read_model()


func _fallback_menu_model() -> Dictionary:
	var model := {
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
	if _uses_v101_profile():
		model.merge({"v101": true, "selected_character_id": "", "class_id": "base",
			"can_start": false, "available_characters": []}, true)
	return model


func _on_gui_focus_changed(control: Control) -> void:
	if is_instance_valid(_away_panel):
		return
	if control is BaseButton and _audio != null:
		_audio.play_ui(&"focus")
	if is_instance_valid(_codex):
		if control != null and not _codex.is_ancestor_of(control):
			call_deferred("_restore_focus", "CloseCodex")
		return
	# Keyboard focus cannot leave the modal Pack for the screen behind its scrim.
	if is_instance_valid(_pack_popup) and _skill_screen() == null and control != null \
			and not PackPopup.allows_focus(_pack_popup, control):
		call_deferred("_focus_pack_popup")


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


func _restore_after_rebuild(control_name: String) -> void:
	if _simulation_active:
		return
	if control_name.is_empty() or not _restore_focus(control_name):
		_focus_default()


func _restore_focus(control_name: String) -> bool:
	for candidate: Node in find_children(control_name, "Control", true, false):
		var target := candidate as Control
		if _can_focus(target):
			target.grab_focus()
			return true
	return false


func _can_focus(target: Control) -> bool:
	if is_instance_valid(_away_panel):
		return _away_panel.is_ancestor_of(target)
	if (not target.is_visible_in_tree() or target.focus_mode == Control.FOCUS_NONE
			or (target is BaseButton and (target as BaseButton).disabled)):
		return false
	if is_instance_valid(_codex):
		return _codex.is_ancestor_of(target)
	if is_instance_valid(_pack_popup) and not PackPopup.allows_focus(_pack_popup, target):
		return false
	if _audio_panel != null and _audio_panel.is_open() and not _audio_panel.is_ancestor_of(target):
		return false
	# Children of a retiring layout still exist until the frame ends.
	var ancestor: Node = target
	while ancestor != null and ancestor != self:
		if ancestor.is_queued_for_deletion():
			return false
		ancestor = ancestor.get_parent()
	return true


## Preserve a valid focus owner before choosing a visible action on the new screen.
func _focus_default() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var current := viewport.gui_get_focus_owner()
	if _simulation_active:
		if not is_instance_valid(_dashboard):
			return
		if current == null or not _dashboard.is_ancestor_of(current):
			if not _restore_focus("SimulationReturnNormal"):
				_restore_focus("SimulationCycleSpeed")
		return
	if current != null and _can_focus(current):
		return
	if is_instance_valid(_pack_popup):
		if not _salvage_prompt.is_empty() and _restore_focus("CancelPackSalvage"):
			return
		_focus_pack_popup()
		return
	var mode := String(_last_model.get("app_state", ""))
	var preferred: Array[String] = []
	if mode == "MENU":
		if not _salvage_prompt.is_empty():
			preferred.append("CancelPackSalvage")
		if _menu_inventory_open:
			preferred.append("MenuInventory")
		preferred.append_array(["CloseFirstAdvancement", "StartRun", "MenuInventory"])
	elif mode == "FAILED":
		preferred.append_array(["RetryWave", "ReturnToMenu", "LeaveRun"])
	else:
		preferred.append_array(["CycleSpeed", "ReturnToMenu", "StopRun"])
	for control_name: String in preferred:
		if _restore_focus(control_name):
			return
	for candidate: Node in _content.find_children("*", "Button", true, false):
		var button := candidate as Button
		if _can_focus(button):
			button.grab_focus()
			return
	if _quit_button != null and _can_focus(_quit_button):
		_quit_button.grab_focus()


func _skill_screen() -> Control:
	if not is_instance_valid(_skill_layer) or not _skill_layer.is_inside_tree():
		return null
	return SkillBuildScreen.screen_of(_skill_layer)


func _open_skill_build(opener: Control) -> void:
	if _simulation_active:
		return
	var model := _current_read_model()
	var build: Dictionary = model.get("skill_build", {})
	if (build.is_empty() or String(model.get("app_state", "")) != "MENU" or _menu_inventory_open
			or _skill_screen() != null):
		return
	_skill_scope = {"character_id": String(model["selected_character_id"]),
		"profile_revision": int(model["profile_revision"])}
	_skill_layer = SkillBuildScreen.open(opener, build, _widgets)
	var screen := SkillBuildScreen.screen_of(_skill_layer)
	screen.skill_command.connect(_on_skill_command.bind(screen))
	screen.loadout_apply.connect(_on_skill_loadout_apply.bind(StringName(_skill_scope["character_id"]), screen))
	screen.navigation_requested.connect(_navigate_from_skills.bind(screen))
	# By name: a command rebuilds the menu, so the opener is usually gone by now.
	screen.closed.connect(func() -> void: call_deferred("_restore_focus", "OpenSkillTree"))


func _open_pack_skills() -> void:
	if not _menu_inventory_open or _last_model.get("app_state") != "MENU":
		return
	_toggle_menu_inventory()
	var opener := _content.find_child("OpenSkillTree", true, false) as Button
	if opener != null and not opener.disabled:
		opener.pressed.emit() # Same Base preview or Rank I build as the menu button.


func _navigate_from_skills(target: StringName, screen: Control) -> void:
	if _skill_screen() != screen or target not in [&"pack", &"stash"]:
		return
	screen.call("close")
	_toggle_menu_inventory()
	PackPopup.select_tab.call_deferred(_pack_popup, target)


## Every new model reaches the overlay; it closes when the menu, the character or the build is gone.
func _sync_skill_screen(model: Dictionary) -> void:
	var screen := _skill_screen()
	if screen == null:
		return
	var build: Dictionary = model.get("skill_build", {})
	if (build.is_empty() or String(model.get("app_state", "")) != "MENU"
			or String(model.get("selected_character_id", "")) != _skill_scope["character_id"]):
		screen.call("close")
		return
	_skill_scope["profile_revision"] = int(model["profile_revision"])
	screen.call("show_build", build)


func _on_skill_command(operation: StringName, skill_id: StringName, slot: int, screen: Control) -> void:
	_show_skill_result(_game.skill_command(operation, skill_id, slot, _skill_scope), screen)


func _on_skill_loadout_apply(ordered_slots: Array, expected_revision: int, character: StringName,
		screen: Control) -> void:
	if _skill_screen() != screen:
		return
	var result := _game.apply_skill_loadout(ordered_slots,
		{"character_id": character, "profile_revision": expected_revision})
	if _skill_screen() == screen:
		screen.call("finish_loadout_apply", bool(result.get("accepted", false)))
	_show_skill_result(result, screen)


func _show_skill_result(result: Dictionary, screen: Control) -> void:
	var accepted := bool(result.get("accepted", false))
	if accepted:
		if _audio != null: _audio.play_ui(&"confirm")
		_set_feedback("Skills updated")
	_refresh(_current_read_model()) # Also on a refusal: the screen must show what is stored now.
	if not accepted and _skill_screen() == screen:
		screen.call("show_notice", _skill_rejection(StringName(result.get("reason", ""))))


## A refusal carries only its code; `last_message` still holds the previous command's line.
func _skill_rejection(reason: StringName) -> String:
	match reason:
		SkillLoadoutTransaction.NOT_AVAILABLE:
			return "That skill is not available yet. Nothing changed."
		SkillLoadoutTransaction.NOTHING_LEARNED:
			return "Nothing to refund. Nothing changed."
		SkillLoadoutTransaction.NOT_ENOUGH_GOLD:
			return "Not enough gold for a refund. Nothing changed."
		V101LoadoutTransaction.CODE_SCOPE, &"run_transition_busy", &"confirmation_pending":
			return "Could not change skills right now. Nothing changed; try again."
	return "Could not save the skill change. Nothing changed."


## Screen builders have no facade reference. Only this composition root wires named commands.
func _screen_actions() -> Dictionary:
	if not _profile_ready:
		var ignore_choice := func(_id: StringName): pass
		var ignore_action := func(): pass
		return {"select_character": ignore_choice, "select_area": ignore_choice,
			"start": ignore_action, "toggle_menu_inventory": ignore_action}
	var revision: int = int(_last_model.get("profile_revision", -1))
	var character := StringName(_last_model.get("selected_character_id", ""))
	var live := _game.capture_live_wearables() if _inventory_open and revision >= 0 else Callable()
	var choose: Callable = _game.select_character
	var create := Callable()
	if revision >= 0:
		choose = func(id: StringName): _game.select_character_id(id, revision)
		create = func(): _dispatch(func(): return _game.create_character(revision), "Character created")
	return {
		"select_character": choose,
		"create_character": create,
		"select_area": _game.select_area,
		"start": func(): _dispatch(func(): return _game.start_run(revision), ""), # The fight shows it (D119).
		"start_rift": func(floor_id: int): _dispatch(func(): return _game.start_rift(floor_id, revision), "Void Rift started"),
		"claim_rift": func(): _dispatch(func(): return _game.claim_rift(revision), "Rift Silver collected"),
		"challenge_boss": func(area: StringName): _challenge_boss(area, character, revision),
		"toggle_menu_inventory": _toggle_menu_inventory,
		"open_bounties": func(opener: Control): MenuScreen.BountyScreen.open(opener, _game, _widgets),
		"open_skill_build": _open_skill_build,
		"open_tactics": func() -> void:
			if _simulation_active:
				return
			var screen := MenuScreen.TacticsScreen.new()
			_content.add_child(screen)
			screen.setup(_read_normal_model(), _widgets, func(draft: Dictionary) -> bool:
				return _game.apply_tactics(character, revision, draft)),
		"pause": func(paused: bool): _dispatch(func(): return _game.set_paused(paused), "Paused" if paused else "Resumed"),
		"speed": func(scale: int): _dispatch(func(): return _game.set_time_scale(scale), "Speed set to ×%d" % scale),
		"simulate": _enter_simulation if _product_composed_runtime else Callable(),
		"retry": func(): _dispatch(_game.retry, "Retrying wave"),
		"return_to_menu": func(): _dispatch(_game.return_to_menu, "Returned to menu. Progress saved automatically."),
		"leave": func(): _dispatch(_game.leave_run, "Returned to menu · progress saved"),
		"stop": func(): _dispatch(_game.stop_run, "Returned to menu · progress saved"),
		"equip": func(item_id: String):
			var action := live.bind(&"equip", StringName(item_id)) if live.is_valid() else _game.equip.bind(item_id, revision)
			_dispatch(action, "Equipment updated", true),
		"capture_live_weapon_swap": _capture_live_weapon_swap,
		"unequip": func(slot: StringName):
			var action := live.bind(&"unequip", slot) if live.is_valid() else _game.unequip.bind(slot, revision)
			_dispatch(action, "Equipment updated", true),
		"transfer_stash": func(id: String, deposit: bool): _dispatch(
			func(): return _game.transfer_stash(StringName(id), deposit, revision),
			"Moved to Shared Stash" if deposit else "Moved to Pack", true),
		"discard": _begin_discard,
		"confirm_discard": _confirm_discard_command,
		"cancel_discard": _cancel_discard_command,
	}


## A retained button from an earlier menu must not challenge a different selection.
## The actual rematch still goes through the revision-bound, cleared-area lifecycle API.
func _challenge_boss(area: StringName, character: StringName, revision: int) -> void:
	if not _profile_ready:
		return
	var current := _current_read_model()
	if (current.get("app_state") != "MENU" or StringName(current.get("area_id", "")) != area
			or StringName(current.get("selected_character_id", "")) != character
			or int(current.get("profile_revision", -1)) != revision
			or _menu_inventory_open or not _rank_picker_scope.is_empty()):
		_set_feedback("Selection changed. Select the area again.")
		return
	_dispatch(func(): return _game.start_boss_rematch(revision), "Boss challenge started")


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


func _open_codex(template := "") -> void:
	if _simulation_active:
		return
	if is_instance_valid(_codex) or not _rank_picker_scope.is_empty() or not _salvage_prompt.is_empty():
		return
	var model := _current_read_model()
	if model.get("app_state") != "MENU" or not model.has("codex"):
		return
	var character := StringName(model.selected_character_id)
	var scope := {"revision": model.profile_revision}
	var submit := func(operation: StringName, value: String) -> Dictionary:
		if not _game.codex_command(operation, value, character, scope.revision):
			return {}
		var fresh := _current_read_model()
		scope.revision = fresh.profile_revision
		_refresh(fresh)
		return fresh.get("codex", {})
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_codex = Codex.new()
	_codex.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	add_child(_codex)
	_codex.dismissed.connect(func() -> void:
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_codex = null
		call_deferred("_restore_focus", "OpenCodex" if template.is_empty() else "GearSource"))
	_codex.setup(model.codex, _widgets, submit, template)


func _show_menu(model: Dictionary) -> void:
	var rank_panel: V101RankProgressionMenu
	var rank_scope: Dictionary = model.get("w2_rank1_scope", {})
	var rank_read_only := bool(model.get("w2_rank1_read_only", false))
	var picker := RankMenu.matches_scope(_rank_picker_scope, rank_scope) and not rank_read_only
	var actions := _screen_actions()
	if _profile_ready and not picker and model.has("codex"):
		actions["open_codex"] = _open_codex
	if _profile_ready and model.has("attribute_allocations"):
		var character := StringName(model["selected_character_id"])
		var revision := int(model["profile_revision"])
		var step := _attribute_step
		var placed := mini(step, int(model.get("unspent_attribute_points", 0)))
		actions["allocate_attribute"] = func(attribute: StringName):
			_dispatch(func(): return _game.allocate_base_attribute(attribute, character, revision, step),
				MvpGame.attribute_message(placed))
		actions["attribute_step"] = step
		actions["select_attribute_step"] = _select_attribute_step
	if picker:
		# The picker is modal for menu commands: nothing behind it may start a run or open Pack.
		var ignore := func() -> void: pass
		actions["start"] = ignore
		actions["toggle_menu_inventory"] = ignore
	if _menu_inventory_open and not rank_read_only:
		_inventory_panel = _build_inventory_panel(model)
	elif rank_read_only or picker:
		# Read once for visible Rank UI only, absent from the live/read-model hot path.
		var status := _game.first_advancement_status(rank_scope) if _game != null else {}
		if (rank_read_only and status.get("verified_primary") == true
				and status.get("reason") == &"already_specialized"
				and RankMenu.matches_scope(rank_scope, status)):
			# Navigation only through the existing revision-bound Base selector.
			# A recovery-only Rank display offers no write/navigation action.
			actions["select_ready_base_from_rank"] = actions["select_character"]
		rank_panel = RankMenu.create(rank_scope, status, _rank_choice, picker, _pick_rank,
			_request_rank_confirmation)
		if picker:
			var back := _widgets._button("Back to Base", _close_rank_picker)
			back.name = "CloseFirstAdvancement"
			rank_panel.add_child(back)
	_menu_inventory_button = MenuScreen.build(_content, _with_area_progress(model), _profile_ready,
		_menu_inventory_open and not rank_read_only and _pack_popup == null, _widgets, actions,
		_inventory_panel, rank_panel)
	if _menu_inventory_button == null:
		return  # Rank I/recovery has no Start or Pack control.
	var actions_column := _menu_inventory_button.get_parent()
	var goal_slot := actions_column.get_node_or_null("NextGoalSlot")
	if goal_slot != null:
		_menu_goal = NextGoalBanner.new()
		goal_slot.add_child(_menu_goal)
	if model.has("can_start"):
		var start := actions_column.get_node_or_null("StartRun") as Button
		if start != null:
			Widgets.set_disabled(start, not _profile_ready or not bool(model["can_start"]))
	if picker:
		# Recursive: the Bounty Board entry sits one level down, in its menu slot.
		for child in actions_column.find_children("*", "Button", true, false):
			Widgets.set_disabled(child as Button, true)
	if _profile_ready and not picker and not rank_scope.is_empty():
		# Built even when rebuilt behind an open Pack: closing may keep this menu.
		var button := _widgets._button("CHOOSE RANK I CLASS", _open_rank_picker)
		button.name = "OpenFirstAdvancement"
		MenuScreen.style_rank_button(button, _widgets, model)
		button.visible = not _menu_inventory_open
		actions_column.add_child(button)
	var rank_up: Dictionary = model.get("rank_up", {})
	if _profile_ready and not rank_up.is_empty():
		var promote := MenuScreen.add_rank_up(actions_column, _widgets, rank_up, _open_rank_up)
		promote.visible = not _menu_inventory_open


func _select_attribute_step(step: int) -> void:
	_attribute_step = step
	_refresh(_current_read_model(), true)
	call_deferred("_restore_focus", "AttributeStep_%d" % step)


## Rank II and III (V101-D95). The checklist opens even when something is missing; a quote is
## requested only when the promotion is allowed.
func _open_rank_up() -> void:
	if not _profile_ready or _menu_inventory_open or is_instance_valid(_rank_confirmation):
		return
	var status: Dictionary = _current_read_model().get("rank_up", {})
	var opener := _content.find_child("OpenRankUp", true, false) as Button
	if status.is_empty() or opener == null:
		return
	var rect := opener.get_global_rect()
	var token := 0
	if status.get("ready", false):
		var requested := _game.request_rank_up(StringName(status["character_id"]),
			int(status["profile_revision"]))
		if not requested.get("accepted", false):
			_set_feedback(_rank_up_refusal(requested["reason"]))
			_refresh(_current_read_model(), true)
			return
		token = requested["action_id"]
	_rank_offer_id = token
	_rank_picker_scope = (status["scope"] as Dictionary).duplicate()
	_rank_confirmation = RankConfirmation.create_rank_up(status, rect,
		_finish_rank_up.bind(token, true), _finish_rank_up.bind(token, false))
	add_child(_rank_confirmation)


func _finish_rank_up(token: int, confirm: bool) -> void:
	if not is_instance_valid(_rank_confirmation) or token != _rank_offer_id:
		return
	var status: Dictionary = _current_read_model().get("rank_up", {})
	var verified := RankMenu.matches_scope(_rank_picker_scope, status.get("scope", {}))
	_reset_rank_picker(not confirm or not verified)
	if confirm and verified and token > 0:
		var result := _game.confirm_rank_up(token)
		if result.get("accepted", false):
			_set_feedback("Promoted to %s. %d points refunded. Place them before you start." % [
				RankMenu.rank_label(StringName(status["target_rank"])), int(status["refunded_points"])])
		else:
			_set_feedback(_rank_up_refusal(result["reason"]))
	elif confirm: # The character changed while the question was open.
		_set_feedback(_rank_up_refusal(&"rank_up_stale"))
	_refresh(_current_read_model())
	call_deferred("_restore_focus", "OpenRankUp")


## A refused promotion is not a failed write: only an unknown code is reported as a save problem.
static func _rank_up_refusal(reason: StringName) -> String:
	if reason == V101FirstAdvancement.CODE_GATE:
		return "Cannot promote yet. Check the requirements."
	if reason in [&"rank_up_stale", &"rank1_unavailable", &"menu_confirmation_pending",
			ProfileSaveStore.CODE_V101_PRIOR_PRIMARY, V101FirstAdvancement.CODE_SCOPE,
			V101ProfileItems.CODE_BOUNDARY, V101LoadoutTransaction.CODE_SCOPE]:
		return "Promotion not applied: this request is out of date. Nothing changed."
	return "Could not save. Nothing changed."


## The world cards' next wave and boss clears come from the committed profile rows (detached
## copy, menu builds only). Display only: a row that already carries a value keeps it.
func _with_area_progress(model: Dictionary) -> Dictionary:
	if not _profile_ready or v101_profile_runtime == null or not bool(model.get("v101", false)):
		return model
	var stored: Dictionary = v101_profile_runtime.loop_world().get("areas", {})
	if stored.is_empty():
		return model
	var shown := model.duplicate(true)
	for row: Dictionary in shown.get("areas", []):
		var progress: Dictionary = stored.get(String(row.get("area_id", "")), {})
		for key: String in ["next_wave", "boss_clears"]:
			if progress.has(key) and not row.has(key):
				row[key] = int(progress[key])
	return shown


func _open_rank_picker() -> void:
	if not _profile_ready or _menu_inventory_open or is_instance_valid(_rank_confirmation):
		return
	var current := _current_read_model()
	var scope: Dictionary = current.get("w2_rank1_scope", {})
	if scope.is_empty() or bool(current.get("w2_rank1_read_only", false)):
		return
	_rank_picker_scope = scope.duplicate()
	_rank_choice = &""
	_refresh(current)
	call_deferred("_restore_focus", "FirstAdvancement_warrior")


func _pick_rank(profession: StringName) -> void:
	_rank_choice = profession


func _request_rank_confirmation(profession: StringName, opener: Rect2, scope: Dictionary) -> void:
	if not _profile_ready or _menu_inventory_open or is_instance_valid(_rank_confirmation):
		return
	var current := _current_read_model()
	if not RankMenu.matches_scope(scope, current.get("w2_rank1_scope", {})) \
			or not RankMenu.matches_scope(scope, _rank_picker_scope):
		_close_rank_picker()
		return
	var requested := _game.request_first_advancement(StringName(scope["character_id"]), profession,
		int(scope["profile_revision"]))
	if not requested.get("accepted", false):
		_set_feedback("Cannot confirm the class yet. Check the requirements.")
		_refresh(_current_read_model(), true)
		return
	var quote: Dictionary = requested["quote"]
	var token: int = requested["action_id"]
	_rank_offer_id = token
	_rank_confirmation = RankConfirmation.create(profession, int(quote["refunded_points"]), opener,
		_finish_rank_confirmation.bind(token, true), _finish_rank_confirmation.bind(token, false))
	add_child(_rank_confirmation)


func _finish_rank_confirmation(token: int, confirm: bool) -> void:
	if token <= 0 or token != _rank_offer_id:
		return
	var current := _current_read_model()
	var verified_scope := RankMenu.matches_scope(_rank_picker_scope, current.get("w2_rank1_scope", {}))
	_reset_rank_picker(not confirm or not verified_scope)
	if confirm and verified_scope:
		var result := _game.confirm_first_advancement(token)
		if result.get("accepted", false):
			var unlocked := ""
			for row: Dictionary in _current_read_model().get("areas", []):
				if row.get("area_id") == "area_04" and row.get("selectable", false):
					unlocked = "%s unlocked. " % row["display_name"]
					break
			_set_feedback("Rank I class chosen. %sSee %s." % [unlocked, MenuScreen.SKILL_BUILD_LABEL])
		else:
			_set_feedback("Could not save. No class was chosen.")
	else:
		call_deferred("_restore_focus", "OpenFirstAdvancement")
	_refresh(_current_read_model())


func _close_rank_picker() -> void:
	_reset_rank_picker()
	_refresh(_current_read_model())
	call_deferred("_restore_focus", "OpenFirstAdvancement")


func _reset_rank_picker(cancel_offer: bool = true) -> void:
	if cancel_offer and _rank_offer_id > 0 and _game != null:
		_game.cancel_first_advancement(_rank_offer_id)
	_rank_offer_id = -1
	_rank_picker_scope = {}
	_rank_choice = &""
	if is_instance_valid(_rank_confirmation):
		_rank_confirmation.hide()
		_rank_confirmation.queue_free()
	_rank_confirmation = null


func _show_combat(model: Dictionary, carried: Dictionary = {}) -> void:
	_hud_controls = CombatHud.build_status(_top_hud, model, _profile_ready, _inventory_open, _widgets, _toggle_inventory, _render_fps_text, carried,
		func() -> void: _loop_panel.go_pressed.emit(_last_model.get("loop", {}).get("scope", {}).duplicate()))
	var fps_label: Label = _hud_controls.get("render_fps")
	if fps_label != null:
		fps_label.visible = _debug_labels() or (_display_prefs != null and _display_prefs.show_fps)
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
	# The footer is the toast slot, the skill bar and the utility row (V101-D119).
	var skills: bool = bool(model.get("w2_playtest", false)) and model.get("app_state") == "RUNNING"
	if skills:
		# Class slots and the equipped weapon's skill in one bar, the class resource above them.
		_skill_cooldown = SkillCooldownModel.new()
		_skill_controls = SkillCluster.build(_footer, StringName(model.get("weapon_family", "")), _request_w2_active)
		var strip := CombatHud.RankSkillStrip.new() # Hidden without a class resource pool.
		SkillCluster.dock_strip(_skill_controls, strip)
		_hud_controls["class_skill_strip"] = strip
		_hud_controls["w2_active_button"] = _skill_controls["active"]
		_hud_controls["skill_cluster"] = _skill_controls
	CombatHud.build_controls(_footer, model, _widgets, _screen_actions(), _hud_controls)
	if skills:
		_update_w2_active(model)
		_update_class_skills(model)


func _request_w2_active() -> void:
	if _simulation_active:
		return
	if _game == null or not _profile_ready:
		return
	var view: Dictionary = _last_model.get("w2_panel_scope", {})
	var result := _game.request_playtest_weapon_active(view)
	PlaytestTrace.event("weapon_active_request", {"accepted": bool(result.get("accepted", false)), "reason": String(result.get("reason", "")), "button_state": _trace_skill_state})
	if bool(result.get("accepted", false)):
		_set_feedback(_SKILL_QUEUED)
		_skill_queued = true
		_update_w2_active(_read_normal_model())


## Drives the icon skill button from the authoritative status. A real cooldown draws the sweep; busy
## (remaining 0 while another action runs) is only a soft dim, so the button never flickers.
func _update_w2_active(model: Dictionary) -> void:
	var button: Button = _hud_controls.get("w2_active_button")
	if button == null or _skill_cooldown == null:
		return
	var family := StringName(model.get("weapon_family", ""))
	var status: Dictionary = model.get("w2_weapon_active", {})
	# The level the running action was bound at (V101-D103); kept while paused hides the status.
	var mastery := int(status.get("mastery_level",
		_skill_controls.get("mastery_level", 0) if _skill_controls.get("family") == family else 0))
	if _skill_controls.get("family") != family or _skill_controls.get("mastery_level") != mastery:
		SkillCluster.set_family(_skill_controls, family, mastery)
	var ticks := int(status.get("remaining_ticks", 0))
	if _skill_queued and not status.is_empty() and not bool(status.get("queued", false)):
		# No longer pending: a running cooldown means it started, otherwise it was dropped.
		_skill_queued = false
		if ticks == 0:
			_set_feedback("Skill not cast")
		elif _feedback == _SKILL_QUEUED:
			_set_feedback("")
	var ready: bool = bool(status.get("ready", false))
	if ready != _trace_skill_ready:
		_trace_skill_ready = ready
		PlaytestTrace.event("weapon_active_ready", {"ready": ready, "remaining_ticks": ticks, "family": String(status.get("family", "")), "action": String(status.get("action_id", ""))})
	var authored: int = int(status.get("cooldown_ticks",
		SkillFacts.for_family(family, mastery)["active"]["cooldown_ticks"]))
	var view := _skill_cooldown.observe(status, family, authored)
	var running: bool = not bool(model.get("paused", false)) and not bool(model.get("presentation_paused", false))
	var rate: float = float(SkillCooldownModel.TICKS_PER_SECOND * maxi(1, int(model.get("time_scale", 1)))) if running else 0.0
	var seconds_text := String(view.get("seconds_text", ""))
	var tip_key := "%s|%d|%s|%s" % [family, mastery, str(view["state"]), seconds_text]
	if tip_key != _skill_tip_key:
		_skill_tip_key = tip_key
		_skill_tip_text = SkillCluster.active_tooltip(family, view, mastery)
	button.call("apply_view", view, _skill_tip_text, rate)
	button.call("set_shortcut_blocked", _inventory_open or _menu_inventory_open)
	var state_name := SkillCooldownModel.state_name(view["state"])
	if state_name != _trace_skill_state:
		PlaytestTrace.event("skill_button", {"from": _trace_skill_state, "to": state_name, "remaining_ticks": int(view["remaining_ticks"]), "total_ticks": int(view["total_ticks"]), "family": String(family)})
		_trace_skill_state = state_name


func _build_inventory_panel(model: Dictionary) -> VBoxContainer:
	var inventory_model := model
	var state := String(model.get("app_state", ""))
	# Salvage works from the menu and during a run; equipping and the Stash keep their own locks.
	var can_salvage := _profile_ready and v101_profile_runtime != null and state in ["MENU", "RUNNING", "PAUSED"]
	if can_salvage:
		inventory_model = model.duplicate()
		inventory_model["salvage_confirmation"] = _salvage_prompt
		if state == "MENU":
			inventory_model["stash"] = v101_profile_runtime.stash_projection()
	var actions := _screen_actions()
	if can_salvage:
		if state == "MENU":
			actions["commit_gear"] = _commit_gear
			actions["open_pack_skills"] = _open_pack_skills
			if model.has("codex"):
				actions["open_codex"] = _open_codex
		if state != "MENU" and v101_profile_runtime.filter_enabled():
			var hero := v101_profile_runtime.selected_id()
			actions["stop_filter"] = func() -> bool:
				return _game.codex_command(&"filter", "off", hero, v101_profile_runtime.revision())
		actions["request_pack_salvage"] = _request_pack_salvage
		actions["confirm_pack_salvage"] = _confirm_pack_salvage
		actions["cancel_pack_salvage"] = _cancel_pack_salvage
	var character := StringName(model.get("selected_character_id", ""))
	if _profile_ready and v101_profile_runtime != null and not character.is_empty():
		actions["inspect_item"] = _inspect_inventory_item.bind(character)
		# Roll rows for the Pack's upgrade cue; read at build time, never per frame.
		var in_menu := String(model.get("app_state", "")) == "MENU"
		actions["compare_rows"] = func(ids: Array) -> Dictionary:
			return v101_profile_runtime.inspection_rows(ids, character, in_menu)
	var typed := bool(model.get("v101", false))
	var result: Dictionary
	if typed:
		actions["pack_selection_changed"] = _show_pack_hint
		actions["close_pack"] = _toggle_menu_inventory if String(model.get("app_state", "")) == "MENU" \
			else _toggle_inventory
		result = PackPopup.build(inventory_model, _profile_ready, _widgets, actions, _new_pack_item)
		_pack_popup = result["root"]
	else:
		result = InventoryScreen.build(inventory_model, _profile_ready, _confirm_action,
			_widgets, actions, _new_pack_item)
	_inventory_scroll = result["scroll"]
	_inventory_feedback = result["loadout_feedback"]
	_inventory_inspection = result.get("inspect", Callable())
	if _inventory_inspection.is_valid() and not _inspected_item.is_empty():
		_inspect_inventory_item(_inspected_item, character)
	# A typed Pack is mounted by _build_presentation as a modal, not into the layout.
	return null if typed else result["panel"]


func _inspect_inventory_item(id: String, character: StringName) -> void:
	if not _inventory_inspection.is_valid() or v101_profile_runtime == null:
		return
	var in_menu := String(_last_model.get("app_state", "")) == "MENU"
	if (in_menu and not _menu_inventory_open) or (not in_menu and not _inventory_open):
		return
	var changed_selection := not _salvage_prompt.is_empty() and String(_salvage_prompt["item_id"]) != id
	if changed_selection:
		_clear_pack_salvage()
	var detail := v101_profile_runtime.inspect_item(StringName(id), character, in_menu)
	_inspected_item = id if not detail.is_empty() else ""
	if not detail.is_empty():
		detail["gear_quote"] = _game.gear_quote(StringName(id))
		detail["salvage_quote"] = _game.quote_pack_salvage(StringName(id), character,
			int(_last_model.get("profile_revision", -1)))
	_inventory_inspection.call(detail)
	if changed_selection:
		_refresh(_current_read_model())


func _commit_gear(quote: Dictionary, operation: StringName) -> void:
	if not _menu_inventory_open or _inspected_item != String(quote["id"]) or not _salvage_prompt.is_empty():
		return
	var accepted := _game.commit_gear(quote, operation)
	_refresh(_current_read_model(), true)
	if accepted:
		_set_feedback("Enhanced to +%d" % (int(quote["level"]) + 1) if operation == &"enhance"
			else ("Item unlocked" if quote["locked"] else "Item locked"))
	else:
		_set_feedback("Gear unchanged. Review the item and try again.")
	_show_pack_feedback(accepted)
	call_deferred("_restore_focus", "OpenEnhance" if operation == &"enhance" else "ToggleGearLock")


func _request_pack_salvage(quote: Dictionary, opener_rect: Rect2) -> void:
	if (quote.is_empty() or not (_menu_inventory_open or _inventory_open) or not _salvage_prompt.is_empty()
			or _inspected_item != String(quote.get("item_id", ""))):
		return
	if not quote.get("needs_confirmation", true):
		_salvage_at_once(quote)
		return
	var result := _game.request_pack_salvage(quote["item_id"], quote["character_id"], quote["revision"])
	if not result.get("accepted", false):
		_set_feedback("Could not open salvage. Pick the item again.")
		_show_pack_feedback(false)
		return
	_salvage_prompt = result["quote"]
	# The scope the offer was made in: a run moves the revision with every kill, the menu does not.
	_salvage_prompt["in_run"] = String(_last_model.get("app_state", "")) in ["RUNNING", "PAUSED"]
	_salvage_prompt["attempt_id"] = int(_last_model.get("attempt_id", -1))
	_salvage_opener_rect = opener_rect
	_salvage_swallow_pointer = false
	_refresh(_current_read_model())
	# A rebuild can restore last focus first; Cancel must get the final default.
	call_deferred("_restore_focus", "CancelPackSalvage")


## Bronze goes on one click.
func _salvage_at_once(quote: Dictionary) -> void:
	var result := _game.salvage_pack_now(quote["item_id"], quote["character_id"], quote["revision"])
	_refresh(_current_read_model())
	_report_salvage(quote, bool(result.get("accepted", false)), StringName(result.get("reason", "")))


func _salvage_prompt_holds(model: Dictionary) -> bool:
	var state := String(model.get("app_state", ""))
	var in_run := state in ["RUNNING", "PAUSED"]
	if (not in_run and state != "MENU") or in_run != bool(_salvage_prompt["in_run"]):
		return false
	if String(_salvage_prompt["character_id"]) != String(model.get("selected_character_id", "")):
		return false
	var same_scope := (int(_salvage_prompt["attempt_id"]) == int(model.get("attempt_id", -1)) if in_run
		else int(_salvage_prompt["revision"]) == int(model.get("profile_revision", -1)))
	return same_scope and _pack_has_item(model, String(_salvage_prompt["item_id"]))


func _clear_pack_salvage() -> void:
	if not _salvage_prompt.is_empty():
		_game.cancel_pack_salvage(int(_salvage_prompt["action_id"]))
		_reset_pack_salvage_prompt()


func _reset_pack_salvage_prompt() -> void:
	_salvage_prompt = {}
	_salvage_opener_rect = Rect2()
	_salvage_swallow_pointer = false


func _cancel_pack_salvage(token: int) -> void:
	if token != int(_salvage_prompt.get("action_id", -1)):
		return
	_clear_pack_salvage()
	_refresh(_current_read_model())
	call_deferred("_restore_focus", "OpenPackSalvage")


func _confirm_pack_salvage(token: int) -> void:
	if not (_menu_inventory_open or _inventory_open) or token != int(_salvage_prompt.get("action_id", -1)):
		return
	var quote := _salvage_prompt
	_reset_pack_salvage_prompt()
	var result := _game.confirm_pack_salvage(token)
	var accepted := bool(result.get("accepted", false))
	if not accepted:
		_game.cancel_pack_salvage(token)
	_refresh(_current_read_model())
	_report_salvage(quote, accepted, StringName(result.get("reason", "")))


func _focus_after_pack_salvage() -> void:
	if is_instance_valid(_pack_popup):
		PackPopup.focus_after_salvage(_pack_popup)


func _report_salvage(quote: Dictionary, accepted: bool, reason: StringName) -> void:
	if accepted:
		call_deferred("_focus_after_pack_salvage")
		if _audio != null:
			_audio.play_ui(&"confirm")
		_set_feedback("Salvaged: +%d Gold, +%d Cogs." % [quote["gold"], quote["cogs"]])
	elif reason == V101ProfileRuntime.CODE_LAST_PLAYABLE_WEAPON:
		_set_feedback("Keep a weapon that a Base character can equip.")
	elif reason == &"salvage_wallet_limit":
		_set_feedback("Wallet has no room for the payout. Item kept.")
	elif reason == &"salvage_stale":
		_set_feedback("Pack changed. Item kept; select it again.")
	elif reason == &"weapon_swap_pending":
		_set_feedback("That weapon is waiting to swap in. Item kept.")
	else:
		_set_feedback("Salvage was not saved. Item kept; try again.")
	_show_pack_feedback(accepted)


func _update_dynamic_hud(model: Dictionary) -> void:
	var reduced: bool = UiMotion.reduced
	if _low_hp != null:
		_low_hp.set_state(CombatHud.low_hp(model), reduced,
			String(model.get("app_state", "")) == "PAUSED" or bool(model.get("presentation_paused", false)))
	_hud_controls["reduced_effects"] = reduced
	var boss: Dictionary = model.get("boss", {})
	_hud_controls["boss_warning"] = _arena_view.telegraph_layer().boss_warning_label(
		StringName(boss.get("definition_id", ""))) if _arena_view != null and boss.get("present", false) else ""
	CombatHud.update(model, _hud_controls, _menu_inventory_button, _inventory_open, _menu_inventory_open)
	_update_w2_active(model)
	_update_class_skills(model)


## The model's class rows are MvpGame.class_skill_status(); no second read at HUD cadence.
func _update_class_skills(model: Dictionary) -> void:
	var strip: CombatHud.RankSkillStrip = _hud_controls.get("class_skill_strip")
	if strip != null:
		strip.show_ranked(model.get("class_resource", {}), model.get("class_slots", []),
			RankRules.class_slots(StringName(model.get("rank_id", ""))))
