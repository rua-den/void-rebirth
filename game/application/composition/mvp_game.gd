class_name MvpGame
extends RefCounted
## Application facade for the MVP. Presentation reads dictionaries/signals and issues commands;
## it never mutates a domain object directly.

signal state_changed(read_model: Dictionary)
signal event_published(event: Dictionary)
signal action_rejected(action_id: int, command: StringName, reason: StringName)
signal action_completed(action_id: int, command: StringName, accepted: bool, reason: StringName)
signal simulation_advanced(snapshot: SimulationSnapshot)
signal combat_action_requested(actor_ref: ActorRef)
## Ordered resolved events for presentation. Primitive copies; formula damage is not applied HP.
signal combat_events_resolved(events: Array[Dictionary])
signal run_progressed(tick: int, wave: int, cycle: int, phase: StringName, intermission_left: int)

enum AppState { MENU, RUNNING, PAUSED, FAILED }

const CLASS_IDS: Array[StringName] = [&"warrior", &"mage"]
const TIME_SCALES: Array[int] = [1, 2, 4]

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
var _inventory: Inventory
var _equipment: Equipment
var _progression: ProgressionRecord
var _world_state: WorldProgressionState
var _world_selection: WorldSelectionService
var _player: ActorRef = ActorRef.none()
var _run_character_id: StringName = &""
var _reward_ledger := RewardEntitlementLedger.new()
var _exp_ledger := ExpLedger.new()
var _action_id: int = 0
var _discard_confirmation: Dictionary = {}
var _pending_action_names: Dictionary = {}
var _pending_attempt_reservations: Dictionary = {}
var _last_conquest_event_attempt: int = -1
var _last_conquest_event_id: int = 0
var _initialized: bool = false
var _pending_checkpoint: bool = false
var _paused: bool = false
var _quit_checkpoint_frame: int = -1
var _quit_checkpoint_result: SaveResult
var _visual_positions: Dictionary = {}
var _last_visual_tick: int = -1
var _player_source_factory: Callable


func _init(
	p_profile_store: ProfileSaveStore = null,
	p_world_catalog: WorldCatalog = null,
	p_arena: ArenaDefinition = null,
	p_player_source_factory: Callable = Callable()
) -> void:
	_player_source_factory = p_player_source_factory if p_player_source_factory.is_valid() else IdlePlayerSourceFactory.create
	profile_store = p_profile_store if p_profile_store != null else ProfileSaveStore.create()
	world_catalog = p_world_catalog if p_world_catalog != null else WorldCatalog.mvp_fixture()
	arena_definition = p_arena if p_arena != null else ArenaDefinition.fixture()
	item_catalog = ItemCatalog.fixture()
	loot_roller = LootRoller.create(LootContent.fixture())
	leveling_table = ExpFixtureData.table()
	session = CombatSession.new(arena_definition)
	director = ConquestDirector.new(session)
	profile_store.template_slots = _template_slots()
	profile_store.candidate_validator = _validate_profile_references
	session.phase5_pre_spawn.connect(_on_phase5_pre_spawn)
	session.stepped.connect(_on_stepped)
	session.host().boundary_action_completed.connect(_on_boundary_action_completed)
	session.clock().checkpoint_requested.connect(_on_clock_checkpoint)
	director.conquest_event.connect(_on_conquest_event)


## Loads the profile once. An empty save is a valid new profile; characters are still created
## lazily when selected.
func initialize() -> SaveLoadResult:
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
	var last_id: String = String(_profile.get("last_character_id", ""))
	selected_class_id = &"mage" if last_id == "player_mage" else &"warrior"
	_select_character_runtime(selected_class_id)
	if not result.notices.is_empty():
		save_notice = "; ".join(result.notices)
	_publish_state()
	return result


