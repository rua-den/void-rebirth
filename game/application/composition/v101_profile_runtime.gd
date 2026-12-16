class_name V101ProfileRuntime
extends RefCounted
## Single selected V2 profile/ownership publisher for the existing application.
## No current-entry activation, simulation loop or alternate save store.
## The existing actor is the only live HP authority.

var _store: ProfileSaveStore
var _catalog: Dictionary
var _profile: Dictionary = {}
var _items: V101ProfileItems
var _revision: int = 0
var _reward_pilot: V101ConquestRewards.Pilot


## Composition injects the same validated item catalog it used to bind the store.
static func create(store: ProfileSaveStore, catalog: Dictionary, diag: ValidationResult,
		reward_pilot: V101ConquestRewards.Pilot = null) -> V101ProfileRuntime:
	if store == null or store.wire_version() != V101ProfileSaveCodec.SAVE_VERSION or catalog.is_empty():
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "binding", "V2 store and item catalog required.")
		return null
	var frozen := V101ProfileItems.detach_catalog(catalog, diag)
	if not diag.is_valid():
		return null
	var runtime := V101ProfileRuntime.new()
	runtime._store = store
	runtime._catalog = frozen
	runtime._reward_pilot = reward_pilot
	return runtime


func initialize(initial_seed: int) -> SaveLoadResult:
	if is_ready():
		var existing := SaveLoadResult.new()
		existing.status = SaveLoadResult.STATUS_LOADED
		existing.snapshot = SaveSnapshot.create(_profile)
		return existing
	var loaded := V101ProfileBootstrap.initialize(_store, initial_seed, _catalog)
	if not loaded.has_profile():
		return loaded
	var candidate := loaded.snapshot.duplicate_data()
	var ownership_diag := ValidationResult.new()
	var owner := V101ItemWireCodec.decode(candidate, _catalog, ownership_diag)
	if owner == null or not ownership_diag.is_valid():
		loaded.diagnostics.merge(ownership_diag)
		loaded.snapshot = null
		loaded.status = SaveLoadResult.STATUS_FAILED
		return loaded
	_publish(candidate, owner, 1)
	return loaded


func is_ready() -> bool:
	return _items != null


func revision() -> int:
	return _revision


func bound_store() -> ProfileSaveStore:
	return _store


func selected_id() -> StringName:
	return StringName(_profile.get("last_character_id", ""))


func snapshot() -> Dictionary:
	return _profile.duplicate(true)


func inventory_ids() -> Array[StringName]:
	var empty: Array[StringName] = []
	return _items.inventory(selected_id()) if is_ready() else empty


func equipped_items() -> Dictionary:
	return _items.equipment(selected_id()) if is_ready() else {}


func stash_ids() -> Array[StringName]:
	var empty: Array[StringName] = []
	return _items.shared_stash() if is_ready() else empty


func item(id: StringName) -> V101ItemInstance:
	return _items.item(id) if is_ready() else null


func weapon_family() -> StringName:
	return _items.weapon_family(selected_id()) if is_ready() else &""


func selected_row() -> Dictionary:
	var row: Dictionary = _profile.get("characters", {}).get(String(selected_id()), {})
	return row.duplicate(true)


func select_character(id: StringName, expected_revision: int, safe_boundary: bool,
		diag: ValidationResult) -> bool:
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	if not _items.character_ids().has(id) or not _is_base(_profile["characters"].get(String(id), {})):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "selected_character_id",
			"An existing Base character is required for W1 selection.")
		return false
	if id == selected_id():
		return true
	var candidate := _profile.duplicate(true)
	candidate["last_character_id"] = String(id)
	var saved := _store.save_snapshot(SaveSnapshot.create(candidate))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	_publish(candidate, _items, _revision + 1)
	return true


func menu_loadout(operation: StringName, id: StringName, expected_revision: int,
		safe_boundary: bool, diag: ValidationResult) -> bool:
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	var context := _context(diag)
	if context == null:
		return false
	var result := V101LoadoutTransaction.checkpoint_menu_command(_items, _profile, _revision,
		expected_revision, context, V101W1BattleContent.base_profile(), operation, id, safe_boundary, _store, diag)
	if result.is_empty():
		return false
	_publish(result.profile, result.items, result.revision)
	return true


