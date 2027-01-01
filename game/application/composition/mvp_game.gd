class_name MvpGame
extends RefCounted
## Application facade for the MVP. Presentation reads dictionaries/signals and issues commands;
## it never mutates a domain object directly.

signal state_changed(read_model: Dictionary)
signal simulation_dashboard_changed(read_model: Dictionary)
signal event_published(event: Dictionary)
signal action_rejected(action_id: int, command: StringName, reason: StringName)
signal action_completed(action_id: int, command: StringName, accepted: bool, reason: StringName)
signal simulation_advanced(snapshot: SimulationSnapshot)
signal combat_action_requested(actor_ref: ActorRef)
## Ordered resolved events for presentation. Primitive copies; formula damage is not applied HP.
signal combat_events_resolved(events: Array[Dictionary])
signal run_progressed(tick: int, wave: int, cycle: int, phase: StringName, intermission_left: int)

enum AppState { MENU, RUNNING, PAUSED, FAILED }

const CLASS_IDS: Array[StringName] = V1Roster.CLASS_IDS
const _SalvagePayouts := preload("res://game/domain/inventory/storage/v101_salvage_payouts.gd")
const NextGoalFacts := preload("res://game/application/projection/next_goal_facts.gd")
const _W1_IDLE_POLICY := {&"sword": &"warrior", &"wand": &"w1_wand"}
const _W1_AUTOSAVE_INTERVAL_MS: int = 10_000
## Failure lines that stop being true once an attempt runs again.
const RUN_FAILED_LINE := "Run failed. Press RETRY, or Return to menu."
const _RETRY_FAILED_LINE := "Could not retry the wave. Press RETRY again, or Return to menu."
const _START_FAILED_LINE := "Could not start run. Try again."
const _STALE_ON_RESTART: Array[String] = [RUN_FAILED_LINE, _RETRY_FAILED_LINE, _START_FAILED_LINE,
	"Run failed. Retry or Leave.", "Could not retry run. Retry or Leave."]

var profile_store: ProfileSaveStore
var world_catalog: WorldCatalog
var arena_definition: ArenaDefinition
var session: CombatSession
var director: ConquestDirector
var item_catalog: ItemCatalog
var loot_roller: LootRoller
var leveling_table: LevelingTable
var selected_class_id: StringName = &"warrior"
var selected_area_id: StringName = &"area_01"
var app_state: AppState = AppState.MENU
var time_scale: int = 1
var last_message: String = ""
var save_notice: String = ""

var _profile: Dictionary = {}
var _v101: V101ProfileRuntime
var _v101_store_conflict: bool = false
## P0-WP04: the product scene opts in so the wave-boundary write leaves the frame. Direct
## compositions keep the synchronous step-boundary save (existing fault-injection oracles).
var async_boundary_checkpoint: bool = false
var _v101_async_outcomes: Array[SaveResult] = []
var _inventory: Inventory
var _equipment: Equipment
var _progression: ProgressionRecord
var _world_state: WorldProgressionState
var _world_selection: WorldSelectionService
var _player: ActorRef = ActorRef.none()
const Tactics = preload("res://game/application/simulation/tactics_phase.gd")
const Rules = preload("res://game/controllers/idle/tactics_rules.gd")
var _tactics := {}
var _run_character_id: StringName = &""
var _reward_ledger := RewardEntitlementLedger.new()
var _exp_ledger := ExpLedger.new()
var _action_id: int = 0
var _discard_confirmation: Dictionary = {}
var _salvage_confirmation: Dictionary = {}
var _rank1_confirmation: V101ProfileRuntime.FirstAdvancementOffer
var _rank1_action_id: int = 0
var _pending_action_names: Dictionary = {}
var _pending_attempt_reservations: Dictionary = {}
var _last_conquest_event_attempt: int = -1
var _last_conquest_event_id: int = 0
var _initialized: bool = false
var _v101_run_command_in_progress: bool = false
var _v101_checkpoint_in_progress: bool = false
var _v101_death_checkpoint_failed: bool = false
var _v101_autosave_observed_ms: int = -1
var _v101_autosave_observed_revision: int = -1
var _v101_autosave_time_source: Callable = Callable(Time, &"get_ticks_msec")
var _pending_checkpoint: bool = false
var _paused: bool = false
var _stop_on_full_pack: bool = false
## The paid wave's revision must be durable before releasing this in-memory hold.
var _farm_pack_hold_revision: int = -1
var _skip_retry_sample := false
var _quit_checkpoint_frame: int = -1
var _quit_checkpoint_result: SaveResult
var _visual_projection := CombatVisualProjection.new()
var _player_source_factory: Callable
var _v101_live_weapon_source: WarriorController
var _v101_weapon_epoch: int = 0
var _v101_weapon_view_guard: RefCounted
var _v101_live_swap: Dictionary = {}
var _v101_live_swap_outcome: Dictionary = {}
## Loop Director delivery; null until the composition root hosts it (typed profile only).
var loop: LoopDelivery
## The one place a run learns its area: (director, area_id), called before every non-retry run
## starts. Empty on the Area 01 route; area content binds here.
var run_area_binder: Callable
## Data of the running attempt's area on the area route; null on the Area 01 route.
var _run_area: AreaRunContent
const Rift = preload("res://game/application/composition/v101_rift.gd")
const RiftContent = preload("res://game/application/composition/v101_rift_content.gd")
var _rift: RiftContent
var _previous_elites := true
## Area of the drops on the floor; an attempt elsewhere starts with an empty floor.
var _floor_area_id: StringName = &""
const FarmMetrics = preload("res://game/application/projection/farm_session_metrics.gd")
var _farm_metrics := FarmMetrics.new()


func _init(
	p_profile_store: ProfileSaveStore = null,
	p_world_catalog: WorldCatalog = null,
	p_arena: ArenaDefinition = null,
	p_player_source_factory: Callable = Callable(),
	p_v101: V101ProfileRuntime = null
) -> void:
	_player_source_factory = p_player_source_factory if p_player_source_factory.is_valid() else IdlePlayerSourceFactory.create
	_v101 = p_v101
	if _v101 != null:
		_v101._farm_metrics = _farm_metrics
		profile_store = _v101.bound_store()
		_v101_store_conflict = p_profile_store != null and p_profile_store != profile_store
	else:
		profile_store = p_profile_store if p_profile_store != null else ProfileSaveStore.create()
	world_catalog = p_world_catalog if p_world_catalog != null else WorldCatalog.mvp_fixture()
	arena_definition = p_arena if p_arena != null else ArenaDefinition.fixture()
	item_catalog = ItemCatalog.fixture()
	loot_roller = LootRoller.create(LootContent.fixture())
	leveling_table = ExpFixtureData.w1_table() if _v101 != null else ExpFixtureData.table()
	session = CombatSession.new(arena_definition)
	director = ConquestDirector.new(session)
	if _v101 == null and profile_store.wire_version() == ProfileSaveCodec.SAVE_VERSION:
		profile_store.template_slots = _template_slots()
		profile_store.candidate_validator = _validate_profile_references
	session.phase5_pre_spawn.connect(_on_phase5_pre_spawn)
	session.stepped.connect(_on_stepped)
	session.host().boundary_action_completed.connect(_on_boundary_action_completed)
	session.clock().checkpoint_requested.connect(_on_clock_checkpoint)
	if _v101 != null:
		session.clock().frame_advanced.connect(_on_v101_autosave_frame)
		_v101.async_checkpoint_finished.connect(_on_v101_async_outcome)
		_v101.loop_events.connect(func(events: Array[Dictionary]) -> void:
			for event: Dictionary in events:
				_publish_event(event))
	director.conquest_event.connect(_on_conquest_event)


## Opt-in from the composition root, before initialize(): the Director then owns the next-run
## decision. Without it the facade behaves exactly as W2 did.
func host_loop() -> bool:
	if _v101 == null or _initialized or loop != null:
		return false
	if _v101.uses_w2_reward_playtest():
		_v101.offline = V101ProfileRuntime.Offline.new()
	loop = LoopDelivery.new(world_catalog, _v101)
	loop.announced.connect(_publish_event)
	return true


## Frame boundary (LOOP_SYSTEMS 1.6): counts the retry countdown down and runs the Director's
## pending command. Nothing runs from the menu or while paused.
func advance_loop(delta: float) -> void:
	if _rift != null or loop == null or app_state == AppState.MENU or _paused or presentation_paused() \
			or _external_checkpoint_busy():
		return
	var seconds := ceili(loop.state.retry_ticks_left / 60.0)
	loop.tick_frame(delta, time_scale)
	var command := loop.pending_command()
	if command.is_empty():
		if ceili(loop.state.retry_ticks_left / 60.0) != seconds:
			_publish_state()
		return
	if command["kind"] == &"retry":
		if app_state != AppState.FAILED:
			loop.command_done()
			return
	# Never cut a farm cycle or a wave: an advance waits for the intermission.
	elif app_state == AppState.RUNNING and director.run.phase != ConquestRun.Phase.INTERMISSION:
		return
	_run_lifecycle_command(_run_loop_command.bind(command.duplicate()))


func _run_loop_command(command: Dictionary) -> Dictionary:
	loop.command_done()
	# A death in the intermission after a boss kill leaves a boss run to "retry"; the area is
	# already cleared, so the Director's Farm retry starts a farm run instead.
	if command["kind"] == &"retry" and loop.farms_next() and not director.run.farm:
		command["kind"] = &"farm"
	if command["kind"] == &"retry":
		var retried := _retry()
		if not retried.accepted:
			loop.retry_failed(command)
			_publish_state()
		return retried
	var from_death := app_state == AppState.FAILED
	if command.has("fallback_generation"):
		if not _death_fallback_scope_matches(command):
			return _reject(&"loop_advance", &"stale_scope")
		if not _v101.pick_up_fallback_floor_loot(_run_character_id, _v101.revision()):
			loop.hold(command)
			return _reject(&"loop_advance", &"floor_pickup_failed")
	if not _checkpoint("loop_advance").succeeded():
		# An advance stays on the running farm (T4/T5). A death has nothing to stay on:
		# keep the command and try again, so the player is not left on the death screen.
		if from_death:
			loop.hold(command)
		else:
			loop.checkpoint_failed()
		last_message = save_notice
		_publish_state()
		return _reject(&"loop_advance", &"save_failed")
	var area: StringName = command["area"]
	# Reserve while the current run is still there to return to (LOOP_SYSTEMS 1.8a).
	var captured := loop.capture()
	var plan := loop.plan_start(area, command["kind"])
	var reserved := 0
	var diag := ValidationResult.new()
	if not plan.is_empty():
		loop.commit_start(plan) # The reservation write carries the new loop state.
		reserved = _v101.reserve_attempt_ahead(_v101.revision(), diag)
	if reserved < 1:
		loop.recover(captured)
		if from_death:
			# A retry countdown still running will ask again by itself.
			if loop.state.mode != LoopDirectorState.Mode.RETRY_COUNTDOWN:
				loop.hold(command)
		else:
			loop.defer(command)
		if plan.is_empty():
			last_message = "%s is not available yet." % loop.area_name(area)
		else:
			save_notice = "Save failed: %s" % diag.summary()
			last_message = save_notice
		_publish_state()
		return _reject(&"loop_advance", &"area_not_open" if plan.is_empty() else &"save_failed")
	var ended_swap := _leave_to_menu()
	var result: Dictionary
	if _select_run_area(area) != WorldSelectionService.Result.OK:
		result = _reject(&"loop_advance", &"area_unavailable")
	else:
		selected_area_id = area
		result = _start_run(_v101.revision(), command["kind"], reserved, plan)
	if not result.accepted:
		_v101.clear_floor_loot()
		_farm_metrics.freeze(Time.get_ticks_msec())
		loop.menu()
		_checkpoint("return_to_menu")
		_publish_state()
	elif from_death and loop.state.hint_id == &"get_stronger":
		last_message = "Get stronger. Farming %s." % loop.area_name(area)
		_publish_state()
	else:
		last_message = "Advancing to %s." % loop.area_name(area) if command["kind"] == &"conquest" \
			else "Farming %s." % loop.area_name(area)
		_publish_state()
	_announce_live_weapon_swap(ended_swap)
	return result


## A failed run keeps its identity after the host stops. Only this Director-issued
## cross-area death command can collect its floor outside the manual pickup scope.
func _death_fallback_scope_matches(command: Dictionary) -> bool:
	var run := director.run
	var area := _running_area_id()
	return (_v101 != null and _rift == null and app_state == AppState.FAILED
		and director.is_failed() and not session.is_running() and command.kind == &"farm"
		and command.fallback_source_area == area and command.area != area
		and session.attempt_id() > 0 and command.attempt == session.attempt_id()
		and run.attempt_id == command.attempt and command.attempt == _v101.selected_attempt_counter()
		and command.fallback_generation == session.generation()
		and _run_character_id != &"" and command.character == _run_character_id
		and _v101.selected_id() == _run_character_id)


## Banner and countdown commands carry the scope the player saw; a stale one is refused.
func loop_go(scope: Dictionary) -> Dictionary:
	return _loop_choice(&"loop_go", scope, func() -> bool: return loop.go())


func loop_stay(scope: Dictionary) -> Dictionary:
	return _loop_choice(&"loop_stay", scope, func() -> bool: return loop.stay())


func loop_cancel_retry(scope: Dictionary) -> Dictionary:
	return _loop_choice(&"loop_cancel_retry", scope, func() -> bool:
		var cancelled := loop.cancel_retry()
		if cancelled:
			_checkpoint("loop_cancel")
		return cancelled)


func _loop_choice(command: StringName, scope: Dictionary, choice: Callable) -> Dictionary:
	if loop == null or app_state == AppState.MENU:
		return _reject(command, &"not_running")
	if _external_checkpoint_busy():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	if scope != _loop_scope() or not choice.call():
		return _reject(command, &"stale_loop_view")
	_publish_state()
	return _accept()


func _loop_scope() -> Dictionary:
	return {"character_id": String(_v101.selected_id()), "attempt": session.attempt_id()}


## Settings are per character and may change from the menu and from combat.
func set_loop_settings(changes: Dictionary) -> Dictionary:
	if loop == null or not _initialized or not loop.active():
		return _reject(&"loop_settings", &"not_available")
	if _external_checkpoint_busy():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	if changes.has("retry_limit"):
		changes = changes.duplicate()
		changes["retry_limit"] = clampi(int(changes["retry_limit"]), 0, V101LoopSaveBlocks.MAX_RETRY_LIMIT)
	if not _v101.note_loop_director({"settings": changes}):
		return _reject(&"loop_settings", &"invalid_setting")
	var saved := _checkpoint("loop_settings")
	if not saved.succeeded():
		last_message = save_notice
	_publish_state()
	return _accept()


## The only automatic start: the opt-in "resume on launch" setting (default off).
func resume_on_launch() -> Dictionary:
	if (loop == null or app_state != AppState.MENU or not loop.active()
			or not loop.settings()["resume_on_launch"]
			or String(loop.record().get("last_state", "IDLE_MENU")) == "IDLE_MENU"
			or not _v101.can_start_conquest()):
		return {"action_id": 0, "accepted": false, "reason": &"not_requested"}
	return start_run(_v101.revision())


## T15 / EXT-41: fight the final wave of a cleared area again through World or Bounty Board.
func start_boss_rematch(expected_revision: int) -> Dictionary:
	if loop == null:
		return _reject(&"start_run", &"not_available")
	return _run_lifecycle_command(_start_run.bind(expected_revision, &"rematch"))