func get_read_model() -> Dictionary:
	var row: Dictionary = _character_record(selected_class_id)
	var run: ConquestRun = director.run
	var snap: SimulationSnapshot = session.snapshot()
	var player_view: CombatantSnapshot = snap.find(_player) if not _player.is_none() else null
	var enemies: Array[Dictionary] = []
	var boss: Dictionary = {"present": false, "hp": 0, "max_hp": 0, "enraged": false, "position": Vector2.ZERO}
	for actor: CombatantSnapshot in snap.actors:
		if actor.team != Combatant.Team.ENEMY:
			continue
		var item: Dictionary = _actor_read_model(actor)
		if actor.actor.definition_id == &"hollow_warden":
			boss = {"present": true, "hp": actor.actor.hp, "max_hp": actor.actor.max_hp, "enraged": run.enraged, "position": actor.actor.position}
		else:
			enemies.append(item)
	var characters: Array[Dictionary] = []
	for class_id: StringName in CLASS_IDS:
		var character: Dictionary = _profile.get("characters", {}).get(String(_character_id(class_id)), {})
		characters.append({"class_id": String(class_id), "character_id": _character_id(class_id), "ready": not character.is_empty(), "level": int(character.get("level", 1)), "selected": class_id == selected_class_id})
	var unlocked: Array[StringName] = _world_state.snapshot()
	var area_rows: Array[Dictionary] = []
	for area: AreaDefinition in world_catalog.areas:
		area_rows.append({"area_id": String(area.id), "display_name": area.display_name, "unlocked": unlocked.has(area.id), "playable": area.playable, "selectable": _world_selection.can_select(area.id), "status": "playable" if area.playable else "Coming soon"})
	var selected_area: AreaDefinition = world_catalog.find(selected_area_id)
	return {
		"app_state": _state_name(), "selected_character_id": String(_character_id(selected_class_id)),
		"class_id": String(selected_class_id), "available_characters": characters,
		"level": _progression.level, "exp": _progression.exp_points,
		"exp_to_next": leveling_table.exp_to_next(_progression.level),
		"area_id": String(selected_area_id), "area_name": "" if selected_area == null else selected_area.display_name,
		"area_unlocks": unlocked.map(func(id: StringName) -> String: return String(id)), "areas": area_rows,
		"area_status": "playable" if selected_area != null and selected_area.playable else "Coming soon",
		"run_mode": "FARM" if run.farm else ("CONQUEST" if app_state != AppState.MENU else "NONE"),
		"wave": run.wave, "wave_total": run.final_wave, "farm_cycle": run.cycle,
		"run_phase": _run_phase_name(), "tick": snap.tick, "arena": arena(),
		"player": {} if player_view == null else _actor_read_model(player_view), "enemies": enemies,
		"boss": boss, "inventory": _inventory.snapshot().get("inventory", []),
		"equipment": _equipment.snapshot().get("equipment", {}),
		"stats": _stats_read_model(player_view), "save_notice": save_notice,
		"last_message": last_message, "time_scale": time_scale, "paused": _paused,
		"presentation_paused": presentation_paused(),
		"generation": session.generation(), "attempt_id": session.attempt_id(),
	}


func arena() -> ArenaDefinition:
	return arena_definition.duplicate_definition()


func snapshot() -> SimulationSnapshot:
	return session.snapshot()


func clock() -> SimulationClockAdapter:
	return session.clock()


func presentation_paused() -> bool:
	return clock().is_paused()


func attach_clock(parent: Node) -> bool:
	if parent == null or session.clock().get_parent() != null:
		return false
	parent.add_child(session.clock())
	return true


func select_character(class_id: StringName) -> Dictionary:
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
	var result: WorldSelectionService.Result = _world_selection.select(area_id)
	if result != WorldSelectionService.Result.OK:
		var reason: StringName = &"unknown_area"
		if result == WorldSelectionService.Result.LOCKED_AREA:
			reason = &"locked_area"
		elif result == WorldSelectionService.Result.UNPLAYABLE_AREA:
			reason = &"unplayable_area"
		elif result == WorldSelectionService.Result.NOT_MENU:
			reason = &"not_menu"
		elif result == WorldSelectionService.Result.INVALID_CATALOG:
			reason = &"invalid_catalog"
		return _reject(&"select_area", reason)
	selected_area_id = area_id
	_discard_confirmation.clear()
	_publish_state()
	return _accept()