## The current snapshot drives both menu stat read models and future actor spawn.
## Both return detached inputs; only a SimulationHost actor owns live stats and HP.
func contributions(diag: ValidationResult) -> Array[TypedStatContribution]:
	var context := _context(diag)
	var rows: Array[TypedStatContribution] = []
	return V101LoadoutTransaction.resolve(_items, context, diag) if context != null else rows


func menu_stats(diag: ValidationResult) -> StatBlock:
	var rows := contributions(diag)
	if not diag.is_valid():
		return null
	return StatCalculator.calculate_v101(V101W1BattleContent.base_profile(), int(selected_row()["level"]), rows, diag)


func has_selected_base() -> bool:
	return is_ready() and _is_base(selected_row())


func can_start_conquest() -> bool:
	return has_selected_base() and V101W1BattleContent.FAMILIES.has(weapon_family())


## Presentation consumes detached values. No runtime actor or item owner escapes.
func menu_projection() -> Dictionary:
	var roster: Array[Dictionary] = []
	var characters: Dictionary = _profile.get("characters", {})
	var ids := characters.keys()
	ids.sort()
	for id: String in ids:
		var row: Dictionary = characters[id]
		if _is_base(row):
			roster.append({"character_id": id, "class_id": "base", "ready": true,
				"level": int(row["level"]), "selected": String(selected_id()) == id})
	var pack: Array[Dictionary] = []
	var gear: Dictionary = {}
	if has_selected_base():
		for id: StringName in inventory_ids():
			pack.append(_item_row(id))
		var slots := equipped_items()
		for slot: StringName in V101ItemTemplate.SLOT_ORDER:
			if slots.has(slot):
				gear[String(slot)] = _item_row(slots[slot])
	return {"available_characters": roster, "inventory": pack, "equipment": gear,
		"equipment_slots": V101ItemTemplate.SLOT_ORDER.duplicate(),
		"weapon_family": String(weapon_family()) if has_selected_base() else ""}


## Reserve the high-water mark in both recoverable copies before combat starts.
## A successful first promotion consumes the ID even if backup replication fails.
func reserve_attempt(expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> int:
	if not _check_menu(expected_revision, safe_boundary, diag) or not can_start_conquest():
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "attempt", "Select Base and equip a W1 weapon.")
		return 0
	var attempt := int(selected_row()["attempt_counter"]) + 1
	if not SaveWireNumbers.is_safe_integer(attempt):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "attempt", "Attempt counter exhausted.")
		return 0
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(selected_id())]["attempt_counter"] = attempt
	var primary := _store.save_snapshot(SaveSnapshot.create(candidate))
	diag.merge(primary.diagnostics)
	if not primary.succeeded():
		return 0
	_publish(candidate, _items, _revision + 1)
	var backup := _store.save_snapshot(SaveSnapshot.create(_profile))
	diag.merge(backup.diagnostics)
	return attempt if backup.succeeded() else 0


func has_reward_pilot() -> bool:
	return _reward_pilot != null


## D11 phase 5(b)/(c): accepted kills and any level reconciliation publish
## once in memory. D07 checkpoint_current persists this whole state later.
func apply_conquest_rewards(step: StepResult, director: ConquestDirector, player: ActorRef,
		table: LevelingTable, rng: RandomNumberGenerator, diag: ValidationResult) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	if not has_reward_pilot() or not has_selected_base() or not diag.is_valid():
		return none
	if (step == null or step.character_id != selected_id() or step.attempt_id != director.session.attempt_id()
			or step.generation != director.session.generation() or step.attempt_id != int(selected_row()["attempt_counter"])):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "reward_attempt", "Stale reward scope.")
		return none
	var claims := V101ConquestRewards.collect(step, director, player)
	var staged := V101ConquestRewards.stage(_profile, _items, claims, table, _reward_pilot, rng, diag)
	if staged.is_empty():
		return none
	var candidate: Dictionary = staged.profile
	diag.merge(V101ProfileSaveCodec.validate(candidate, _catalog))
	if not diag.is_valid():
		return none
	var context := _context(diag, candidate)
	if context == null:
		return none
	var rows := V101LoadoutTransaction.resolve(staged.items, context, diag)
	if not diag.is_valid():
		return none
	var live := director.session.host().actor_state(player)
	if live != null and live.is_alive() and live.level() != context.level:
		var preview := live.preview_stat_inputs_v101(context.level, rows)
		diag.merge(preview.diagnostics)
		if not preview.accepted:
			return none
		var changed := live.change_stat_inputs_v101(context.level, rows)
		assert(changed.accepted and changed.hp_after == preview.hp_after and changed.new_max_hp == preview.new_max_hp)
	_publish(candidate, staged.items, _revision + 1)
	rng.state = int(staged.rng_state)
	return staged.events