## Loads the profile once. An empty save is a valid new profile; characters are still created
## lazily when selected.
func initialize() -> SaveLoadResult:
	if _v101 != null:
		return _initialize_v101()
	# A raw v2 store cannot be opened by the V1 composition.
	if profile_store.wire_version() != ProfileSaveCodec.SAVE_VERSION:
		var rejected := SaveLoadResult.new()
		rejected.diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, "application", "save_version", "V1 facade cannot initialize a v2 profile; use V101ProfileBootstrap.")
		_initialized = false
		_profile = ProfileSaveCodec.new_profile()
		selected_class_id = &"warrior"
		_select_character_runtime(selected_class_id)
		save_notice = rejected.diagnostics.summary()
		last_message = save_notice
		_publish_state()
		return rejected
	var result: SaveLoadResult = profile_store.load_snapshot()
	if result.status == SaveLoadResult.STATUS_FAILED or result.snapshot == null:
		_profile = ProfileSaveCodec.new_profile()
		selected_class_id = &"warrior"
		_select_character_runtime(selected_class_id)
		save_notice = result.diagnostics.summary()
		if save_notice.is_empty() and not result.notices.is_empty():
			save_notice = "; ".join(result.notices)
		last_message = save_notice
		_publish_state()
		return result
	var candidate: Dictionary = result.snapshot.duplicate_data()
	var reference_issues: ValidationResult = _validate_profile_references(candidate)
	if not reference_issues.is_valid():
		result.status = SaveLoadResult.STATUS_FAILED
		result.diagnostics.merge(reference_issues)
		return result
	_profile = candidate
	_initialized = true
	var last_id := StringName(_profile.get("last_character_id", ""))
	var restored_class: StringName = V1Roster.class_for_character(last_id)
	selected_class_id = &"warrior" if restored_class == &"" else restored_class
	_select_character_runtime(selected_class_id)
	if not result.notices.is_empty():
		save_notice = "; ".join(result.notices)
	_publish_state()
	return result


func _initialize_v101() -> SaveLoadResult:
	selected_class_id = &"base"
	_select_v101_area()
	if _v101_store_conflict:
		var rejected := SaveLoadResult.new()
		rejected.diagnostics.add(V101LoadoutTransaction.CODE_SCOPE, "application", "profile_store",
			"Conflicting stores for the bound V2 profile.")
		return rejected
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var result := _v101.initialize(rng.randi())
	if result.has_profile() and _v101.offline != null and not _initialized:
		if not _v101.settle_away(_v101.revision(), result.diagnostics):
			result.status = SaveLoadResult.STATUS_FAILED
			result.snapshot = null
		else:
			result.snapshot = SaveSnapshot.create(_v101.snapshot())
	_initialized = result.has_profile()
	_select_v101_area()
	save_notice = "; ".join(result.notices) if _initialized else result.diagnostics.summary()
	last_message = _v101_menu_notice() if _initialized else save_notice
	_publish_state()
	return result


## Dashboard reads only selected scalar owner facts and one detached actor.
func get_simulation_dashboard_model() -> Dictionary:
	if _v101 == null or not _initialized or not _v101.is_ready() or not _v101.uses_w2_reward_playtest():
		return {"available": false}
	var facts := _v101.dashboard_owner_facts()
	if not facts.get("available", false):
		return facts
	var selected := _v101.selected_id()
	var matching_attempt := _run_character_id == selected and session.attempt_id() > 0
	var live := matching_attempt and app_state in [AppState.RUNNING, AppState.PAUSED] and session.is_running()
	var terminal := matching_attempt and app_state == AppState.FAILED
	var scoped := live or terminal
	var run := director.run
	var player := session.host().actor_snapshot(_player) if live else null
	var resource := {}
	var amount := session.host().class_resource_amount(_player) if live else -1
	if amount >= 0:
		var rule := V101ClassCatalog.resource_row(_v101.selected_class())
		resource = {"id": String(rule[&"resource_id"]), "amount_x100": amount,
			"capacity_x100": int(rule[&"capacity_x100"])}
	var selected_area := world_catalog.find(selected_area_id)
	var elapsed_facts := _farm_metrics.snapshot(Time.get_ticks_msec())
	if elapsed_facts.get("character_id", "") != String(selected):
		elapsed_facts = {"available": false}
	# A stopped director may still retain its former run. Never present it as
	# the current attempt in a menu or a different character's profile. Frozen
	# former-session counters remain separately scoped to their original IDs.
	facts.merge({"app_state": _state_name(), "selected_character_id": String(selected),
		"class_id": String(selected_class_id), "live_attempt_available": live,
		"terminal_attempt_available": terminal,
		"generation": session.generation() if scoped else -1,
		"attempt_id": session.attempt_id() if scoped else -1, "tick": session.host().tick() if scoped else -1,
		"area_id": String(selected_area_id),
		"area_name": "Void Rift" if scoped and _rift != null else ("" if selected_area == null else selected_area.display_name),
		"wave": run.wave if scoped else 0, "wave_total": run.final_wave if scoped else 0,
		"farm_cycle": run.cycle if scoped else 0,
		"run_mode": ("RIFT" if _rift != null else ("FARM" if run.farm else "CONQUEST")) if scoped else "NONE",
		"run_phase": _run_phase_name() if scoped else "NONE", "time_scale": time_scale,
		"paused": _paused if scoped else false, "presentation_paused": presentation_paused(),
		"farm_pack_hold": live and _farm_pack_hold_revision >= 0,
		"save_notice": save_notice, "class_resource": resource,
		"player": {} if player == null else {"hp": player.actor.hp, "max_hp": player.actor.max_hp},
		"session": elapsed_facts})
	return facts


func get_read_model() -> Dictionary:
	var typed: bool = _v101 != null
	var row: Dictionary = _character_record(selected_class_id)
	var run: ConquestRun = director.run
	var snap: SimulationSnapshot = session.snapshot()
	var player_view: CombatantSnapshot = snap.find(_player) if not _player.is_none() else null
	var combat := MvpCombatReadModel.actors(snap, player_view, run.enraged)
	if combat.boss.get("definition_id", "") == "gearwright" and director.boss_driver.is_active():
		# Detached status from the single encounter clock, never inferred from a windup.
		combat.boss["overheat_bonus_ready"] = director.boss_driver.exposure_bonus_ready()
		combat.boss["exposed_ticks"] = director.boss_driver.exposed_remaining(snap.tick)
		combat.boss["exposed_total_ticks"] = director.boss_driver.exposed_total(snap.tick)
		combat.boss["exposed"] = int(combat.boss["exposed_ticks"]) > 0
	var characters: Array[Dictionary] = []
	if not typed:
		for class_id: StringName in CLASS_IDS:
			var character: Dictionary = _profile.get("characters", {}).get(String(_character_id(class_id)), {})
			characters.append({"class_id": String(class_id), "character_id": _character_id(class_id), "ready": not character.is_empty(), "level": int(character.get("level", 1)), "selected": class_id == selected_class_id})
	var unlocked: Array[StringName] = _world_state.snapshot()
	var selected_area: AreaDefinition = world_catalog.find(selected_area_id)
	var show_progress: bool = typed and _v101.has_selected_playable()
	var levels := leveling_table
	var rank_id := StringName(row.get("rank_id", ""))
	if show_progress and RankRules.order(rank_id) >= 1:
		levels = ExpFixtureData.for_rank(leveling_table, rank_id)
	var level: int = (int(row.get("level", 1)) if show_progress else 1) if typed else _progression.level
	var exp: int = (int(row.get("exp", 0)) if show_progress else 0) if typed else _progression.exp_points
	var area_rows := _area_rows(unlocked, level)
	var model := {
		"app_state": _state_name(), "selected_character_id": String(_character_id(selected_class_id)),
		"class_id": String(selected_class_id), "available_characters": characters,
		"level": level, "exp": exp,
		"exp_to_next": levels.exp_to_next(level),
		"area_id": String(selected_area_id), "area_name": "" if selected_area == null else selected_area.display_name,
		"area_unlocks": unlocked.map(func(id: StringName) -> String: return String(id)), "areas": area_rows,
		"area_status": "playable" if selected_area != null and selected_area.playable else "Coming soon",
		"run_mode": "FARM" if run.farm else ("CONQUEST" if app_state != AppState.MENU else "NONE"),
		"wave": run.wave, "wave_total": run.final_wave, "farm_cycle": run.cycle,
		"run_phase": _run_phase_name(), "tick": snap.tick, "arena": arena(),
		"player": combat.player, "enemies": combat.enemies,
		"boss": combat.boss, "inventory": [] if typed else _inventory.snapshot().get("inventory", []),
		"equipment": {} if typed else _equipment.snapshot().get("equipment", {}),
		"stats": _stats_read_model(player_view), "save_notice": save_notice,
		"last_message": last_message, "time_scale": time_scale, "paused": _paused,
		"farm_pack_hold": _farm_pack_hold_revision >= 0,
		"checkpoint_pending": typed and _v101.bound_store() != null and _v101.bound_store().has_pending_async(),
		"presentation_paused": presentation_paused(),
		"generation": session.generation(), "attempt_id": session.attempt_id(),
		"floor_loot": _v101.floor_loot_rows() if typed and _rift == null and app_state != AppState.MENU else ([] as Array[Dictionary]),
	}
	if typed:
		model.merge(_v101.menu_projection(), true)
		model.merge(class_skill_status(), true)
		if app_state == AppState.MENU and _v101.uses_w2_playtest() and _v101.has_selected_playable():
			model["codex"] = _v101.codex_model()
			if _v101.offline != null:
				model["farm_progress"] = _v101.farm_progress()
			var plan: Tactics = _tactics.get(_v101.selected_id())
			var draft: Dictionary = row.tactical_rules.duplicate(true) if plan == null else plan.draft.duplicate(true)
			if not draft.has("auto"):
				draft.auto = true
			model["tactics"] = {"draft": draft, "counts": {} if plan == null else plan.counts.duplicate(),
				"profession": row.class_id, "slots": row.skill_loadout.duplicate()}
		model["skill_build"] = _v101.skill_build() if app_state == AppState.MENU else {}
		model["v101"] = true
		model["time_scale_options"] = FixedStepAccumulator.supported_time_scales(true)
		model["exp_scale"] = ProgressionRecord.POINTS_X100_SCALE
		model["profile_revision"] = _v101.revision()
		var wallet_row: Variant = row.get("wallet")
		if wallet_row is Dictionary:
			# Committed wallet of the selected profile row (wire values are decimal strings).
			model["wallet"] = {"gold": int(wallet_row.get("gold", 0)), "cogs": int(wallet_row.get("cogs", 0))}
		if _v101.uses_reward_playtest_rank1():
			model["w2_rank1_read_only"] = false # Presentation still reads it (V101-D54 opens Rank I).
			model["rank_id"] = String(row.get("rank_id", ""))
			model["profession"] = String(row.get("class_id", ""))
			if _first_advancement_menu() and _v101.has_selected_base(): # A class is chosen once.
				model["w2_rank1_scope"] = _first_advancement_scope()
			elif _first_advancement_menu():
				var rank_up := _v101.rank_up_status()
				if not rank_up.is_empty():
					rank_up["scope"] = _first_advancement_scope()
					model["rank_up"] = rank_up
		if app_state == AppState.MENU and _v101.uses_w2_reward_playtest() and _v101.has_selected_playable():
			model["attribute_allocations"] = row["attribute_allocations"]
			model["unspent_attribute_points"] = row["unspent_attribute_points"]
		model.merge(_v101.loop_reward_model(app_state == AppState.MENU), true)
		if model.has("loop_goals") and _v101.has_selected_playable():
			var goal_row := row.duplicate() # The Area 01 view has no area rows and no promotion credit.
			goal_row["world_progress"] = _v101.loop_world()
			model["goal_facts"] = NextGoalFacts.build(goal_row, world_catalog, _world_state.is_cleared,
				levels, _v101.weapon_family(), _v101.gear_score())
		if app_state == AppState.MENU and show_progress:
			# Read-only skill-tree preview facts from the existing profile row (menu only, detached copies).
			var mastery: Variant = row.get("mastery_by_family", {})
			model["mastery_by_family"] = (mastery as Dictionary).duplicate() if mastery is Dictionary else {}
			model.merge(_rank1_gate_facts(row), true)
		if _v101.uses_w2_reward_playtest() and show_progress:
			model.rift = _v101.rift_model(_rift.floor_id if _rift != null else 0)
		if _rift != null:
			model.run_mode = "RIFT"
			model.area_name = "Void Rift"
		elif loop != null and loop.active():
			model["loop"] = loop.read_model(session.attempt_id())
		model["equipment_editable"] = (app_state == AppState.MENU and _v101.has_selected_playable()) \
			or (_has_live_weapon_scope() and _v101.uses_w2_playtest() and _v101_live_swap.is_empty())
		model["live_weapon_enabled"] = _has_live_weapon_scope()
		model["live_weapon_pending_item"] = String(_live_weapon_id(_v101_live_swap.get("view", {}), "incoming"))
		model["live_weapon_epoch"] = _v101_weapon_epoch
		model["can_start"] = _initialized and _v101.can_start_conquest()
		if _v101.uses_w2_playtest():
			model["w2_playtest"] = true
			model["w2_weapon_active"] = _playtest_active_model()
			model["w2_panel_scope"] = _playtest_active_scope()
			model["w2_reward_mode"] = "approved_trial" if _v101.uses_w2_reward_playtest() \
				else ("explicit_fixture" if _v101.has_reward_pilot() else "unbound")
		if app_state == AppState.MENU and not model["can_start"]:
			model["last_message"] = _v101_menu_notice()
	return model