func start_run() -> Dictionary:
	if not _require_initialized(&"start_run"):
		return _last_rejection()
	if app_state != AppState.MENU:
		return _reject(&"start_run", &"not_menu")
	var row: Dictionary = _character_record(selected_class_id)
	if row.is_empty():
		row = _new_character(selected_class_id)
		_profile["characters"][String(_character_id(selected_class_id))] = row
		_select_character_runtime(selected_class_id)
		_checkpoint("character_created")
	_discard_confirmation.clear()
	var reservation: Dictionary = _reserve_attempt(selected_class_id)
	if not reservation.ok:
		last_message = save_notice
		_publish_state()
		return _reject(&"start_run", &"save_failed")
	var run_seed: int = int(row["run_seed"])
	var next_attempt: int = int(reservation.attempt_id)
	var selection_result: WorldSelectionService.Result = _world_selection.start_farm(next_attempt, bool(row["conquest_complete"])) if bool(row["conquest_complete"]) else _world_selection.start(next_attempt)
	if selection_result != WorldSelectionService.Result.OK:
		return _reject(&"start_run", &"area_unavailable")
	if not _start_attempt(run_seed, next_attempt, false):
		_world_selection.stop_or_leave()
		return _reject(&"start_run", &"simulation_start_failed")
	app_state = AppState.RUNNING
	_publish_state()
	return _accept()


func retry() -> Dictionary:
	if app_state != AppState.FAILED or not director.is_failed():
		return _reject(&"retry", &"not_failed")
	var row: Dictionary = _character_record(selected_class_id)
	var reservation: Dictionary = _reserve_attempt(selected_class_id)
	if not reservation.ok:
		last_message = save_notice
		_publish_state()
		return _reject(&"retry", &"save_failed")
	var next_attempt: int = int(reservation.attempt_id)
	_world_selection.active_attempt_id = next_attempt
	if not _start_attempt(int(row["run_seed"]), next_attempt, true):
		return _reject(&"retry", &"simulation_start_failed")
	app_state = AppState.RUNNING
	_publish_state()
	return _accept()


func leave_run() -> Dictionary:
	return stop_run()


func stop_run() -> Dictionary:
	if app_state == AppState.MENU:
		return _reject(&"stop_run", &"not_running")
	_stop_session()
	_world_selection.stop_or_leave()
	app_state = AppState.MENU
	_checkpoint("stop")
	_publish_state()
	return _accept()


func set_paused(paused: bool) -> Dictionary:
	if app_state not in [AppState.RUNNING, AppState.PAUSED]:
		return _reject(&"set_paused", &"not_running")
	_paused = paused
	app_state = AppState.PAUSED if paused else AppState.RUNNING
	session.clock().set_manual_pause(paused)
	_publish_state()
	return _accept()


func set_time_scale(multiplier: int) -> Dictionary:
	if not TIME_SCALES.has(multiplier):
		return _reject(&"set_time_scale", &"invalid_speed")
	time_scale = multiplier
	session.clock().set_time_scale(multiplier)
	_publish_state()
	return _accept()


func equip(item_instance_id: String) -> Dictionary:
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


func unequip(slot: StringName) -> Dictionary:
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


func discard(item_instance_id: String) -> Dictionary:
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


func request_quit_checkpoint() -> SaveResult:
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
	return _checkpoint("focus")


func step() -> StepResult:
	if app_state != AppState.RUNNING:
		return null
	return session.step()