## Durable state records the next legal Conquest entry, not transient actors or queues.
func note_conquest_completion(attempt_id: int, wave: int,
		confirmed_unlocks: Array[StringName] = []) -> void:
	if not has_selected_base() or attempt_id != int(selected_row()["attempt_counter"]) \
			or wave < 1 or wave > WaveFixture.FINAL_WAVE:
		return
	var candidate := _profile.duplicate(true)
	var world: Dictionary = candidate["characters"][String(selected_id())]["world_progress"]
	world["next_wave"] = mini(WaveFixture.FINAL_WAVE, wave + 1)
	if not confirmed_unlocks.is_empty():
		world["conquest_complete"] = true
		world["area_unlocks"] = confirmed_unlocks.map(func(id: StringName) -> String: return String(id))
	_publish(candidate, _items, _revision + 1)


## Unsupported selection is a readable preservation state, never a write target.
func checkpoint_current() -> SaveResult:
	if has_selected_base():
		return _store.save_snapshot(SaveSnapshot.create(_profile))
	var no_change := SaveResult.new()
	no_change.status = SaveResult.STATUS_OK
	return no_change


func _item_row(id: StringName) -> Dictionary:
	var stored := item(id)
	var template: V101ItemTemplate = _catalog.get(stored.template_id()) if stored != null else null
	if template == null:
		return {}
	return {"item_instance_id": String(id), "template_id": String(stored.template_id()),
		"slot_id": String(template.slot_id), "tier": template.tier,
		"quality_id": String(stored.quality_id()), "weapon_family": String(template.weapon_family_id)}


static func _is_base(row: Dictionary) -> bool:
	return row.get("class_id") == "base" and row.get("rank_id") == "base"


func _check_menu(expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if not safe_boundary:
		diag.add(V101ProfileItems.CODE_BOUNDARY, "v101_profile_runtime", "menu", "Requires a safe menu boundary.")
		return false
	if not is_ready() or expected_revision != _revision or _revision >= V101ProfileItems.MAX_SAFE_COUNTER:
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "revision", "Unavailable profile or stale menu command.")
		return false
	return true


func _context(diag: ValidationResult, snapshot_data: Dictionary = {}) -> V101LoadoutContext:
	var row: Dictionary = selected_row() if snapshot_data.is_empty() else (
		snapshot_data.get("characters", {}).get(String(selected_id()), {}))
	if not is_ready() or row.get("class_id") != "base" or row.get("rank_id") != "base":
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "selected_character", "A selected Base character is required for W1.")
		return null
	var context := V101LoadoutContext.new()
	context.character_id = selected_id()
	context.level = int(row["level"])
	context.allocation = AttributeAllocation.restore(context.level, context.rank_id,
		int(row["earned_attribute_points"]), row["attribute_allocations"],
		int(row["unspent_attribute_points"]), diag)
	if context.allocation == null:
		return null
	for family: StringName in V101W1BattleContent.FAMILIES:
		context.family_rules[family] = []
	context.family_passives = V101W1BattleContent.family_passives()
	return context


func _publish(profile: Dictionary, items: V101ProfileItems, next_revision: int) -> void:
	_profile = profile
	_items = items
	_revision = next_revision