## The menu's world cards. The area route lists only populated areas and says why one is closed.
func _area_rows(unlocked: Array[StringName], level: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for area: AreaDefinition in world_catalog.areas:
		if world_catalog is AreaCatalog and not area.populated:
			continue
		var row := {"area_id": String(area.id), "display_name": area.display_name, "unlocked": unlocked.has(area.id), "playable": area.playable, "selectable": _world_selection.can_select(area.id), "status": "playable" if area.playable else "Coming soon"}
		if world_catalog is AreaCatalog:
			row["final_wave"] = area.final_wave
			row["cleared"] = _world_state.is_cleared(area.id)
			row["lock_reason"] = "" if row["selectable"] or app_state != AppState.MENU else _lock_reason(area, level)
		rows.append(row)
	return rows


## Entry requirements the selected character has yet to satisfy (WORLD_AND_LOOT 1.1).
func _lock_reason(area: AreaDefinition, level: int) -> String:
	var parts: PackedStringArray = []
	var required := area.unlock_requires_area_id
	if required != &"" and not _world_state.is_cleared(required):
		parts.append("Defeat %s" % AreaCatalog.boss_display_name(world_catalog.find(required).boss_id))
	if level < area.unlock_min_level:
		parts.append("Reach Lv.%d" % area.unlock_min_level)
	if not area.meets_rank_gate(_world_selection.character_rank):
		parts.append("Reach Rank I")
	return "  ·  ".join(parts)


var _gate_facts_key: Array = []
var _gate_facts: Dictionary = {}


## Read-only gate facts for the skill-tree preview, taken from the same authority real promotion uses
## (`first_advancement_status`). Cached per profile revision and checkpoint state: the status
## verifies the saved primary, which must not run on every read model.
func _rank1_gate_facts(row: Dictionary) -> Dictionary:
	var key: Array = [_v101.selected_id(), _v101.revision(), _v101.has_checkpoint_changes()]
	if key == _gate_facts_key:
		return _gate_facts
	var status: Dictionary = _v101.first_advancement_status()
	var state: StringName = StringName(status.get("foundation", &"unknown"))
	if state == &"unknown" and status.get("reason") == &"pending" \
			and not bool(_v101.loop_world().get("foundation_complete", false)):
		state = &"not_cleared"
	var promotable: bool = status.get("verified_primary") == true and state == &"durable_clear" \
		and status.get("reason") in [&"eligible", &"equipment_incompatible", &"already_specialized"]
	_gate_facts_key = key
	_gate_facts = {"foundation_state": String(state), "rank1_gate_met": promotable}
	return _gate_facts


func arena() -> ArenaDefinition:
	return arena_definition.duplicate_definition()


func snapshot(include_projectile_visuals: bool = false) -> SimulationSnapshot:
	return session.snapshot(include_projectile_visuals)


func snapshot_visual_state() -> Dictionary:
	if not _initialized or _v101 == null or app_state not in [AppState.RUNNING, AppState.PAUSED] \
			or _run_character_id == &"" or _run_character_id != _v101.selected_id() \
			or _v101_run_command_in_progress or _v101_checkpoint_in_progress:
		return CombatVisualProjection.current_scope(&"unavailable")
	var state := session.snapshot_visual_state()
	if state.status in [&"ok", &"overflow"] and state.character_id != _run_character_id:
		return CombatVisualProjection.current_scope(&"unavailable")
	return state


## Restore position history silently from the same scoped ordinary snapshot. No
## re-emission or mutation of event/attempt identity.
func prime_current_visual_projection(current: SimulationSnapshot, cues: Dictionary) -> bool:
	if current == null or not _initialized or _v101 == null or app_state not in [AppState.RUNNING, AppState.PAUSED] \
			or _run_character_id == &"" or _run_character_id != _v101.selected_id() \
			or cues.get("status") != &"ok" or cues.get("character_id") != _run_character_id \
			or cues.get("attempt_id") != session.attempt_id() or cues.get("generation") != session.generation() \
			or cues.get("next_tick") != current.tick or cues.get("resolved_tick") != current.tick - 1 \
			or _v101_run_command_in_progress or _v101_checkpoint_in_progress \
			or not session.is_running() or not session.host().is_quiescent() \
			or session.host().weapon_rebind_in_progress() or current.generation != session.generation() \
			or current.tick != session.host().tick():
		return false
	_visual_projection.prime(current)
	return true


func clock() -> SimulationClockAdapter:
	return session.clock()


func presentation_paused() -> bool:
	return clock().is_paused()


func attach_clock(parent: Node) -> bool:
	if parent == null or session.clock().get_parent() != null:
		return false
	parent.add_child(session.clock())
	return true


## ID-based roster selection. The current class-button API stays compatible.
func select_character_id(character_id: StringName, expected_revision: int = -1) -> Dictionary:
	if _v101 == null:
		return select_character(V1Roster.class_for_character(character_id))
	# A synchronous run-start callback still sees MENU; it must not swap the run's owner.
	return _run_lifecycle_command(_select_character_id.bind(character_id, expected_revision))


func _select_character_id(character_id: StringName, expected_revision: int) -> Dictionary:
	if not _require_initialized(&"select_character"):
		return _last_rejection()
	var old_character := _v101.selected_id()
	var diag := ValidationResult.new()
	if not _v101.select_character(character_id, expected_revision, app_state == AppState.MENU, diag):
		return _v101_rejection(&"select_character", diag)
	if _v101.selected_id() != old_character:
		_farm_metrics.reset()
	return _publish_selection()


## Fills one empty roster slot with a new Base and selects it. No run starts.
func create_character(expected_revision: int) -> Dictionary:
	if _v101 == null:
		return _reject(&"create_character", &"base_profile_required")
	return _run_lifecycle_command(_create_character.bind(expected_revision))


func _create_character(expected_revision: int) -> Dictionary:
	if not _require_initialized(&"create_character"):
		return _last_rejection()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var diag := ValidationResult.new()
	if not _v101.create_character(expected_revision, app_state == AppState.MENU, rng.randi(), diag):
		return _v101_rejection(&"create_character", diag)
	_farm_metrics.reset()
	return _publish_selection()


func _publish_selection() -> Dictionary:
	_select_v101_area()
	save_notice = ""
	last_message = _v101_menu_notice()
	_publish_state()
	return _accept()


func select_character(class_id: StringName) -> Dictionary:
	if _v101 != null:
		return _reject(&"select_character", &"base_character_id_required")
	if not _require_initialized(&"select_character"):
		return _last_rejection()
	if app_state != AppState.MENU:
		return _reject(&"select_character", &"not_menu")
	if not CLASS_IDS.has(class_id):
		return _reject(&"select_character", &"unknown_class")
	_discard_confirmation.clear()
	selected_class_id = class_id
	var created: bool = _character_record(class_id).is_empty()
	if created:
		_profile["characters"][String(_character_id(class_id))] = _new_character(class_id)
	_profile["last_character_id"] = String(_character_id(class_id)) if _profile.get("characters", {}).has(String(_character_id(class_id))) else ""
	_select_character_runtime(class_id)
	if created:
		_checkpoint("character_created")
	_publish_state()
	return _accept()


func select_area(area_id: StringName) -> Dictionary:
	if not _require_initialized(&"select_area"):
		return _last_rejection()
	if app_state != AppState.MENU:
		return _reject(&"select_area", &"not_menu")
	if _v101 != null and not _v101.has_selected_playable():
		return _reject(&"select_area", &"base_selection_required")
	var result: WorldSelectionService.Result = _world_selection.select(area_id) \
		if loop == null and not _uses_areas() else _select_run_area(area_id)
	if result != WorldSelectionService.Result.OK:
		var reason: StringName = &"unknown_area"
		if result == WorldSelectionService.Result.LOCKED_AREA:
			reason = &"locked_area"
		elif result == WorldSelectionService.Result.UNPLAYABLE_AREA:
			reason = &"unplayable_area"
		elif result == WorldSelectionService.Result.LEVEL_GATE:
			reason = &"level_gate"
		elif result == WorldSelectionService.Result.NOT_MENU:
			reason = &"not_menu"
		elif result == WorldSelectionService.Result.INVALID_CATALOG:
			reason = &"invalid_catalog"
		return _reject(&"select_area", reason)
	selected_area_id = area_id
	_discard_confirmation.clear()
	_publish_state()
	return _accept()


func start_run(expected_revision: int = -1) -> Dictionary:
	return _run_lifecycle_command(_start_run.bind(expected_revision))


func _start_run(expected_revision: int, kind: StringName = &"", reserved: int = 0,
		reserved_plan: Dictionary = {}) -> Dictionary:
	if not _require_initialized(&"start_run"):
		return _last_rejection()
	if app_state != AppState.MENU:
		return _reject(&"start_run", &"not_menu")
	if _v101 != null:
		if expected_revision != _v101.revision():
			return _reject(&"start_run", &"stale_profile_revision")
		if not _v101.can_start_conquest():
			return _reject(&"start_run", &"base_and_w1_weapon_required")
	var row: Dictionary = _character_record(selected_class_id)
	if row.is_empty():
		row = _new_character(selected_class_id)
		_profile["characters"][String(_character_id(selected_class_id))] = row
		_select_character_runtime(selected_class_id)
		_checkpoint("character_created")
	_discard_confirmation.clear()
	var plan: Dictionary = reserved_plan
	var previous_loop: Dictionary = {}
	if loop != null and loop.active() and reserved == 0:
		if _select_run_area(selected_area_id) != WorldSelectionService.Result.OK:
			return _reject(&"start_run", &"area_unavailable")
		plan = loop.plan_start(selected_area_id, kind)
		if plan.is_empty():
			return _reject(&"start_run", &"area_unavailable")
		# Recorded before the reservation so its durable write carries the new loop state.
		previous_loop = loop.capture()
		loop.commit_start(plan)
	if _v101 != null and reserved == 0:
		_v101.draw_bounties() # The reservation write carries the new board.
	var reservation: Dictionary = {"ok": true, "attempt_id": reserved} if reserved > 0 \
		else _reserve_attempt(selected_class_id)
	if not reservation.ok:
		if not previous_loop.is_empty():
			loop.recover(previous_loop)
		last_message = save_notice
		_publish_state()
		return _reject(&"start_run", &"save_failed")
	var run_seed: int = int(row["run_seed"])
	var next_attempt: int = int(reservation.attempt_id)
	var selection_result: WorldSelectionService.Result
	var world: Dictionary = row.get("world_progress", {}) if _v101 != null else row
	var farm: bool = bool(world.get("conquest_complete", false)) if plan.is_empty() else plan["farm"]
	if farm:
		selection_result = _world_selection.start_farm(next_attempt,
			true if plan.is_empty() else bool(plan["cleared"]))
	else:
		selection_result = _world_selection.start(next_attempt)
	if selection_result != WorldSelectionService.Result.OK:
		if not previous_loop.is_empty():
			loop.recover(previous_loop)
		return _reject(&"start_run", &"area_unavailable")
	if not _start_attempt(run_seed, next_attempt, false, plan):
		if not previous_loop.is_empty():
			loop.recover(previous_loop)
		_world_selection.stop_or_leave()
		last_message = _START_FAILED_LINE
		_publish_state()
		return _reject(&"start_run", &"simulation_start_failed")
	app_state = AppState.RUNNING
	_begin_metrics(reserved > 0)
	_drop_stale_failure_line()
	_publish_state()
	return _accept()


func retry() -> Dictionary:
	return _run_lifecycle_command(_retry_chosen)


## The RETRY button. After a death in the post-boss intermission the area is cleared, so it
## farms, exactly as the countdown does.
func _retry_chosen() -> Dictionary:
	if loop != null and loop.active() and app_state == AppState.FAILED and director.is_failed() \
			and not director.run.farm and loop.farms_next():
		var command := loop.farm_command()
		if command.area != _running_area_id() and not command.has("fallback_generation"):
			return _reject(&"retry", &"stale_scope")
		return _run_loop_command(command)
	return _retry()


func _retry() -> Dictionary:
	if app_state != AppState.FAILED or not director.is_failed():
		return _reject(&"retry", &"not_failed")
	var row: Dictionary = _character_record(selected_class_id)
	var reservation: Dictionary = _reserve_attempt(selected_class_id)
	if not reservation.ok:
		last_message = save_notice
		_publish_state()
		return _reject(&"retry", &"save_failed")
	var next_attempt: int = int(reservation.attempt_id)
	if not _start_attempt(int(row["run_seed"]), next_attempt, true):
		# The failed run remains retryable; the new reservation is never reused.
		last_message = _RETRY_FAILED_LINE if _v101 != null else "Could not retry run. Retry or Leave."
		_publish_state()
		return _reject(&"retry", &"simulation_start_failed")
	if loop != null and loop.active():
		loop.note_retry(selected_area_id, director.run.farm, director.run.wave)
	app_state = AppState.RUNNING
	_begin_metrics(true)
	_drop_stale_failure_line()
	_publish_state()
	return _accept()


func _drop_stale_failure_line() -> void:
	if _STALE_ON_RESTART.has(last_message):
		last_message = ""


func leave_run() -> Dictionary:
	return stop_run()


## V2 saves the complete durable profile before tearing down any live attempt.
## This stores the wave frontier, not a resumable combat snapshot.
func return_to_menu() -> Dictionary:
	if _v101 == null:
		return _reject(&"return_to_menu", &"v101_profile_required")
	return _run_lifecycle_command(_return_to_menu)


func _return_to_menu() -> Dictionary:
	if not _require_initialized(&"return_to_menu"):
		return _last_rejection()
	if app_state == AppState.MENU:
		return _reject(&"return_to_menu", &"not_running")
	if _rift != null:
		_farm_metrics.reset()
		_end_rift("Void Rift closed. Completed floors saved.")
		return _accept()
	var captured: Dictionary = {} if loop == null else loop.capture()
	if loop != null:
		loop.menu()
	_v101.auto_claim_bounties()
	if not _checkpoint("return_to_menu").succeeded():
		if loop != null:
			loop.recover(captured)
		save_notice = "%s  ·  Try Return to Menu again." % save_notice
		last_message = save_notice
		_publish_state()
		return _reject(&"return_to_menu", &"save_failed")
	var ended_swap := _leave_to_menu()
	_v101.clear_floor_loot()
	_farm_metrics.reset()
	last_message = "Returned to menu. Progress saved automatically."
	_publish_state()
	_announce_live_weapon_swap(ended_swap)
	return _accept()


func stop_run() -> Dictionary:
	if _v101 != null:
		return return_to_menu()
	if app_state == AppState.MENU:
		return _reject(&"stop_run", &"not_running")
	_leave_to_menu()
	_checkpoint("stop")
	_publish_state()
	return _accept()


## Typed scope changes own the whole transaction, including synchronous
## notifications and callbacks. Refusing a busy call is not a new command:
## do not reserve an ID or emit another signal inside the event that rejected it.
func _run_lifecycle_command(body: Callable) -> Dictionary:
	if _v101 == null:
		return body.call()
	if _v101_run_command_in_progress or _v101_checkpoint_in_progress or not session.host().is_quiescent():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	_v101_run_command_in_progress = true
	var result: Dictionary = body.call()
	_v101_run_command_in_progress = false
	return result


func _leave_to_menu() -> Dictionary:
	var ended_swap := _stop_session()
	_world_selection.stop_or_leave()
	app_state = AppState.MENU
	if _uses_areas():
		_select_run_area(selected_area_id) # The menu shows the clears and level of this run.
	return ended_swap


## Device settings apply to future completed waves. A current hold requires explicit Resume.
func configure_stop_on_full_pack(enabled: bool) -> void:
	_stop_on_full_pack = enabled


func set_paused(paused: bool) -> Dictionary:
	if session.host().weapon_rebind_in_progress():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	if app_state not in [AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"set_paused", &"not_running")
	if not paused and _farm_pack_hold_revision >= 0:
		return _run_lifecycle_command(_resume_farm_pack_hold)
	_set_manual_pause(paused)
	_publish_state()
	return _accept()


func _set_manual_pause(paused: bool) -> void:
	_paused = paused
	app_state = AppState.PAUSED if paused else AppState.RUNNING
	session.clock().set_manual_pause(paused)


func _resume_farm_pack_hold() -> Dictionary:
	poll_async_checkpoint()
	if _v101.bound_store().has_pending_async():
		return _reject(&"set_paused", &"checkpoint_pending")
	if _v101.durable_revision() < _farm_pack_hold_revision or _v101.has_checkpoint_changes():
		# Retry the very same paid wave, including any manual Pack edits, before advancing.
		var saved := _checkpoint("farm_pack_resume")
		if not saved.succeeded():
			last_message = save_notice
			_publish_state()
			return _reject(&"set_paused", &"save_failed")
	if _stop_on_full_pack and _v101.inventory_ids().size() >= V101ProfileItems.PACK_CAPACITY:
		_publish_state()
		return _reject(&"set_paused", &"pack_full")
	_farm_pack_hold_revision = -1
	_set_manual_pause(false)
	_publish_state()
	return _accept()


func set_time_scale(multiplier: int) -> Dictionary:
	if session.host().weapon_rebind_in_progress():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	if not session.clock().set_time_scale(multiplier, _v101 != null):
		return _reject(&"set_time_scale", &"invalid_speed")
	time_scale = multiplier
	_publish_state()
	return _accept()


func equip(item_instance_id: String, expected_revision: int = -1) -> Dictionary:
	if _v101 != null:
		return _v101_menu_loadout(&"equip", StringName(item_instance_id), expected_revision)
	if app_state not in [AppState.MENU, AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"equip", &"invalid_state")
	if app_state == AppState.MENU:
		var result: EquipmentResult = _equipment.equip(item_instance_id)
		if not result.ok:
			return _reject(&"equip", result.error)
		_checkpoint("equipment")
		_publish_state()
		return _accept()
	return _queue_boundary_action(&"equip", Callable(self, "_apply_equip").bind(item_instance_id))


## Capture what the player actually sees. The opaque attempt-local guard and
## gear epoch change on an accepted swap (including same-family rolls), not
## on unrelated experience/loot. Passing a fresh profile revision is not a
## substitute for the original view. The Pack consumer is a later UI slice.
func live_weapon_swap_view(incoming: StringName) -> Dictionary:
	if not _has_live_weapon_scope():
		return {}
	var outgoing: StringName = _v101.equipped_items().get(&"weapon", &"")
	if not _v101.can_swap_live_weapon(outgoing, incoming):
		return {}
	return {"guard": _v101_weapon_view_guard, "epoch": _v101_weapon_epoch,
		"character": _run_character_id, "actor": _player.actor_id, "generation": _player.generation,
		"attempt": session.attempt_id(), "outgoing": outgoing, "incoming": incoming}


func request_live_weapon_swap(view: Dictionary) -> Dictionary:
	if _external_checkpoint_busy():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	var current := live_weapon_swap_view(_live_weapon_id(view, "incoming"))
	if current.is_empty() or view != current:
		return _reject(&"live_weapon_swap", &"stale_weapon_view")
	if not _v101_live_swap.is_empty():
		return _reject(&"live_weapon_swap", &"weapon_swap_pending")
	return _queue_loadout(view)


## Pack stays open while kills change the profile revision. Bind the attempt and
## equipment generation plus the IDs shown, and recheck the exchange on click.
func capture_live_wearables() -> Callable:
	if not _has_live_weapon_scope() or not _v101.uses_w2_playtest():
		return Callable()
	var guard := _v101_weapon_view_guard
	var owned := _v101.inventory_ids().duplicate()
	var worn := _v101.equipped_items().duplicate()
	return func(operation: StringName, id: StringName) -> Dictionary:
		if guard != _v101_weapon_view_guard or not _has_live_weapon_scope():
			return _reject(operation, &"stale_revision")
		var gear := _v101.live_wearable(operation, id)
		if gear.is_empty() or (operation == &"equip" and not owned.has(id)) \
				or gear.outgoing != worn.get(gear.slot, &""):
			return _reject(operation, &"stale_revision")
		return _request_wearable(operation, id, _v101.revision())


func _request_wearable(operation: StringName, id: StringName, expected: int) -> Dictionary:
	if _external_checkpoint_busy() or not _has_live_weapon_scope() or not _v101_live_swap.is_empty():
		return _reject(operation, &"run_transition_busy")
	if expected != _v101.revision():
		return _reject(operation, &"stale_revision")
	var gear := _v101.live_wearable(operation, id)
	if gear.is_empty():
		return _reject(operation, &"invalid_state")
	return _queue_loadout({"guard": _v101_weapon_view_guard, "gear": gear,
		"incoming": id, "outgoing": gear.outgoing})


func _queue_loadout(view: Dictionary) -> Dictionary:
	var id := _next_action()
	_v101_live_swap = {"id": id, "view": view.duplicate()}
	var rejected := _queue_live_weapon_boundary()
	if rejected != &"":
		_v101_live_swap.clear()
		action_rejected.emit(id, &"live_weapon_swap", rejected)
		return {"action_id": id, "accepted": false, "reason": rejected}
	return {"action_id": id, "accepted": true, "reason": &"queued_for_step"}


func apply_tactics(character: StringName, revision: int, draft: Dictionary) -> bool:
	if _v101 == null or not _v101.uses_w2_playtest() or not _v101.has_selected_playable() \
			or app_state != AppState.MENU or session.is_running() or _external_checkpoint_busy() \
			or character != _v101.selected_id() or revision != _v101.revision() \
			or not Rules.valid(draft, _v101.selected_row().class_id != "base"):
		return false
	if not _v101.commit_tactics(draft, revision, ValidationResult.new()):
		return false
	_tactics[character] = Tactics.new(draft)
	return true


func _w2_autocast_gate() -> bool:
	return app_state == AppState.RUNNING and not _paused and director.run.phase == ConquestRun.Phase.WAVE


func request_playtest_weapon_active(expected_scope: Dictionary) -> Dictionary:
	if (_v101 == null or not _v101.uses_w2_playtest() or not _has_live_weapon_scope()
			or _paused or director.run.phase != ConquestRun.Phase.WAVE or _external_checkpoint_busy()):
		return _reject(&"w2_weapon_active", &"playtest_active_unavailable")
	if expected_scope.is_empty() or expected_scope != _playtest_active_scope():
		return _reject(&"w2_weapon_active", &"stale_weapon_view")
	var model := _playtest_active_model()
	if model.is_empty():
		return _reject(&"w2_weapon_active", &"playtest_active_unavailable")
	var reason := session.host().request_equipped_weapon_active(_player)
	if reason != &"":
		return _reject(&"w2_weapon_active", reason)
	# The queued request is not an ACTION_STARTED event or cooldown spend.
	return {"accepted": true, "reason": &"queued_for_step"}


func _playtest_active_scope() -> Dictionary:
	if not _has_live_weapon_scope():
		return {}
	return {"generation": session.generation(), "attempt": session.attempt_id(), "equip_revision": _v101_weapon_epoch,
		"family": _v101.weapon_family()}


func _playtest_active_model() -> Dictionary:
	if not _has_live_weapon_scope():
		return {}
	var state := session.host().equipped_weapon_active_status(_player)
	if state.get("family", &"") != _v101.weapon_family():
		return {}
	if _paused or director.run.phase != ConquestRun.Phase.WAVE:
		state["ready"] = false
	return state


func _has_live_weapon_scope() -> bool:
	if (_v101 == null or not _initialized or _v101_store_conflict or app_state != AppState.RUNNING
			or not session.is_running() or _player.is_none() or _v101_live_weapon_source == null
			or _v101_weapon_view_guard == null or _run_character_id == &"" or _run_character_id != _v101.selected_id()):
		return false
	var attempt := session.attempt_id()
	var actor := _player_state()
	return (attempt == director.run.attempt_id and attempt == _v101.selected_attempt_counter()
		and actor != null and actor.is_alive() and _v101_live_weapon_source.actor().equals(_player))


func _live_weapon_id(view: Dictionary, key: String) -> StringName:
	var value: Variant = view.get(key)
	return StringName(value) if value is StringName or value is String else &""


func _queue_live_weapon_boundary() -> StringName:
	var id: int = _v101_live_swap.id
	return session.host().queue_boundary_action(_player, id, _commit_live_weapon_swap.bind(id))


func _commit_live_weapon_swap(id: int) -> Dictionary:
	if _v101_live_swap.get("id") != id or _v101_checkpoint_in_progress:
		return {"accepted": false, "reason": &"run_transition_busy"}
	var view: Dictionary = _v101_live_swap.view
	var incoming := _live_weapon_id(view, "incoming")
	var gear: Dictionary = view.get("gear", {})
	if not gear.is_empty():
		if not _has_live_weapon_scope() or view.guard != _v101_weapon_view_guard \
				or gear != _v101.live_wearable(gear.operation, incoming):
			return {"accepted": false, "reason": &"stale_weapon_view"}
	elif view != live_weapon_swap_view(incoming):
		return {"accepted": false, "reason": &"stale_weapon_view"}
	if not session.host().can_prepare_weapon_rebind(_player):
		return {"waiting": true}
	var diag := ValidationResult.new()
	var previous := _v101.weapon_family()
	_v101_checkpoint_in_progress = true
	var prepare: Callable = _prepare_live_playtest_binding.bind(previous) if _v101.uses_w2_playtest() \
		else _prepare_live_weapon_binding.bind(previous)
	var saved := _v101.checkpoint_live_weapon(_live_weapon_id(view, "outgoing"), incoming,
		session.host(), _player, prepare, diag, gear)
	_v101_checkpoint_in_progress = false
	if not saved:
		return {"accepted": false, "reason": &"weapon_swap_failed"}
	_v101_weapon_epoch += 1
	_v101_weapon_view_guard = RefCounted.new()
	_v101_autosave_observed_ms = -1
	_v101_autosave_observed_revision = -1
	save_notice = ""  # This verified whole-graph write supersedes any older storage failure.
	return {"accepted": true, "reason": &"ok"}


func _prepare_live_weapon_binding(family: StringName, diag: ValidationResult, previous: StringName) -> Callable:
	var rows: Array[TypedStatContribution] = []
	var host := session.host()
	var source := _v101_live_weapon_source
	var state := _player_state()
	var binding := V101W1BattleContent.player_spawn(_run_character_id, family, state.level(), Vector2.ZERO, rows)
	if binding != null and _W1_IDLE_POLICY.has(family) and source != null and source.actor().equals(_player):
		var token := host.prepare_weapon_rebind(_player, binding.action_definitions, binding.normal_action_id, family == previous)
		if token != null:
			return _finish_live_weapon_binding.bind(host, _player.duplicate_ref(), token, source, family, previous)
	diag.add(V101LoadoutTransaction.CODE_SCOPE, "application", "live_weapon", "The current actor cannot accept the authored weapon binding.")
	return Callable()


func _prepare_live_playtest_binding(paired: V101W2PlaytestPolicy.BoundLoadout,
		diag: ValidationResult, previous: StringName) -> Callable:
	var source := _v101_live_weapon_source
	var host := session.host()
	if paired != null and paired.actions.size() == 2 and source != null and source.actor().equals(_player):
		var normal := paired.actions[0]
		var token := host.prepare_weapon_rebind(_player, paired.actions + paired.class_actions, normal.action_id,
			paired.family == previous, paired.primary, paired.final_stats, paired.mastery, paired.resource_rule())
		if token != null:
			return _finish_live_playtest_binding.bind(host, _player.duplicate_ref(), token, source,
				normal.delivery_kind == ActionDef.PROJECTILE)
	diag.add(V101LoadoutTransaction.CODE_SCOPE, "application", "live_weapon",
		"The same actor, committed family, and paired W2 action/stats are required.")
	return Callable()


func _finish_live_playtest_binding(host: SimulationHost, actor: ActorRef, token: RefCounted,
		source: WarriorController, holds_range: bool) -> void:
	var installed := host.commit_weapon_rebind(actor, token)
	assert(installed, "A paired weapon ticket and exact previewed stats must survive the synchronous writer.")
	source.bind_typed_reach_policy(holds_range)


func _finish_live_weapon_binding(host: SimulationHost, actor: ActorRef, token: RefCounted,
		source: WarriorController, family: StringName, previous: StringName) -> void:
	var installed := host.commit_weapon_rebind(actor, token)
	assert(installed, "Prepared weapon ticket must survive the verified synchronous writer.")
	if family != previous:
		source.bind_typed_reach_policy(_W1_IDLE_POLICY[family] == &"w1_wand")


func _take_live_weapon_outcome(ending: bool) -> Dictionary:
	if _v101_live_swap.is_empty():
		return {}
	if _v101_live_swap_outcome.is_empty():
		var rejection: StringName = &"actor_unavailable" if ending else _queue_live_weapon_boundary()
		if rejection == &"":
			return {}  # Recovery was not complete; ask again on the next phase 0.
		_v101_live_swap_outcome = {"accepted": false, "reason": rejection}
	var result := _v101_live_swap_outcome
	result["command"] = _v101_live_swap.view.get("gear", {}).get("operation", &"live_weapon_swap")
	result["id"] = _v101_live_swap.id
	_v101_live_swap_outcome = {}
	_v101_live_swap.clear()
	return result


func _announce_live_weapon_swap(result: Dictionary) -> void:
	if result.is_empty():
		return
	if not result.accepted:
		action_rejected.emit(int(result.id), result.command, result.reason)
	action_completed.emit(int(result.id), result.command, bool(result.accepted), result.reason)


func unequip(slot: StringName, expected_revision: int = -1) -> Dictionary:
	if _v101 != null:
		return _v101_menu_loadout(&"unequip", slot, expected_revision)
	if app_state not in [AppState.MENU, AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"unequip", &"invalid_state")
	if app_state == AppState.MENU:
		var result: EquipmentResult = _equipment.unequip(slot)
		if not result.ok:
			return _reject(&"unequip", result.error)
		_checkpoint("equipment")
		_publish_state()
		return _accept()
	return _queue_boundary_action(&"unequip", Callable(self, "_apply_unequip").bind(slot))


func transfer_stash(item_id: StringName, deposit: bool, expected_revision: int) -> Dictionary:
	if _v101 == null:
		return _reject(&"stash", &"v101_profile_required")
	return _v101_menu_loadout(&"deposit" if deposit else &"withdraw", item_id, expected_revision)


func _v101_menu_loadout(operation: StringName, id: StringName, expected_revision: int) -> Dictionary:
	if not _require_initialized(operation):
		return _last_rejection()
	if app_state == AppState.RUNNING and _v101.uses_w2_playtest() and operation in [&"equip", &"unequip"]:
		return _request_wearable(operation, id, expected_revision)
	var diag := ValidationResult.new()
	if not _v101.menu_loadout(operation, id, expected_revision, app_state == AppState.MENU, diag):
		return _v101_rejection(operation, diag)
	save_notice = ""
	last_message = "Equipment updated"
	_publish_state()
	return _accept()


func allocate_base_attribute(attribute: StringName, character: StringName, revision: int,
		step: int = 1) -> Dictionary:
	return _run_lifecycle_command(func(): return _allocate_base_attribute(attribute, character, revision, step))


func _allocate_base_attribute(attribute: StringName, character: StringName, revision: int,
		step: int) -> Dictionary:
	const COMMAND := &"allocate_base_attribute"
	if _v101 == null or _v101_store_conflict or not _initialized:
		return _reject(COMMAND, &"not_available")
	if not _salvage_confirmation.is_empty() or _rank1_confirmation != null:
		return _reject(COMMAND, &"confirmation_pending")
	var diag := ValidationResult.new()
	var before := int(_v101.selected_row().get("unspent_attribute_points", 0))
	if not _v101.menu_allocate_attribute(attribute, character, revision, app_state == AppState.MENU, diag, step):
		return _v101_rejection(COMMAND, diag)
	save_notice = ""
	last_message = attribute_message(before - int(_v101.selected_row()["unspent_attribute_points"]))
	_publish_state()
	return _accept()


static func attribute_message(placed: int) -> String:
	return "Attribute point allocated" if placed == 1 else "%d attribute points allocated" % placed


## Skill commands (menu only): &"learn" and &"rank_up" (slot -1), &"set_slot" and
## &"clear_slot" (slot 0 to the rank's count less one; empty skill id to clear). `scope` is {character_id,
## profile_revision} of the read model the player acted on.
func skill_command(operation: StringName, skill_id: StringName, slot: int, scope: Dictionary) -> Dictionary:
	return _run_lifecycle_command(_skill_command.bind(scope,
		func(character: StringName, revision: int, diag: ValidationResult) -> bool:
			return _v101.menu_skill(operation, skill_id, slot, character, revision, app_state == AppState.MENU, diag)))


## Replaces both class slots in one menu checkpoint, using the scope captured when editing began.
func apply_skill_loadout(ordered_slots: Array, scope: Dictionary) -> Dictionary:
	return _run_lifecycle_command(_skill_command.bind(scope,
		func(character: StringName, revision: int, diag: ValidationResult) -> bool:
			return _v101.menu_skill_loadout(ordered_slots, character, revision, app_state == AppState.MENU, diag)))


func _skill_command(scope: Dictionary, command: Callable) -> Dictionary:
	const COMMAND := &"skill"
	var character: Variant = scope.get("character_id")
	var revision: Variant = scope.get("profile_revision")
	if (_v101 == null or _v101_store_conflict or not _initialized
			or not (character is String or character is StringName) or not revision is int):
		return _reject(COMMAND, &"not_available")
	if not _salvage_confirmation.is_empty() or _rank1_confirmation != null:
		return _reject(COMMAND, &"confirmation_pending")
	var diag := ValidationResult.new()
	if not command.call(StringName(character), revision, diag):
		return _v101_rejection(COMMAND, diag)
	save_notice = ""
	last_message = "Skills updated"
	_publish_state()
	return _accept()


## {class_resource: {id, amount_x100, capacity_x100}, class_slots: [{skill_id, cost_x100,
## cooldown_remaining, cooldown_total, ready}]} of the live actor, both empty without a pool.
## As for the weapon active, nothing is ready while paused or between waves.
func class_skill_status() -> Dictionary:
	var resource := {}
	var slots: Array[Dictionary] = []
	var amount := session.host().class_resource_amount(_player) if _v101 != null else -1
	if amount >= 0:
		var row := V101ClassCatalog.resource_row(_v101.selected_class())
		resource = {"id": String(row[&"resource_id"]), "amount_x100": amount,
			"capacity_x100": int(row[&"capacity_x100"])}
		var halted := _paused or director.run.phase != ConquestRun.Phase.WAVE
		for status: Dictionary in session.host().class_action_status(_player):
			var slot := status.duplicate()
			slot["ready"] = bool(slot["ready"]) and not halted
			slots.append(slot)
	return {"class_resource": resource, "class_slots": slots}


## Bounty Board commands (menu only): &"draw", &"claim", &"reroll", &"open_chest".
func bounty_command(operation: StringName, id: String, character: StringName, revision: int) -> Dictionary:
	if _v101 == null or not _initialized or app_state != AppState.MENU:
		return _reject(&"bounty", &"not_menu")
	return _run_lifecycle_command(func() -> Dictionary:
		var diag := ValidationResult.new()
		if not _v101.menu_bounty(operation, id, character, revision, true, diag):
			last_message = diag.issues[0].message if not diag.issues.is_empty() else "Bounty action failed."
			_publish_state()
			return _reject(&"bounty", &"rejected")
		_publish_state()
		return _accept())


func _v101_rejection(operation: StringName, diag: ValidationResult) -> Dictionary:
	var reason: StringName = &"profile_command_failed" if diag.is_valid() else diag.issues[0].code
	return _reject(operation, reason)


func _first_advancement_scope() -> Dictionary:
	return {"character_id": _v101.selected_id(), "profile_revision": _v101.revision(),
		"generation": session.generation(), "attempt": session.attempt_id()}


## Off the combat tick path. Only the current menu stamp may request
## a detached verified-primary status read.
func first_advancement_status(expected_scope: Dictionary) -> Dictionary:
	if not _first_advancement_menu():
		return {}
	var current := _first_advancement_scope()
	if not current.recursive_equal(expected_scope, 2):
		return {}
	var status := _v101.first_advancement_status()
	if not status.is_empty():
		status.merge(current)
	return status


## Internal menu transaction: use a new quote for one deliberate choice.
## No caller supplies Foundation, reserve policy, class stat or item state.
func request_first_advancement(character: StringName, profession: StringName, revision: int) -> Dictionary:
	return _run_lifecycle_command(_request_first_advancement.bind(character, profession, revision))


func _request_first_advancement(character: StringName, profession: StringName, revision: int) -> Dictionary:
	if not _first_advancement_menu():
		return _reject(&"request_first_advancement", &"rank1_unavailable")
	if _rank1_confirmation != null or not _salvage_confirmation.is_empty():
		return _reject(&"request_first_advancement", &"menu_confirmation_pending")
	var diag := ValidationResult.new()
	var offer := _v101.prepare_first_advancement(character, profession, revision, true, diag)
	if offer == null:
		return _v101_rejection(&"request_first_advancement", diag)
	_rank1_action_id = _next_action()
	_rank1_confirmation = offer
	return {"action_id": _rank1_action_id, "accepted": true, "reason": &"confirmation_required",
		"quote": offer.values()}


func cancel_first_advancement(action_id: int) -> void:
	if action_id > 0 and action_id == _rank1_action_id:
		_clear_first_advancement()


func confirm_first_advancement(action_id: int) -> Dictionary:
	return _run_lifecycle_command(_confirm_first_advancement.bind(action_id))


func _confirm_first_advancement(action_id: int) -> Dictionary:
	if action_id <= 0 or action_id != _rank1_action_id or _rank1_confirmation == null:
		return _reject(&"confirm_first_advancement", &"rank1_stale")
	var offer := _rank1_confirmation
	_clear_first_advancement()  # One command consumes this offer, including a refused write.
	if not _first_advancement_menu():
		return _reject(&"confirm_first_advancement", &"rank1_stale")
	var diag := ValidationResult.new()
	if not _v101.confirm_first_advancement(offer, true, diag):
		return _v101_rejection(&"confirm_first_advancement", diag)
	_select_v101_area()
	save_notice = ""
	last_message = _v101_menu_notice()
	_publish_state()
	return _accept()


## Rank II and III (V101-D95). The quote shares the first-advancement slot, so the same menu
## guards, scope clearing and `cancel_first_advancement` apply.
func request_rank_up(character: StringName, revision: int) -> Dictionary:
	return _run_lifecycle_command(_request_rank_up.bind(character, revision))


func _request_rank_up(character: StringName, revision: int) -> Dictionary:
	if not _first_advancement_menu():
		return _reject(&"request_rank_up", &"rank1_unavailable")
	if _rank1_confirmation != null or not _salvage_confirmation.is_empty():
		return _reject(&"request_rank_up", &"menu_confirmation_pending")
	var diag := ValidationResult.new()
	var offer := _v101.prepare_rank_up(character, revision, true, diag)
	if offer == null:
		return _v101_rejection(&"request_rank_up", diag)
	_rank1_action_id = _next_action()
	_rank1_confirmation = offer
	return {"action_id": _rank1_action_id, "accepted": true, "reason": &"confirmation_required",
		"quote": offer.values()}


func confirm_rank_up(action_id: int) -> Dictionary:
	return _run_lifecycle_command(_confirm_rank_up.bind(action_id))


func _confirm_rank_up(action_id: int) -> Dictionary:
	if action_id <= 0 or action_id != _rank1_action_id or _rank1_confirmation == null:
		return _reject(&"confirm_rank_up", &"rank_up_stale")
	var offer := _rank1_confirmation
	_clear_first_advancement()  # One command consumes this offer, including a refused write.
	if not _first_advancement_menu():
		return _reject(&"confirm_rank_up", &"rank_up_stale")
	var diag := ValidationResult.new()
	if not _v101.confirm_rank_up(offer, true, diag):
		return _v101_rejection(&"confirm_rank_up", diag)
	_select_v101_area()
	save_notice = ""
	last_message = _v101_menu_notice()
	_publish_state()
	return _accept()


func _first_advancement_menu() -> bool:
	return (_v101 != null and _initialized and not _v101_store_conflict and _v101.uses_reward_playtest_rank1()
		and app_state == AppState.MENU and not _paused and not _pending_checkpoint
		and not session.is_running() and _player.is_none() and _run_character_id == &""
		and session.host().is_quiescent())


func _clear_first_advancement() -> void:
	_rank1_confirmation = null
	_rank1_action_id = 0


## Read-only quote for the shown item of the selected V2 character's unequipped Pack. In the menu
## the revision must match exactly. In a run it moves with every kill, so the scope there is the
## running character and attempt, and the item still in that Pack.
func codex_command(operation: StringName, value: String, character: StringName, revision: int) -> bool:
	if operation == &"filter" and value == "off" and app_state in [AppState.RUNNING, AppState.PAUSED]:
		if _v101 == null or _external_checkpoint_busy():
			return false
		return _v101.disable_run_filter(character, revision, ValidationResult.new())
	if _v101 == null or app_state != AppState.MENU or session.is_running() or _external_checkpoint_busy():
		return false
	return _v101.codex_command(operation, value, character, revision, ValidationResult.new())


func gear_quote(id: StringName) -> Dictionary:
	if _v101 == null or app_state != AppState.MENU or session.is_running() or _external_checkpoint_busy():
		return {}
	return _v101.gear_quote(id)


func commit_gear(quote: Dictionary, operation: StringName) -> bool:
	if _v101 == null or app_state != AppState.MENU or session.is_running() or _external_checkpoint_busy() \
			or not _salvage_confirmation.is_empty() or _rank1_confirmation != null:
		return false
	var diag := ValidationResult.new()
	var ok := _v101.commit_gear(quote, operation, diag)
	if not ok:
		last_message = "Gear unchanged. Refresh the quote and try again." if diag.is_valid() else diag.summary()
	return ok


func quote_pack_salvage(id: StringName, character: StringName, revision: int) -> Dictionary:
	if not _salvage_scope_matches(id, character, revision):
		return {}
	var owned := _v101.item(id)
	if owned == null:
		return {}
	var payout := _SalvagePayouts.for_quality(owned.quality_id())
	if payout.x <= 0 or payout.y <= 0:
		return {}
	return {"item_id": id, "character_id": character, "revision": revision,
		"template_id": String(owned.template_id()), "quality_id": String(owned.quality_id()),
		"gold": payout.x, "cogs": payout.y, "keep_weapon": _v101.protects_last_weapon(id),
		"level": owned.enhancement, "locked": owned.locked,
		"needs_confirmation": owned.enhancement > 0 or owned.quality_id() != &"bronze"}


func request_pack_salvage(id: StringName, character: StringName, revision: int) -> Dictionary:
	if _external_checkpoint_busy():
		return {"action_id": 0, "accepted": false, "reason": &"run_transition_busy"}
	var quote := quote_pack_salvage(id, character, revision)
	var refusal := _salvage_refusal(quote)
	if refusal != &"":
		return _reject(&"request_pack_salvage", refusal)
	var token := _next_action()
	quote["action_id"] = token
	_salvage_confirmation = quote.duplicate()
	_salvage_confirmation["in_run"] = _in_run()
	_salvage_confirmation["attempt_id"] = session.attempt_id()
	return {"action_id": token, "accepted": true, "reason": &"confirmation_required",
		"quote": quote.duplicate(true)}


func cancel_pack_salvage(action_id: int) -> void:
	if action_id > 0 and action_id == _salvage_confirmation.get("action_id", -1):
		_salvage_confirmation.clear()


func confirm_pack_salvage(action_id: int) -> Dictionary:
	return _run_lifecycle_command(func(): return _confirm_pack_salvage(action_id))


func _confirm_pack_salvage(action_id: int) -> Dictionary:
	if action_id <= 0 or action_id != _salvage_confirmation.get("action_id", -1):
		return _reject(&"confirm_pack_salvage", &"salvage_stale")
	var confirmation := _salvage_confirmation
	_salvage_confirmation = {}
	if not _salvage_confirmation_matches(confirmation):
		return _reject(&"confirm_pack_salvage", &"salvage_stale")
	var id: StringName = confirmation["item_id"]
	if _is_pending_swap_item(id):
		return _reject(&"confirm_pack_salvage", &"weapon_swap_pending")
	var failure := _salvage(id, confirmation["character_id"], confirmation["revision"])
	if failure != &"":
		return _reject(&"confirm_pack_salvage", failure)
	return _accept()


## One click, Bronze only; every other quality goes through request and confirm.
func salvage_pack_now(id: StringName, character: StringName, revision: int) -> Dictionary:
	if _external_checkpoint_busy():
		return {"accepted": false, "reason": &"run_transition_busy", "gold": 0, "cogs": 0}
	return _run_lifecycle_command(_salvage_pack_now.bind(id, character, revision))


func _salvage_pack_now(id: StringName, character: StringName, revision: int) -> Dictionary:
	var quote := quote_pack_salvage(id, character, revision)
	var reason := _salvage_refusal(quote)
	if reason == &"" and quote["needs_confirmation"]:
		reason = &"confirmation_required"
	if reason == &"":
		reason = _salvage(id, character, revision)
	if reason != &"":
		_reject(&"salvage_pack_now", reason)
		return {"accepted": false, "reason": reason, "gold": 0, "cogs": 0}
	return {"accepted": true, "reason": &"ok", "gold": quote["gold"], "cogs": quote["cogs"]}


func _salvage_refusal(quote: Dictionary) -> StringName:
	if quote.is_empty():
		return &"salvage_stale"
	if quote.get("locked", false):
		return &"item_locked"
	if quote["keep_weapon"]:
		return V101ProfileRuntime.CODE_LAST_PLAYABLE_WEAPON
	if not _salvage_confirmation.is_empty() or _rank1_confirmation != null:
		return &"salvage_pending"
	if _is_pending_swap_item(quote["item_id"]):
		return &"weapon_swap_pending"
	return &""


## Commits an already scoped salvage: durable in the menu, in memory during a run.
## Returns the refusal reason, or empty after publishing the new state.
func _salvage(id: StringName, character: StringName, revision: int) -> StringName:
	var diag := ValidationResult.new()
	var in_run := _in_run()
	var done := _v101.run_salvage_pack(id, character, diag) if in_run \
		else _v101.menu_salvage_pack(id, character, revision, app_state == AppState.MENU, diag)
	if not done:
		for issue: ValidationIssue in diag.issues:
			if issue.code == V101ProfileRuntime.CODE_LAST_PLAYABLE_WEAPON:
				return issue.code
			if issue.field_path.begins_with("salvage.wallet"):
				return &"salvage_wallet_limit"
		return &"salvage_not_saved"
	if not in_run:
		save_notice = "" # Only a completed write supersedes an older storage failure.
	last_message = "Item salvaged"
	_publish_state()
	return &""


func _salvage_scope_matches(id: StringName, character: StringName, revision: int) -> bool:
	if _v101 == null or not _initialized or _v101_store_conflict or not _v101.has_selected_playable() \
			or character != _v101.selected_id() or not _v101.inventory_ids().has(id):
		return false
	return _run_item_scope() if _in_run() else app_state == AppState.MENU and revision == _v101.revision()


func _salvage_confirmation_matches(confirmation: Dictionary) -> bool:
	if confirmation["in_run"] != _in_run() \
			or (confirmation["in_run"] and confirmation["attempt_id"] != session.attempt_id()):
		return false
	return _salvage_scope_matches(confirmation["item_id"], confirmation["character_id"], confirmation["revision"])


func _in_run() -> bool:
	return app_state in [AppState.RUNNING, AppState.PAUSED]


func _run_item_scope() -> bool:
	return (_v101 != null and _initialized and not _v101_store_conflict and _in_run()
		and session.is_running() and _run_character_id != &"" and _run_character_id == _v101.selected_id())


## The requested weapon of a swap that has not been applied yet stays in the Pack.
func _is_pending_swap_item(id: StringName) -> bool:
	return _live_weapon_id(_v101_live_swap.get("view", {}), "incoming") == id


## Floor loot (run only): the item is minted now, into the running character's Pack.
func pick_up_floor_loot(floor_id: int) -> Dictionary:
	if _external_checkpoint_busy():
		return {"accepted": false, "reason": &"invalid_state", "item_instance_id": ""}
	return _run_lifecycle_command(_pick_up_floor_loot.bind(floor_id))


func _pick_up_floor_loot(floor_id: int) -> Dictionary:
	var wanted: Array[int] = [floor_id]
	var picked := _pick_up(&"pick_up_floor_loot", wanted)
	var ids: Array[String] = picked.item_ids
	return {"accepted": not ids.is_empty(), "reason": picked.reason,
		"item_instance_id": "" if ids.is_empty() else ids[0]}


## Oldest first until the Pack is full.
func pick_up_all_floor_loot() -> Dictionary:
	if _external_checkpoint_busy():
		return {"accepted": false, "reason": &"invalid_state", "picked": 0,
			"left": 0 if _v101 == null else _v101.floor_loot_rows().size()}
	return _run_lifecycle_command(_pick_up_all_floor_loot)


func _pick_up_all_floor_loot() -> Dictionary:
	var wanted: Array[int] = []
	if _v101 != null:
		for row: Dictionary in _v101.floor_loot_rows():
			wanted.append(row["floor_id"])
	var picked := _pick_up(&"pick_up_all_floor_loot", wanted)
	var ids: Array[String] = picked.item_ids
	return {"accepted": not ids.is_empty(), "reason": picked.reason, "picked": ids.size(),
		"left": 0 if _v101 == null else _v101.floor_loot_rows().size()}


func _pick_up(command: StringName, floor_ids: Array[int]) -> Dictionary:
	var result := {"reason": &"invalid_state", "item_ids": [] as Array[String]}
	if _rift == null and _run_item_scope():
		result = _v101.pick_up_floor_loot(floor_ids, ValidationResult.new())
	if result.reason != &"ok":
		_reject(command, result.reason)
		return result
	_publish_state()
	return result


func discard(item_instance_id: String) -> Dictionary:
	if _v101 != null:
		return _reject(&"discard", &"not_available")
	if app_state not in [AppState.MENU, AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"discard", &"invalid_state")
	if _equipment.is_equipped(item_instance_id):
		return _reject(&"discard", &"item_equipped")
	if not _inventory.has_item(item_instance_id):
		return _reject(&"discard", &"unknown_item")
	var id: int = _next_action()
	_discard_confirmation = {"action_id": id, "item_instance_id": item_instance_id}
	return {"action_id": id, "accepted": true, "reason": &"confirmation_required"}


func confirm_discard(action_id: int) -> Dictionary:
	if app_state not in [AppState.MENU, AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"confirm_discard", &"invalid_state")
	if _discard_confirmation.is_empty() or int(_discard_confirmation.action_id) != action_id:
		return _reject(&"confirm_discard", &"obsolete_action")
	var item_id: String = String(_discard_confirmation.item_instance_id)
	_discard_confirmation.clear()
	if app_state in [AppState.RUNNING, AppState.PAUSED]:
		return _queue_boundary_action(&"confirm_discard", Callable(self, "_apply_discard").bind(item_id))
	var result: InventoryDiscardResult = _inventory.discard(item_id, _equipment.equipped_query())
	if not result.ok:
		return _reject(&"confirm_discard", result.error)
	_checkpoint("equipment")
	_publish_state()
	return _accept()


func cancel_discard(action_id: int) -> Dictionary:
	if _discard_confirmation.is_empty() or int(_discard_confirmation.action_id) != action_id:
		return _reject(&"cancel_discard", &"obsolete_action")
	_discard_confirmation.clear()
	return _accept()


func take_away_summary() -> Dictionary:
	if _v101 == null or _v101.offline == null:
		return {}
	var report := _v101.offline.summary
	_v101.offline.summary = {}
	return report


func suspend_away() -> bool:
	return _v101 != null and _v101.offline != null and _initialized and not _external_checkpoint_busy() \
		and _checkpoint("suspend").succeeded()


func resume_away() -> bool:
	if _v101 == null or _v101.offline == null or _v101.offline.suspended_ms < 0:
		return true
	var live := session.host().actor_state(_player) if session.is_running() else null
	if not _v101.settle_away(_v101.revision(), ValidationResult.new(), live):
		return false
	_publish_state()
	return true


func request_quit_checkpoint() -> SaveResult:
	if _external_checkpoint_busy():
		return _busy_checkpoint_result()
	var frame: int = Engine.get_process_frames()
	if _quit_checkpoint_frame == frame and _quit_checkpoint_result != null:
		return _quit_checkpoint_result
	_quit_checkpoint_frame = frame
	_quit_checkpoint_result = _checkpoint("quit")
	if not _quit_checkpoint_result.succeeded():
		last_message = save_notice
		_publish_state()
	return _quit_checkpoint_result


func request_focus_checkpoint() -> SaveResult:
	if _external_checkpoint_busy():
		return _busy_checkpoint_result()
	return _checkpoint("focus")


func step() -> StepResult:
	if app_state != AppState.RUNNING:
		return null
	return session.step()


func _start_attempt(run_seed: int, attempt_id: int, is_retry: bool, plan: Dictionary = {}) -> bool:
	var diagnostics := ValidationResult.new()
	_stop_session()
	_reward_ledger = RewardEntitlementLedger.new()
	_exp_ledger = ExpLedger.new()
	_last_conquest_event_attempt = -1
	_last_conquest_event_id = 0
	if _rift != null:
		_run_area = _rift
	else:
		_loot_rng.seed = hash("%d|%d|loot" % [run_seed, attempt_id])
	if not is_retry and _rift == null:
		_run_area = _world_selection.run_content() if _uses_areas() else null
	var enemy_builder: Callable = V101W1BattleContent.enemy_spawn if _v101 != null else Callable()
	if _run_area != null:
		enemy_builder = _run_area.enemy_builder
	var initial: bool = session.start(attempt_id, run_seed, diagnostics,
		_character_id(selected_class_id), enemy_builder)
	if not initial:
		return _abort_attempt_start()
	session.clock().set_manual_pause(false)
	_paused = false
	var spawn: ActorSpawn
	var controller_policy: StringName = selected_class_id
	var paired: V101W2PlaytestPolicy.BoundLoadout
	if _v101 != null:
		var level := int(_v101.selected_row().get("level", 1))
		if _v101.uses_w2_playtest():
			paired = _v101.playtest_binding(diagnostics, session.attempt_id() if _rift == null else -1)
			if paired != null:
				spawn = paired.player_spawn(_v101.selected_id(), level, arena_definition.player_start)
				controller_policy = &"w1_wand" if paired.actions[0].delivery_kind == ActionDef.PROJECTILE else &"warrior"
		else:
			var family := _v101.weapon_family()
			controller_policy = _W1_IDLE_POLICY.get(family, &"")
			var rows := _v101.contributions(diagnostics)
			spawn = V101W1BattleContent.player_spawn(_v101.selected_id(), family, level, arena_definition.player_start, rows)
	else:
		spawn = ActorSpawn.from_fixture(selected_class_id, Combatant.Team.PLAYER,
			arena_definition.player_start, _progression.level)
		if spawn != null:
			spawn.character_id = _character_id(selected_class_id)
			spawn.contributions = _equipment.contributions()
	if spawn == null or not diagnostics.is_valid():
		return _abort_attempt_start()
	_run_character_id = spawn.character_id
	_player = session.register_player(spawn, null, diagnostics)
	if _player.is_none() or (paired != null and not paired.register_class_pool(session.host(), _player,
			StringName(_v101.selected_row().get("rank_id", "")))):
		return _abort_attempt_start()
	if not _player_source_factory.is_valid():
		return _abort_attempt_start()
	var candidate: Variant = _player_source_factory.call(controller_policy, _player.duplicate_ref(), diagnostics)
	if not candidate is IntentSource or not diagnostics.is_valid():
		return _abort_attempt_start()
	if not session.bind_player_source(candidate as IntentSource):
		return _abort_attempt_start()
	if _v101 != null:
		_v101_live_weapon_source = candidate as WarriorController
		_v101_weapon_view_guard = RefCounted.new()
	if _rift == null and not is_retry and run_area_binder.is_valid():
		run_area_binder.call(director, _world_selection.active_area_id)
	_skip_retry_sample = is_retry
	if _rift != null:
		director.configure_area(_rift)
		director.begin(_player, run_seed)
	elif is_retry:
		if not _world_selection.retry(director, _player):
			return _abort_attempt_start()
	elif _run_area != null:
		# The one entry for any area: it runs the area's data and binds the run for its clears.
		if not _world_selection.launch(director, _player, run_seed, int(plan.get("wave", 0))):
			return _abort_attempt_start()
	else:
		if _world_selection.active_run_mode == WorldSelectionService.RunMode.FARM:
			director.start_farm(_player, run_seed)
		else:
			var row := _character_record(selected_class_id)
			var progress: Dictionary = row.get("world_progress", {}) if _v101 != null else row
			if plan.is_empty():
				director.begin(_player, run_seed, int(progress.get("next_wave", 1)), WaveFixture.FINAL_WAVE)
			else:
				director.begin(_player, run_seed, int(plan["wave"]), int(plan["final_wave"]))
	# begin()/retry() may synchronously fail while opening the first spawn scope.
	if director.is_failed() or not session.is_running():
		return _abort_attempt_start()
	if _rift == null and _v101 != null and _running_area_id() != _floor_area_id:
		_v101.clear_floor_loot()
		_floor_area_id = _running_area_id()
	if _v101 != null and _v101.uses_w2_playtest():
		# Owner decision 2026-12-19: the equipped weapon active casts itself when ready. The decision
		# lives in the host's phase-1 tail; this gate only reads the deterministic run phase.
		var saved_rules: Dictionary = _v101.selected_row().tactical_rules
		var tactics: Tactics
		if saved_rules.has("auto"):
			tactics = Tactics.new(saved_rules)
			_tactics[_run_character_id] = tactics
			if _v101_live_weapon_source != null:
				_v101_live_weapon_source.tactics = tactics
		session.host().set_weapon_active_autocast(_player, _w2_autocast_gate, tactics)
	if combat_events_resolved.has_connections():
		_visual_projection.prime(session.snapshot())
	return true


## Abort only construction, not the durable reservation or failed run's wave/cycle.
## All partially attached controllers, actors, spawns and clocks are discarded.
func _abort_attempt_start() -> bool:
	_stop_session()
	_pending_checkpoint = false
	return false

func _begin_metrics(continuation: bool) -> void:
	if _v101 != null and _v101.uses_w2_reward_playtest():
		_farm_metrics.begin(_run_character_id, session.generation(), session.attempt_id(),
			continuation, Time.get_ticks_msec(), 0 if _rift == null else _rift.serial)


func _observe_metrics_step(result: StepResult) -> void:
	if _v101 == null or not _v101.uses_w2_reward_playtest() or not result.ran \
			or session.host().is_quiescent() or result.tick + 1 != session.host().tick():
		return
	var dead := {}
	var kills := 0
	var deaths := 0
	for event: SimEvent in result.events:
		if event == null or event.actor == null or event.actor.is_none() or event.type != SimEvent.ACTOR_DIED \
				or event.character_id != result.character_id or event.tick != result.tick \
				or event.attempt_id != result.attempt_id or event.actor.generation != result.generation \
				or dead.has(event.actor.actor_id):
			continue
		dead[event.actor.actor_id] = true
		if event.actor.equals(_player):
			deaths += 1
		elif not session.spawner().spawn_id_of(event.actor).is_empty():
			kills += 1
	_farm_metrics.observe_step(result, kills, deaths)


func _on_phase5_pre_spawn(result: StepResult) -> void:
	if result == null or result.generation != session.generation() or result.attempt_id != session.attempt_id() or result.character_id != _run_character_id or _run_character_id != _character_id(selected_class_id):
		return
	_observe_metrics_step(result)
	if director.run.phase != ConquestRun.Phase.WAVE:
		return
	if _v101 != null:
		director.regenerate_player_if_due(V101W1BattleContent.BASE_HP_REGEN_PER_60_WAVE_TICKS)
		if _rift != null or not _v101.has_reward_pilot() or not result.events.any(func(event: SimEvent) -> bool:
			return event.type == SimEvent.ACTOR_DIED and not event.actor.equals(_player)):
			return
		var diag := ValidationResult.new()
		var awards: LevelingTable = leveling_table if _run_area == null else _run_area.leveling_table
		for reward: Dictionary in _v101.apply_conquest_rewards(result, director, _player, awards, _loot_rng, diag):
			if director.run.farm and _v101.offline != null:
				_v101.offline.credit(reward)
			reward.merge({"type": "enemy_reward", "attempt_id": result.attempt_id,
				"session_generation": result.generation, "character_id": String(result.character_id),
				"exp_scale": ProgressionRecord.POINTS_X100_SCALE}, true)
			_publish_event(reward)
		if not diag.is_valid():
			if _v101.offline != null:
				_v101.offline.interrupt()
			last_message = "Reward rejected: %s" % diag.summary()
		return
	director.regenerate_player_if_due(FixtureCombatTables.player_regen_per_60_ticks(selected_class_id))
	var level_changed: bool = false
	for event: SimEvent in result.events:
		if event.attempt_id != session.attempt_id() or event.actor.generation != result.generation or event.type != SimEvent.ACTOR_DIED or event.actor.equals(_player):
			continue
		var metadata: Dictionary = director.reward_metadata(event.actor)
		if metadata.is_empty() or int(metadata.get("attempt_id", -1)) != session.attempt_id():
			continue
		var spawn_id: StringName = metadata.spawn_id
		var expected_spawn_prefix: String = "w%dc%d" % [director.run.wave, director.run.cycle]
		if not String(spawn_id).begins_with(expected_spawn_prefix):
			continue
		var key: RewardEntitlementKey = RewardEntitlementKey.create(_character_id(selected_class_id), session.attempt_id(), spawn_id)
		var actor_id: StringName = StringName(metadata.profile_id)
		var wave: int = int(metadata.scale_wave)
		var exp: ExpAwardResult = LevelingService.award_kill(_progression, _exp_ledger, leveling_table, _character_id(selected_class_id), session.attempt_id(), spawn_id, actor_id, wave)
		var delivery: LootDelivery = LootDelivery.deliver_boss(_reward_ledger, key, loot_roller, _inventory, _loot_rng) if actor_id == &"hollow_warden" else LootDelivery.deliver_normal(_reward_ledger, key, loot_roller, _inventory, actor_id, wave, director.run.farm, _loot_rng)
		if exp.accepted and not exp.duplicate and exp.levels_gained > 0:
			level_changed = true
		if delivery.status == LootDelivery.STATUS_ADMITTED:
			last_message = "Found %s" % delivery.roll.template_id
		elif delivery.status == LootDelivery.STATUS_REJECTED:
			last_message = "Inventory full; loot lost"
		var loot_template_id: String = ""
		if delivery.roll != null and delivery.roll.is_ok() and delivery.roll.dropped:
			loot_template_id = String(delivery.roll.template_id)
		_publish_event({"type": "enemy_reward", "attempt_id": session.attempt_id(), "session_generation": result.generation, "character_id": String(_run_character_id), "spawn_id": String(spawn_id), "exp": exp.amount, "loot_status": delivery.status, "loot_template_id": loot_template_id})
	if level_changed:
		var live_state: ActorCombatState = _player_state()
		if live_state != null:
			LevelingService.reconcile_stats(_progression, live_state, _equipment.contributions())


func _on_stepped(result: StepResult) -> void:
	if result == null or result.generation != session.generation() or result.attempt_id != session.attempt_id() or result.character_id != _run_character_id or _run_character_id != _character_id(selected_class_id):
		return
	var checkpoint_processed: bool = _pending_checkpoint
	var newly_failed := director.is_failed()
	if _rift != null:
		if newly_failed:
			_end_rift("Void Rift ended. Return to Void Threshold Farm.")
			return
		if director.run.phase == ConquestRun.Phase.INTERMISSION and director.run.intermission_left == 120:
			if not _settle_rift_floor():
				return
			checkpoint_processed = true
		elif director.run.wave_tick == 0:
			checkpoint_processed = true
	elif loop != null:
		loop.on_step(newly_failed, director.run, result.generation)
	if newly_failed:
		_farm_pack_hold_revision = -1
		app_state = AppState.FAILED
		_discard_confirmation.clear()
		last_message = RUN_FAILED_LINE if _v101 != null else "Run failed. Retry or Leave."
		_pending_checkpoint = true
	elif _farm_pack_hold_revision >= 0:
		_set_manual_pause(true)
	if _pending_checkpoint:
		_pending_checkpoint = false
		var saved := _checkpoint("step_boundary")
		if _v101 != null and app_state == AppState.FAILED:
			_v101_death_checkpoint_failed = not saved.succeeded()
		elif loop != null and not saved.succeeded() and loop.state.checkpoint_after_clear:
			loop.checkpoint_failed()
	var state_requires_refresh: bool = app_state == AppState.FAILED or checkpoint_processed
	for event: SimEvent in result.events:
		if event.type == SimEvent.ACTOR_DIED:
			state_requires_refresh = true
	var terminal := director.is_failed()
	var visual_events: Array[Dictionary] = []
	if terminal:
		visual_events = _prepare_visual_events(result, true)
		session.stop()
		director.detach()
		_v101_live_weapon_source = null
		_v101_weapon_view_guard = null
	var weapon_outcome := _take_live_weapon_outcome(terminal)
	if not weapon_outcome.is_empty() and not terminal:
		last_message = ("Weapon swapped." if weapon_outcome.accepted else "Weapon swap failed. Try again.")
	if state_requires_refresh or not weapon_outcome.is_empty():
		_publish_state()
	_announce_live_weapon_swap(weapon_outcome)
	var resolved_snapshot: SimulationSnapshot
	if simulation_advanced.has_connections() or (not terminal and combat_events_resolved.has_connections()):
		resolved_snapshot = session.snapshot(simulation_advanced.has_connections())
	if not terminal:
		visual_events = _prepare_visual_events(result, false, resolved_snapshot)
	if simulation_advanced.has_connections():
		simulation_advanced.emit(resolved_snapshot)
	for event: SimEvent in result.events:
		if event.type == SimEvent.ATTACK_HIT and event.attempt_id == session.attempt_id() and event.actor.generation == result.generation:
			combat_action_requested.emit(event.actor.duplicate_ref())
	run_progressed.emit(director.run.tick, director.run.wave, director.run.cycle, _run_phase_name(), director.run.intermission_left)
	# Legacy signals retain their ordering. Terminal rows own their anchors after cleanup.
	if not visual_events.is_empty() and _matches_visual_attempt(result):
		combat_events_resolved.emit(visual_events)


func _matches_visual_attempt(result: StepResult) -> bool:
	return result.generation == session.generation() and result.attempt_id == session.attempt_id() and result.character_id == _run_character_id


func _prepare_visual_events(result: StepResult, terminal: bool, snapshot: SimulationSnapshot = null) -> Array[Dictionary]:
	if not combat_events_resolved.has_connections():
		_visual_projection.clear_positions()
		return []
	if not _matches_visual_attempt(result):
		return []
	return _visual_projection.prepare(result, terminal, session.snapshot() if snapshot == null else snapshot)

# Compatibility for existing headless evidence fixtures. New consumers use the projector.
static func _resolved_visual_events(result: StepResult, positions: Dictionary = {}, previous_positions: Dictionary = {}) -> Array[Dictionary]:
	return CombatVisualProjection.resolved_events(result, positions, previous_positions)

func _on_conquest_event(event: ConquestEvent) -> void:
	if _rift != null or event == null:
		return
	if event.session_generation != session.generation() or event.character_id != _run_character_id or event.character_id != _character_id(selected_class_id) or event.attempt_id != session.attempt_id() or event.attempt_id != director.run.attempt_id or _run_character_id != _character_id(selected_class_id):
		return
	if event.wave != director.run.wave or event.cycle != director.run.cycle:
		return
	match event.type:
		ConquestEvent.WAVE_STARTED:
			if director.run.phase != ConquestRun.Phase.WAVE:
				return
		ConquestEvent.WAVE_COMPLETED, ConquestEvent.CONQUEST_COMPLETED:
			if director.run.phase != ConquestRun.Phase.INTERMISSION:
				return
		ConquestEvent.RUN_FAILED:
			if director.run.phase != ConquestRun.Phase.FAILED:
				return
		ConquestEvent.BOSS_ENRAGED:
			if not director.run.enraged:
				return
	if _last_conquest_event_attempt != event.attempt_id:
		_last_conquest_event_attempt = event.attempt_id
		_last_conquest_event_id = 0
	if event.event_id <= _last_conquest_event_id:
		return
	_last_conquest_event_id = event.event_id
	_publish_event({"type": String(event.type), "attempt_id": event.attempt_id, "session_generation": event.session_generation, "character_id": String(event.character_id), "event_id": event.event_id, "tick": event.tick, "wave": event.wave, "cycle": event.cycle, "identity": String(event.identity)})
	if loop != null and event.type in [ConquestEvent.WAVE_COMPLETED, ConquestEvent.CONQUEST_COMPLETED]:
		loop.observe(event.type, event.wave, director.run.farm)
	if _v101 != null:
		if event.type == ConquestEvent.WAVE_STARTED and _v101.offline != null:
			if director.run.farm and _v101.farm_started(_running_area_id(), event, _skip_retry_sample):
				_pending_checkpoint = true
			_skip_retry_sample = false
		if event.type == ConquestEvent.RUN_FAILED:
			if _v101.offline != null:
				_v101.offline.interrupt()
			_v101.note_run_death()
		elif event.type == ConquestEvent.WAVE_COMPLETED and director.run.farm:
			if _v101.offline != null:
				_v101.offline.complete(event.attempt_id, event.cycle, event.tick)
			_v101.note_farm_cycle(_running_area_id(), director.run.wave_tick)
		if _uses_areas() and event.type == ConquestEvent.WAVE_COMPLETED and not director.run.farm:
			_record_run_event(event) # The boss wave is refused here and recorded by its conquest.
		if _v101.has_reward_pilot() and event.type == ConquestEvent.WAVE_COMPLETED:
			if not director.run.farm:
				_v101.note_conquest_completion(event.attempt_id, event.wave, [], _running_area_id())
			_v101.note_retired_reward_scope(event, director)
			_pending_checkpoint = true
			if (_stop_on_full_pack and director.run.farm
					and _v101.inventory_ids().size() >= V101ProfileItems.PACK_CAPACITY):
				_farm_pack_hold_revision = _v101.revision()
		elif (_v101.has_reward_pilot() and event.type == ConquestEvent.CONQUEST_COMPLETED
				and director.run.conquered() and director.run.is_boss_wave()
				and _record_run_event(event) == WorldSelectionService.Result.OK):
			var bonus := _v101.note_conquest_completion(event.attempt_id, event.wave,
				_world_state.snapshot(), _running_area_id())
			_farm_metrics.first_clear(bonus)
			if bonus != Vector2i.ZERO:
				last_message = "First clear: +%d gold, +%d cogs." % [bonus.x, bonus.y]
			_v101.note_retired_reward_scope(event, director)
			_pending_checkpoint = true
		elif event.type == ConquestEvent.RUN_FAILED:
			_v101.note_retired_reward_scope(event, director)
			_pending_checkpoint = true
		return
	if event.type == ConquestEvent.WAVE_COMPLETED:
		var row: Dictionary = _character_record(selected_class_id)
		if not director.run.farm:
			row["next_wave"] = mini(WaveFixture.FINAL_WAVE, event.wave + 1) if event.wave < WaveFixture.FINAL_WAVE else WaveFixture.FINAL_WAVE
		_pending_checkpoint = true
	elif event.type == ConquestEvent.WAVE_STARTED:
		_reward_ledger = RewardEntitlementLedger.new()
		_exp_ledger = ExpLedger.new()
	elif event.type == ConquestEvent.CONQUEST_COMPLETED:
		if not director.run.conquered() or not director.run.is_boss_wave():
			return
		var accepted: WorldSelectionService.Result = _world_selection.consume_conquest_completed(event)
		if accepted != WorldSelectionService.Result.OK:
			return
		var row: Dictionary = _character_record(selected_class_id)
		row["conquest_complete"] = true
		row["area_unlocks"] = _world_state.snapshot().map(func(id: StringName) -> String: return String(id))
		last_message = "Area conquered, area_02 unlocked (Coming soon)"
		_pending_checkpoint = true
	elif event.type == ConquestEvent.BOSS_ENRAGED:
		last_message = "The Hollow Warden ENRAGES!"
	elif event.type == ConquestEvent.RUN_FAILED:
		_pending_checkpoint = true


## The area route records clears against the current level, which may open the next area.
func _record_run_event(event: ConquestEvent) -> WorldSelectionService.Result:
	if not _uses_areas():
		return _world_selection.consume_conquest_completed(event)
	return _world_selection.record(event, int(_v101.selected_row().get("level", 1)))


func _running_area_id() -> StringName:
	return selected_area_id if _run_area == null else _run_area.area.id


func _uses_areas() -> bool:
	return _v101 != null and world_catalog is AreaCatalog


func _select_character_runtime(class_id: StringName) -> void:
	var char_id: StringName = _character_id(class_id)
	var row: Dictionary = _character_record(class_id)
	if row.is_empty():
		_progression = ProgressionRecord.new_character()
		_inventory = Inventory.create(char_id, item_catalog)
		_equipment = Equipment.create(_inventory, item_catalog, char_id)
		_world_state = WorldProgressionState.initial()
	else:
		_progression = ProgressionRecord.create(int(row.level), int(row.exp))
		_inventory = Inventory.create(char_id, item_catalog)
		_inventory.restore({"inventory": row.inventory, "item_counter": int(row.item_counter)})
		_equipment = Equipment.create(_inventory, item_catalog, char_id)
		var restored: EquipmentRestoreResult = _equipment.restore({"equipment": row.equipment})
		if not restored.dropped_slots.is_empty():
			save_notice = "Invalid equipment entries were dropped"
		var ids: Array[StringName] = []
		for id: Variant in row.area_unlocks:
			ids.append(StringName(id))
		_world_state = WorldProgressionState.from_snapshot(ids, world_catalog)
		if _world_state == null:
			_world_state = WorldProgressionState.initial()
	_world_selection = WorldSelectionService.new(world_catalog, _world_state)
	selected_area_id = &"area_01"
	if not _world_selection.select(selected_area_id) == WorldSelectionService.Result.OK:
		selected_area_id = &"area_01"


func _select_v101_area() -> void:
	var show_world := _v101.has_selected_playable()
	var world: Dictionary = _v101.selected_row().get("world_progress", {}) if show_world else {}
	var ids: Array[StringName] = []
	for id: Variant in world.get("area_unlocks", ["area_01"]):
		ids.append(StringName(id))
	_world_state = WorldProgressionState.from_snapshot(ids, world_catalog)
	if _world_state == null:
		_world_state = WorldProgressionState.initial()
	_world_selection = WorldSelectionService.new(world_catalog, _world_state)
	selected_area_id = &"area_01"
	if _uses_areas() and show_world:
		_select_run_area(selected_area_id) # Stored area rows and level, not the Area 01 view.
	else:
		_world_selection.select(selected_area_id)
	if loop != null:
		loop.reset()
		if loop.active():
			# A stored area that cannot run (an upgraded profile) resolves without rewriting unlocks.
			var resumed := loop.resume_area()
			if _select_run_area(resumed) == WorldSelectionService.Result.OK:
				selected_area_id = resumed


## Selection for a hosted loop. AreaCatalog gates use saved boss clears, level and rank.
func _select_run_area(area: StringName) -> WorldSelectionService.Result:
	if _uses_areas() and _v101.has_selected_playable():
		var stored := WorldSelectionService.state_from_block(_v101.loop_world(), world_catalog)
		if stored == null:
			return WorldSelectionService.Result.INVALID_CATALOG # Fail closed: run nothing.
		_world_state = stored
		_world_selection = WorldSelectionService.new(world_catalog, _world_state)
		var character := _v101.selected_row()
		_world_selection.set_character_progress(int(character.get("level", 1)),
			StringName(character.get("rank_id", "base")))
	return _world_selection.select(area)


func _v101_menu_notice() -> String:
	if not _v101.has_selected_playable():
		return "Select an existing Base character." if not _v101.menu_projection()["available_characters"].is_empty() else "No playable Base character. Profile preserved."
	if _v101.uses_w2_playtest():
		if _v101.weapon_family() != &"":
			return ""
		return "Open Pack and equip a supplied Base trial weapon." if _v101.has_selected_base() \
			else "Open Pack and equip your class trial weapon."
	return "Open Pack and equip a Sword or Wand." if not _v101.can_start_conquest() else ""


func _character_record(class_id: StringName) -> Dictionary:
	if _v101 != null:
		return _v101.selected_row()
	return _profile.get("characters", {}).get(String(_character_id(class_id)), {})


func _new_character(class_id: StringName) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return {"class_id": String(class_id), "level": 1, "exp": 0, "next_wave": 1, "conquest_complete": false, "area_unlocks": ["area_01"], "inventory": [], "equipment": {}, "item_counter": 0, "attempt_counter": 0, "run_seed": rng.randi()}


func _character_id(class_id: StringName) -> StringName:
	return _v101.selected_id() if _v101 != null else V1Roster.character_id_for_class(class_id)


func _external_checkpoint_busy() -> bool:
	return _v101 != null and (_v101_run_command_in_progress or _v101_checkpoint_in_progress
		or not session.host().is_quiescent())


func _busy_checkpoint_result() -> SaveResult:
	var busy := SaveResult.new()
	busy.diagnostics.add(&"checkpoint_busy", "application", "checkpoint", "A V2 lifecycle command or checkpoint is in flight.")
	return busy


func _checkpoint(reason: String) -> SaveResult:
	if _v101 != null:
		if _v101_checkpoint_in_progress:
			return _busy_checkpoint_result()
		if not _initialized or _v101_store_conflict:
			var rejected := SaveResult.new()
			rejected.diagnostics.add(V101LoadoutTransaction.CODE_SCOPE, "application", "checkpoint",
				"A successfully initialized V2 binding is required to checkpoint.")
			save_notice = rejected.diagnostics.summary()
			return rejected
		if async_boundary_checkpoint and reason == "step_boundary" and app_state != AppState.FAILED and _v101.checkpoint_current_async():
			# P0-WP04: wave-boundary write runs off-frame; durability is reported only once committed.
			_v101_autosave_observed_ms = -1
			var started := SaveResult.new()
			started.status = SaveResult.STATUS_OK
			return started
		_v101_checkpoint_in_progress = true
		_v101_autosave_observed_ms = -1
		var saved := _v101.close_away() if reason in ["quit", "suspend"] else _v101.checkpoint_current()
		_v101_checkpoint_in_progress = false
		if saved.succeeded():
			_v101_death_checkpoint_failed = false
		save_notice = "" if saved.succeeded() else "Save failed: %s" % saved.diagnostics.summary()
		return saved
	if not _initialized and reason != "character_created":
		var failed := SaveResult.new()
		failed.status = SaveResult.STATUS_INVALID
		return failed
	if _profile.is_empty():
		_profile = ProfileSaveCodec.new_profile()
	if not _character_record(selected_class_id).is_empty():
		var row: Dictionary = _character_record(selected_class_id)
		row["level"] = _progression.level
		row["exp"] = _progression.exp_points
		row["inventory"] = _inventory.snapshot().inventory
		row["equipment"] = _equipment.snapshot().equipment
		row["item_counter"] = _inventory.item_counter()
		row["area_unlocks"] = _world_state.snapshot().map(func(id: StringName) -> String: return String(id))
		row["next_wave"] = int(row.get("next_wave", 1))
		row["conquest_complete"] = row.get("conquest_complete", false)
		row["attempt_counter"] = int(row.get("attempt_counter", 0))
		row["run_seed"] = int(row.get("run_seed", 0))
		_profile["last_character_id"] = String(_character_id(selected_class_id))
	var result: SaveResult = profile_store.save_snapshot(SaveSnapshot.create(_profile))
	if result.succeeded():
		save_notice = ""
	else:
		save_notice = "Save failed: %s" % result.diagnostics.summary()
	return result


func _player_state() -> ActorCombatState:
	return session.host().actor_state(_player)


func _stats_read_model(actor: CombatantSnapshot) -> Dictionary:
	if _v101 != null:
		var state := _player_state() if actor != null else null
		var stats := state.final_stats() if state != null else _v101.menu_stats(ValidationResult.new())
		return MvpCombatReadModel.typed_stats(stats)
	var profile := FixtureStatTables.profile(selected_class_id)
	var menu := StatCalculator.calculate(profile, _progression.level,
		_equipment.contributions(), ValidationResult.new())
	var state := session.host().actor_state(actor.actor.actor) if actor != null else null
	return MvpCombatReadModel.legacy_stats(menu, actor, state.final_stats() if state != null else null)


func _state_name() -> String:
	return ["MENU", "RUNNING", "PAUSED", "FAILED"][app_state]


func _run_phase_name() -> String:
	return ConquestRun.Phase.keys()[director.run.phase]


func _publish_state() -> void:
	if _rank1_confirmation != null and (not _first_advancement_menu()
			or _rank1_confirmation.character_id() != _v101.selected_id()
			or _rank1_confirmation.revision() != _v101.revision()):
		_clear_first_advancement()
	if not _salvage_confirmation.is_empty() and not _salvage_confirmation_matches(_salvage_confirmation):
		_salvage_confirmation.clear()
	if state_changed.has_connections():
		state_changed.emit(get_read_model())
	if simulation_dashboard_changed.has_connections():
		simulation_dashboard_changed.emit(get_simulation_dashboard_model())


func _publish_event(event: Dictionary) -> void:
	event_published.emit(event.duplicate(true))


func _accept() -> Dictionary:
	_action_id += 1
	return {"action_id": _action_id, "accepted": true, "reason": &"ok"}


func _reject(command: StringName, reason: StringName) -> Dictionary:
	_action_id += 1
	var result := {"action_id": _action_id, "accepted": false, "reason": reason}
	action_rejected.emit(_action_id, command, reason)
	return result


func _last_rejection() -> Dictionary:
	return {"action_id": _action_id, "accepted": false, "reason": &"not_initialized"}


func _require_initialized(command: StringName) -> bool:
	if not _initialized:
		_reject(command, &"not_initialized")
		return false
	return true


func _next_action() -> int:
	_action_id += 1
	return _action_id


func _stop_session() -> Dictionary:
	_farm_pack_hold_revision = -1
	_v101_autosave_observed_ms = -1
	_v101_death_checkpoint_failed = false
	_visual_projection.clear()
	session.clock().set_manual_pause(false)
	if session.is_running():
		session.stop()
	director.detach()
	_player = ActorRef.none()
	_run_character_id = &""
	_paused = false
	_discard_confirmation.clear()
	_salvage_confirmation.clear()
	_v101_live_weapon_source = null
	_v101_weapon_view_guard = null
	_v101_weapon_epoch = 0
	return _take_live_weapon_outcome(true)


func _template_slots() -> Dictionary:
	var result := {}
	for template: ItemTemplate in item_catalog.templates:
		if template != null:
			result[String(template.template_id)] = String(template.slot)
	return result


## A real monotonic deadline, sampled after all fixed steps in this frame.
## No game-clock or reward rule depends on the wall clock.
## Main-thread pump for the off-frame boundary write: joins a finished worker and publishes its outcome.
## A failure shows the same notice as the synchronous path and leaves the profile dirty for a retry.
func poll_async_checkpoint() -> void:
	if _v101 == null:
		return
	_v101.durable_revision()
	if _v101_async_outcomes.is_empty():
		return
	var outcomes := _v101_async_outcomes.duplicate()
	_v101_async_outcomes.clear()
	var last: SaveResult = outcomes[outcomes.size() - 1]
	if last != null and last.succeeded():
		if save_notice.begins_with("Save failed"):
			save_notice = ""
	elif _v101.has_checkpoint_changes():
		# Only a still-dirty profile means the failed write matters; a later successful checkpoint
		# (quit, focus, menu commit) already made it durable.
		save_notice = "Save failed: %s" % (last.diagnostics.summary() if last != null else "interrupted")
		last_message = save_notice
		_v101_autosave_observed_ms = -1 # Prompt periodic retry; the next boundary also retries.
	_gate_facts_key = []
	_publish_state()


func _on_v101_async_outcome(saved: SaveResult) -> void:
	_v101_async_outcomes.append(saved)


func _on_v101_autosave_frame(_interpolation: float) -> void:
	poll_async_checkpoint()
	if not _initialized or _v101_store_conflict or not _v101.has_checkpoint_changes():
		_v101_autosave_observed_ms = -1
		return
	if _external_checkpoint_busy() or not _v101_autosave_scope_matches():
		return
	var stored_revision := _v101.durable_revision()
	var now_ms := int(_v101_autosave_time_source.call())
	if stored_revision != _v101_autosave_observed_revision or _v101_autosave_observed_ms < 0:
		_v101_autosave_observed_revision = stored_revision
		_v101_autosave_observed_ms = now_ms
		return
	if now_ms - _v101_autosave_observed_ms < _W1_AUTOSAVE_INTERVAL_MS:
		return
	var previous_notice := save_notice
	var saved := _checkpoint("periodic")
	print("[PLAYTEST][CHECKPOINT] reason=periodic tick=%d status=%s" % [session.host().tick(), String(saved.status)])
	if not saved.succeeded():
		# Storage is synchronous. Even a slow failure starts a fresh interval
		# when it returns, not when this frame initially scheduled the write.
		_v101_autosave_observed_ms = maxi(now_ms, int(_v101_autosave_time_source.call()))
		last_message = save_notice
		_publish_state()
	elif not previous_notice.is_empty():
		if last_message == previous_notice:
			last_message = "Progress saved automatically."
		_publish_state()


func _v101_autosave_scope_matches() -> bool:
	var attempt := session.attempt_id()
	if _run_character_id == &"" or _run_character_id != _v101.selected_id() or attempt <= 0 \
			or attempt != director.run.attempt_id or attempt != _v101.selected_attempt_counter():
		return false
	if app_state == AppState.RUNNING:
		return session.is_running()
	return app_state == AppState.FAILED and _v101_death_checkpoint_failed and not session.is_running()


func _on_clock_checkpoint(reason: StringName) -> void:
	if _external_checkpoint_busy():
		return
	var result: SaveResult = request_quit_checkpoint() if reason == &"quit_requested" else _checkpoint(String(reason))
	print("[PLAYTEST][CHECKPOINT] reason=%s tick=%d status=%s" % [String(reason), session.host().tick(), String(result.status)])
	if not result.succeeded():
		last_message = save_notice
		_publish_state()


var _loot_rng := RandomNumberGenerator.new()


func _queue_boundary_action(command: StringName, callback: Callable) -> Dictionary:
	var id: int = _next_action()
	var code: StringName = session.host().queue_boundary_action(_player, id, callback)
	if code != &"":
		action_rejected.emit(id, command, code)
		action_completed.emit(id, command, false, code)
		return {"action_id": id, "accepted": false, "reason": code}
	_pending_action_names[id] = command
	return {"action_id": id, "accepted": true, "reason": &"queued_for_step"}


func _apply_equip(item_instance_id: String) -> EquipmentResult:
	return _equipment.equip_on(_player_state(), _progression.level, item_instance_id)


func _apply_unequip(slot: StringName) -> EquipmentResult:
	return _equipment.unequip_on(_player_state(), _progression.level, slot)


func _apply_discard(item_instance_id: String) -> InventoryDiscardResult:
	return _inventory.discard(item_instance_id, _equipment.equipped_query())


func _on_boundary_action_completed(action_id: int, result: Variant) -> void:
	if _v101_live_swap.get("id") == action_id:
		if not result is Dictionary:
			_v101_live_swap_outcome = {"accepted": false, "reason": &"actor_unavailable"}
		elif not result.get("waiting", false):
			_v101_live_swap_outcome = result
		return  # Publish only after the full authoritative step settles.
	var command: StringName = _pending_action_names.get(action_id, &"progression_action")
	_pending_action_names.erase(action_id)
	if result is EquipmentResult or result is InventoryDiscardResult:
		if result.ok:
			_pending_checkpoint = true
			last_message = "Equipment updated"
			action_completed.emit(action_id, command, true, &"ok")
		else:
			action_rejected.emit(action_id, command, result.error)
			action_completed.emit(action_id, command, false, result.error)
	else:
		action_rejected.emit(action_id, command, &"actor_unavailable")
		action_completed.emit(action_id, command, false, &"actor_unavailable")
	_publish_state()


func _validate_profile_references(profile: Dictionary) -> ValidationResult:
	var result := ValidationResult.new()
	var characters: Dictionary = profile.get("characters", {})
	var last_character: String = String(profile.get("last_character_id", ""))
	if not last_character.is_empty() and not characters.has(last_character):
		result.add(ValidationResult.CODE_UNKNOWN_CLASS, "profile", "last_character_id", "Selected character must exist in the profile.")
	for id_variant: Variant in characters:
		var id: String = String(id_variant)
		var row: Variant = characters[id_variant]
		if not row is Dictionary:
			continue
		var class_id: String = String(row.get("class_id", ""))
		if not V1Roster.matches(StringName(id), StringName(class_id)):
			result.add(ValidationResult.CODE_UNKNOWN_CLASS, id, "class_id", "Character key must match its independent class identity.")
		for index: int in row.get("inventory", []).size():
			var item: Dictionary = row.inventory[index]
			if not item_catalog.has_template(StringName(item.get("template_id", ""))):
				result.add(ValidationResult.CODE_UNKNOWN_KIND, id, "inventory[%d].template_id" % index, "Unknown item template.")
	return result


func _reserve_attempt(class_id: StringName) -> Dictionary:
	if _v101 != null:
		var diag := ValidationResult.new()
		var reserved := _v101.reserve_attempt(_v101.revision(), app_state in [AppState.MENU, AppState.FAILED], diag)
		save_notice = "" if reserved > 0 else "Save failed: %s" % diag.summary()
		return {"ok": reserved > 0, "attempt_id": reserved}
	var row: Dictionary = _character_record(class_id)
	var character_id: String = String(_character_id(class_id))
	var attempt_id: int = int(_pending_attempt_reservations.get(character_id, 0))
	if attempt_id < 1:
		attempt_id = int(row.get("attempt_counter", 0)) + 1
		row["attempt_counter"] = attempt_id
		_pending_attempt_reservations[character_id] = attempt_id
	var saved: SaveResult = _checkpoint("attempt_reservation")
	if not saved.succeeded():
		return {"ok": false, "attempt_id": attempt_id}
	# Both recoverable copies retain the reserved high-water mark before combat starts.
	saved = _checkpoint("attempt_reservation_backup")
	if not saved.succeeded():
		return {"ok": false, "attempt_id": attempt_id}
	_pending_attempt_reservations.erase(character_id)
	return {"ok": true, "attempt_id": attempt_id}


func start_rift(floor_id: int, expected_revision: int) -> Dictionary:
	return _run_lifecycle_command(func() -> Dictionary:
		if _v101 == null or not _initialized or not _uses_areas() or app_state != AppState.MENU \
				or not _v101.rift_write(&"start", expected_revision, floor_id):
			return _reject(&"start_rift", &"rift_unavailable")
		var row := _v101.selected_row()
		_rift = RiftContent.new(row, floor_id)
		_previous_elites = session.spawner().elites.enabled
		session.spawner().elites.enabled = false
		selected_area_id = &"area_08"
		var seed := Rift._seed(row, "combat|%d" % _rift.serial)
		if not _start_attempt(seed, maxi(1, int(row.attempt_counter)), false):
			_end_rift(_START_FAILED_LINE)
			return _reject(&"start_rift", &"simulation_start_failed")
		app_state = AppState.RUNNING
		_begin_metrics(false)
		last_message = "Void Rift  ·  Floor %d" % floor_id
		_publish_state()
		return _accept())


func claim_rift(expected_revision: int) -> Dictionary:
	return _run_lifecycle_command(func() -> Dictionary:
		if _v101 == null or not _initialized or app_state != AppState.MENU \
				or not _v101.rift_write(&"claim", expected_revision):
			return _reject(&"claim_rift", &"claim_unavailable")
		last_message = "Rift Silver added to your Pack."
		_publish_state()
		return _accept())


func _settle_rift_floor() -> bool:
	var floor_id := _rift.floor_id
	if not _v101.rift_write(&"clear", _v101.revision(), floor_id, _rift.serial):
		_end_rift("Floor could not be saved. Previous rewards kept.")
		return false
	var row := _v101.selected_row()
	if not row.rift.pending.is_empty():
		_end_rift("Pack full. Make space to claim your Silver gear.")
		return false
	if not Rift.representable(row, floor_id + 1):
		_end_rift("Floor %d saved. Next floor exceeds combat limits." % floor_id)
		return false
	last_message = "Floor %d cleared  ·  +%d cogs%s" % [floor_id, Rift.cogs(floor_id),
		"  ·  Silver gear" if floor_id % 10 == 0 else ""]
	return true


func _end_rift(message: String) -> void:
	_farm_metrics.freeze(Time.get_ticks_msec())
	session.spawner().elites.enabled = _previous_elites
	_rift = null
	_run_area = null
	_leave_to_menu()
	director.configure_area(null)
	last_message = message
	_publish_state()