func _start_attempt(run_seed: int, attempt_id: int, is_retry: bool) -> bool:
	var diagnostics := ValidationResult.new()
	_stop_session()
	_reward_ledger = RewardEntitlementLedger.new()
	_exp_ledger = ExpLedger.new()
	_last_conquest_event_attempt = -1
	_last_conquest_event_id = 0
	_loot_rng.seed = hash("%d|%d|loot" % [run_seed, attempt_id])
	var initial: bool = session.start(attempt_id, run_seed, diagnostics, _character_id(selected_class_id))
	if not initial:
		return false
	session.clock().set_manual_pause(false)
	_paused = false
	var spawn: ActorSpawn = ActorSpawn.from_fixture(selected_class_id, Combatant.Team.PLAYER, arena_definition.player_start, _progression.level)
	if spawn == null:
		return false
	spawn.character_id = _character_id(selected_class_id)
	_run_character_id = spawn.character_id
	spawn.contributions = _equipment.contributions()
	_player = session.register_player(spawn, null, diagnostics)
	if _player.is_none():
		return false
	var controller: IntentSource = _player_source_factory.call(selected_class_id, _player.duplicate_ref(), diagnostics) as IntentSource
	if not session.bind_player_source(controller):
		_stop_session()
		return false
	if is_retry:
		if not director.retry(_player):
			return false
	else:
		if _world_selection.active_run_mode == WorldSelectionService.RunMode.FARM:
			director.start_farm(_player, run_seed)
		else:
			director.begin(_player, run_seed, int(_character_record(selected_class_id).next_wave), WaveFixture.FINAL_WAVE)
	if combat_events_resolved.has_connections():
		_visual_positions = _visual_actor_positions(session.snapshot())
	return true


func _on_phase5_pre_spawn(result: StepResult) -> void:
	if result == null or result.generation != session.generation() or result.attempt_id != session.attempt_id() or result.character_id != _run_character_id or _run_character_id != _character_id(selected_class_id):
		return
	if director.run.phase != ConquestRun.Phase.WAVE:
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
	if director.is_failed():
		app_state = AppState.FAILED
		_discard_confirmation.clear()
		last_message = "Run failed. Retry or Leave."
		_pending_checkpoint = true
	if _pending_checkpoint:
		_pending_checkpoint = false
		_checkpoint("step_boundary")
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
	if state_requires_refresh:
		_publish_state()
	var resolved_snapshot := session.snapshot()
	if not terminal:
		visual_events = _prepare_visual_events(result, false, resolved_snapshot)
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
		_visual_positions.clear()
		return []
	if result.tick <= _last_visual_tick or not _matches_visual_attempt(result):
		return []
	_last_visual_tick = result.tick
	var positions: Dictionary = _visual_actor_positions(session.snapshot() if snapshot == null else snapshot)
	var rows: Array[Dictionary] = _resolved_visual_events(result, positions, _visual_positions)
	_visual_positions = {} if terminal else positions
	return rows


func _visual_actor_positions(snapshot: SimulationSnapshot) -> Dictionary:
	var positions: Dictionary = {}
	for entry: CombatantSnapshot in snapshot.actors:
		positions[entry.actor.actor.actor_id] = entry.actor.position
	return positions


## Projection only: no mutable ActorRef, SimEvent or domain state escapes through this signal.
static func _resolved_visual_events(result: StepResult, positions: Dictionary = {}, previous_positions: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if result == null:
		return rows
	for event: SimEvent in result.events:
		if event == null or event.actor == null or event.actor.is_none():
			continue
		if event.attempt_id != result.attempt_id or event.character_id != result.character_id or event.actor.generation != result.generation:
			continue
		if event.type != SimEvent.ATTACK_HIT and event.type != SimEvent.ACTOR_DIED:
			continue
		if event.type == SimEvent.ATTACK_HIT and (event.other_actor == null or event.other_actor.is_none() or event.other_actor.generation != result.generation):
			continue
		var row: Dictionary = {
			"type": event.type,
			"generation": result.generation,
			"attempt_id": event.attempt_id,
			"character_id": event.character_id,
			"event_id": event.event_id,
			"tick": event.tick,
			"actor_id": event.actor.actor_id,
		}
		_add_visual_anchor(row, "actor", event.actor.actor_id, positions, previous_positions)
		if event.type == SimEvent.ATTACK_HIT:
			row["target_id"] = event.other_actor.actor_id
			row["formula_damage"] = event.amount
			_add_visual_anchor(row, "target", event.other_actor.actor_id, positions, previous_positions)
		row.make_read_only()
		rows.append(row)
	rows.make_read_only()
	return rows


static func _add_visual_anchor(row: Dictionary, subject: String, actor_id: int, positions: Dictionary, previous_positions: Dictionary) -> void:
	if positions.has(actor_id):
		row[subject + "_position"] = positions[actor_id]
		row[subject + "_position_source"] = &"resolved_snapshot"
	elif previous_positions.has(actor_id):
		row[subject + "_position"] = previous_positions[actor_id]
		row[subject + "_position_source"] = &"last_known_snapshot"


func _on_conquest_event(event: ConquestEvent) -> void:
	if event == null:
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


func _character_record(class_id: StringName) -> Dictionary:
	return _profile.get("characters", {}).get(String(_character_id(class_id)), {})


func _new_character(class_id: StringName) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id: String = String(_character_id(class_id))
	return {"class_id": String(class_id), "level": 1, "exp": 0, "next_wave": 1, "conquest_complete": false, "area_unlocks": ["area_01"], "inventory": [], "equipment": {}, "item_counter": 0, "attempt_counter": 0, "run_seed": rng.randi()}


func _character_id(class_id: StringName) -> StringName:
	return StringName("player_%s" % class_id)


func _checkpoint(reason: String) -> SaveResult:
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


func _actor_read_model(actor: CombatantSnapshot) -> Dictionary:
	return {"actor_id": actor.actor.actor.actor_id, "generation": actor.actor.actor.generation, "definition_id": String(actor.actor.definition_id), "hp": actor.actor.hp, "max_hp": actor.actor.max_hp, "position": actor.actor.position, "team": "enemy" if actor.team == Combatant.Team.ENEMY else "player"}


func _stats_read_model(actor: CombatantSnapshot) -> Dictionary:
	var profile: ClassStatProfile = FixtureStatTables.profile(selected_class_id)
	var stats: StatBlock = StatCalculator.calculate(profile, _progression.level, _equipment.contributions(), ValidationResult.new())
	if actor != null:
		stats.max_hp = actor.actor.max_hp
		var state: ActorCombatState = session.host().actor_state(actor.actor.actor)
		if state != null:
			stats.attack = state.final_stats().attack
			stats.defense = state.final_stats().defense
	return {"max_hp": stats.max_hp, "attack": stats.attack, "defense": stats.defense}


func _state_name() -> String:
	return ["MENU", "RUNNING", "PAUSED", "FAILED"][app_state]


func _run_phase_name() -> String:
	return ConquestRun.Phase.keys()[director.run.phase]


func _publish_state() -> void:
	state_changed.emit(get_read_model())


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


func _stop_session() -> void:
	_visual_positions.clear()
	_last_visual_tick = -1
	session.clock().set_manual_pause(false)
	if session.is_running():
		session.stop()
	director.detach()
	_player = ActorRef.none()
	_run_character_id = &""
	_paused = false
	_discard_confirmation.clear()


func _template_slots() -> Dictionary:
	var result := {}
	for template: ItemTemplate in item_catalog.templates:
		if template != null:
			result[String(template.template_id)] = String(template.slot)
	return result


func _on_clock_checkpoint(reason: StringName) -> void:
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
		if not CLASS_IDS.has(StringName(class_id)) or id != String(_character_id(StringName(class_id))):
			result.add(ValidationResult.CODE_UNKNOWN_CLASS, id, "class_id", "Character key must match its independent class identity.")
		for index: int in row.get("inventory", []).size():
			var item: Dictionary = row.inventory[index]
			if not item_catalog.has_template(StringName(item.get("template_id", ""))):
				result.add(ValidationResult.CODE_UNKNOWN_KIND, id, "inventory[%d].template_id" % index, "Unknown item template.")
	return result


func _reserve_attempt(class_id: StringName) -> Dictionary:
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
