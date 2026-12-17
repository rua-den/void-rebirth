class_name V101ProfileRuntime
extends RefCounted
## Single selected V2 profile/ownership publisher for the existing application.
## No current-entry activation, simulation loop or alternate save store.
## The existing actor is the only live HP authority.

const _SalvagePayouts := preload("res://game/domain/inventory/storage/v101_salvage_payouts.gd")
const _SALVAGE_WALLET_LIMIT: int = SaveWireNumbers.MAX_SAFE_INTEGER

var _store: ProfileSaveStore
var _catalog: Dictionary
var _profile: Dictionary = {}
var _items: V101ProfileItems
var _revision: int = 0
var _durable_revision: int = 0
var _salvage_write_pending: bool = false
var _reward_pilot: V101ConquestRewards.Pilot
var _w2_playtest: V101W2PlaytestPolicy
# The selected row appends receipts in phase 5. Only a positively retired
# scope may mark its existing prefix; later active-wave appends stay outside it.
var _closed_receipt_prefix: int = 0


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


## The policy is the only source of the catalog and store for this mode.
## A fixture reward pilot, if explicitly injected, is not owner-facing loot.
static func create_playtest(policy: V101W2PlaytestPolicy, diag: ValidationResult,
		fixture_reward_pilot: V101ConquestRewards.Pilot = null) -> V101ProfileRuntime:
	if policy == null:
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_playtest", "starters",
			"An approved five-family starter table is required. No W1 fallback.")
		return null
	var store := policy.create_store(diag)
	var catalog := policy.catalog(diag)
	if store == null or not diag.is_valid():
		return null
	var runtime := create(store, catalog, diag, fixture_reward_pilot)
	if runtime != null:
		runtime._w2_playtest = policy
	return runtime


func uses_w2_playtest() -> bool:
	return _w2_playtest != null


func initialize(initial_seed: int) -> SaveLoadResult:
	if is_ready():
		var existing := SaveLoadResult.new()
		existing.status = SaveLoadResult.STATUS_LOADED
		existing.snapshot = SaveSnapshot.create(_profile)
		return existing
	var loaded := V101ProfileBootstrap.initialize(_store, initial_seed, _catalog, _w2_playtest)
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
	_publish(candidate, owner, 1, true)
	return loaded


func is_ready() -> bool:
	return _items != null


func revision() -> int:
	return _revision


func durable_revision() -> int:
	return _durable_revision


func has_checkpoint_changes() -> bool:
	return is_ready() and (_revision != _durable_revision or _closed_receipt_prefix > 0)


func selected_attempt_counter() -> int:
	var row: Dictionary = _profile.get("characters", {}).get(String(selected_id()), {})
	return int(row.get("attempt_counter", 0))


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
	_publish(candidate, _items, _revision + 1, true)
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
	_publish(result.profile, result.items, result.revision, true)
	return true


## Dormant W2 backend. A future menu facade must derive safe_boundary from
## its actual app state and pass the character/revision captured at confirmation.
## Never publish a removed item or credited wallet before the durable checkpoint.
func menu_salvage_pack(id: StringName, expected_character: StringName, expected_revision: int,
		safe_boundary: bool, diag: ValidationResult) -> bool:
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	var character := selected_id()
	if character != expected_character or not has_selected_base():
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "salvage",
			"Salvage requires the confirmed selected Base character.")
		return false
	var staged := _items.stage_salvage_pack(character, id, safe_boundary, diag)
	if staged == null:
		return false
	var owned := _items.item(id)
	if owned == null:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "salvage.item",
			"Salvage requires a validated committed item.")
		return false
	var payout := _SalvagePayouts.for_quality(owned.quality_id())
	if payout.x <= 0 or payout.y <= 0:
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, "v101_profile_runtime", "salvage.quality",
			"No salvage payout for this quality.")
		return false
	var wallet := _salvage_wallet_credit(selected_row().get("wallet"), payout, diag)
	if wallet.is_empty():
		return false
	var fields := V101ItemWireCodec.encode_item_fields(staged, diag)
	if not diag.is_valid():
		return false
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(character)]
	row.merge(V101ItemWireCodec.encode_location(staged, character), true)
	row["wallet"] = wallet
	candidate.merge(fields, true)
	_salvage_write_pending = true
	var saved := _store.save_snapshot(SaveSnapshot.create(candidate))
	_salvage_write_pending = false
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	_publish(candidate, staged, expected_revision + 1, true)
	return true


static func _salvage_wallet_credit(raw: Variant, payout: Vector2i, diag: ValidationResult) -> Dictionary:
	var credited := {}
	if not raw is Dictionary or raw.size() != 2:
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, "v101_profile_runtime", "salvage.wallet", "Invalid wallet.")
		return credited
	for key: String in ["gold", "cogs"]:
		var wire: Variant = raw.get(key)
		if not wire is String or wire.length() > str(_SALVAGE_WALLET_LIMIT).length() or not wire.is_valid_int():
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "salvage.wallet." + key,
				"Expected an exact decimal balance.")
			return {}
		var balance := int(wire)
		var increment := payout.x if key == "gold" else payout.y
		if balance < 0 or str(balance) != wire or balance > _SALVAGE_WALLET_LIMIT - increment:
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "salvage.wallet." + key,
				"Salvage would exceed the wallet limit or use an invalid balance.")
			return {}
		credited[key] = str(balance + increment)
	return credited


## The live exception is an occupied, eligible W1 Weapon replacement, not a
## general combat-time inventory command. The item IDs are detached values.
func can_swap_live_weapon(outgoing: StringName, incoming: StringName) -> bool:
	if not has_selected_base() or outgoing == &"" or incoming == &"" or outgoing == incoming:
		return false
	if equipped_items().get(&"weapon") != outgoing or not inventory_ids().has(incoming):
		return false
	return _supports_weapon(outgoing) and _supports_weapon(incoming)


func _supports_weapon(id: StringName) -> bool:
	var row := _item_row(id)
	var family := StringName(row.get("weapon_family", ""))
	if row.get("slot_id") != "weapon":
		return false
	if _w2_playtest == null:
		return V101W1BattleContent.FAMILIES.has(family)
	var stored := item(id)
	return (stored != null and V101ItemTemplate.TRIAL_FAMILIES.has(family)
		and stored.roll_schema_version() == V101ItemTemplate.ROLL_SCHEMA_V2
		and stored.template_id() == V101W2TrialWeaponDefinitions.schema2_template_id(family))


## Called by the selected live actor's trusted phase-0 transaction. Use the
## current revision/rolls/rewards, not the full profile from the old Pack view.
func checkpoint_live_weapon(outgoing: StringName, incoming: StringName, host: SimulationHost,
		actor_ref: ActorRef, prepare_binding: Callable, diag: ValidationResult) -> bool:
	if (host == null or host.attempt_id() != selected_attempt_counter()
			or not host.can_prepare_weapon_rebind(actor_ref) or not prepare_binding.is_valid()
			or not can_swap_live_weapon(outgoing, incoming)):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "live_weapon", "Weapon or actor no longer eligible.")
		return false
	var context := _context(diag)
	if context == null:
		return false
	var actor := host.actor_state(actor_ref)
	context.actor_ref = actor_ref.duplicate_ref()
	var prefix := _closed_receipt_prefix
	var retire := prefix > 0 and prefix <= _receipt_count()
	var staged_profile := _without_receipt_prefix(prefix) if retire else _profile
	var guarded_prepare := func(candidate: Variant, binding_diag: ValidationResult) -> Callable:
		var completed: Callable = prepare_binding.call(candidate, binding_diag)
		if not host.weapon_rebind_in_progress():
			binding_diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "live_weapon", "Prepared host ticket is required for publication.")
			return Callable()
		return completed
	var result := V101LoadoutTransaction.checkpoint_command(_items, staged_profile, _revision, _revision,
		actor, context, &"equip", incoming, true, _store, diag, guarded_prepare)
	if result.is_empty():
		return false
	if retire:
		_closed_receipt_prefix = 0
	_publish(result.profile, result.items, result.revision, true)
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


func playtest_binding(diag: ValidationResult) -> V101W2PlaytestPolicy.BoundLoadout:
	if not uses_w2_playtest() or not has_selected_base():
		return null
	var context := _context(diag)
	if context == null:
		return null
	return V101LoadoutTransaction.resolve_playtest_binding(_items, context, diag)


func has_selected_base() -> bool:
	return is_ready() and _is_base(selected_row())


func can_start_conquest() -> bool:
	if not has_selected_base():
		return false
	if _w2_playtest == null:
		return V101W1BattleContent.FAMILIES.has(weapon_family())
	return _supports_weapon(StringName(equipped_items().get(&"weapon", &"")))


## Presentation consumes detached values. No runtime actor or item owner escapes.
## Menu-only stash UI asks for detached display rows separately; never scan
## the shared stash on every combat state publication.
func stash_projection() -> Array[Dictionary]:
	var stash: Array[Dictionary] = []
	if has_selected_base():
		for id: StringName in stash_ids():
			stash.append(_item_row(id))
	return stash


## Read-only inspection for a visible, owned copy. Keep roll rows out of the combat model.
func inspect_item(id: StringName, expected_character: StringName, include_stash: bool) -> Dictionary:
	if not has_selected_base() or selected_id() != expected_character:
		return {}
	var gear := equipped_items()
	if not inventory_ids().has(id) and not gear.values().has(id) and not (include_stash and stash_ids().has(id)):
		return {}
	var candidate := _inspection_row(id)
	if candidate.is_empty():
		return {}
	var equipped_id: StringName = StringName(gear.get(StringName(candidate["slot_id"]), &""))
	return {"selected": candidate, "equipped": _inspection_row(equipped_id) if equipped_id != &"" else {}}


func _inspection_row(id: StringName) -> Dictionary:
	var row := _item_row(id)
	if row.is_empty():
		return row
	var stored := item(id)
	row["main_rolls"] = _inspection_roll_rows(stored.main_stats())
	row["affixes"] = _inspection_roll_rows(stored.affixes())
	return row


static func _inspection_roll_rows(rows: Array[ItemRolledValue]) -> Array[Dictionary]:
	var detached: Array[Dictionary] = []
	for roll: ItemRolledValue in rows:
		detached.append({"affix_id": String(roll.affix_id), "stat_id": String(roll.stat_id),
			"kind": String(roll.kind), "value": roll.value})
	return detached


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
	if _w2_playtest != null and playtest_binding(diag) == null:
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_playtest", "attempt", "No complete equipped W2 binding.")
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
	_publish(candidate, _items, _revision + 1, true)
	# All receipts from the first publication belong to older, non-reusable
	# attempts. The second publication rotates the new high-water to backup
	# before committing their removal in primary. Do not adopt it on failure.
	var backup := _checkpoint_receipt_prefix(_receipt_count())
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
	if (step == null or director == null or director.run.phase != ConquestRun.Phase.WAVE
			or step.character_id != selected_id() or step.attempt_id != director.session.attempt_id()
			or step.attempt_id != director.run.attempt_id or step.generation != director.session.generation()
			or step.attempt_id != int(selected_row()["attempt_counter"])):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "reward_attempt", "Stale reward scope.")
		return none
	# Collection requires live scope metadata: retired spawn→actor mappings
	# are gone, including prior waves/cycles of this same generation/attempt.
	var claims := V101ConquestRewards.collect(step, director, player)
	var staged := V101ConquestRewards.stage(_profile, _items, claims, table, _reward_pilot, rng, diag)
	if staged.is_empty():
		return none
	var candidate: Dictionary = staged.profile
	diag.merge(_store.validate_v101_candidate(candidate))
	if not diag.is_valid():
		return none
	var context := _context(diag, candidate)
	if context == null:
		return none
	if _w2_playtest != null:
		if not _checkpoint_playtest_rewards(staged, context, director.session.host(), player, diag):
			return none
	else:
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


## W2 opt-in policy: if a separately bound reward fixture reaches this seam,
## promote the checked ownership/profile before reconciling the same actor.
## No action rebind or cooldown/launch rewrite is needed merely to level.
func _checkpoint_playtest_rewards(staged: Dictionary, context: V101LoadoutContext,
		host: SimulationHost, player: ActorRef, diag: ValidationResult) -> bool:
	var paired := V101LoadoutTransaction.resolve_playtest_binding(staged.items, context, diag)
	var live := host.actor_state(player)
	var bound := host.equipped_weapon_active_status(player)
	if paired == null or live == null or not live.is_alive() or bound.get("family", &"") != paired.family:
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_playtest", "reward_binding",
				"Current live actor, equipped family, and committed primary must agree before promotion.")
		return false
	var preview: StatChangeResult = null
	if live.level() != context.level:
		preview = live.preview_stat_inputs_v101(context.level, paired.rows, paired.primary)
		diag.merge(preview.diagnostics)
		if not preview.accepted:
			return false
	var saved := _store.save_snapshot(SaveSnapshot.create(staged.profile))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	if preview != null:
		var changed := live.change_stat_inputs_v101(context.level, paired.rows, paired.primary)
		assert(changed.accepted and changed.hp_after == preview.hp_after and changed.new_max_hp == preview.new_max_hp)
	_publish(staged.profile, staged.items, _revision + 1, true)
	return true


## The existing director emits these only after phase-5 awards and cleanup.
## The rank proof, not text in a receipt/spawn id, defines a closed prefix.
func note_retired_reward_scope(event: ConquestEvent, director: ConquestDirector) -> void:
	if (event == null or director == null or not has_reward_pilot()
			or not has_selected_base() or event.character_id != selected_id()):
		return
	if (event.attempt_id != int(selected_row()["attempt_counter"])
			or event.attempt_id != director.session.attempt_id() or event.attempt_id != director.run.attempt_id
			or event.session_generation != director.session.generation()
			or event.wave != director.run.wave or event.cycle != director.run.cycle):
		return
	var expected_phase: ConquestRun.Phase
	match event.type:
		ConquestEvent.WAVE_COMPLETED:
			if director.run.is_boss_wave():
				return  # Boss compaction waits for the accepted ConquestCompleted unlock.
			expected_phase = ConquestRun.Phase.INTERMISSION
		ConquestEvent.CONQUEST_COMPLETED:
			if event != director.run.completed_event():
				return
			expected_phase = ConquestRun.Phase.INTERMISSION
		ConquestEvent.RUN_FAILED:
			expected_phase = ConquestRun.Phase.FAILED
		_:
			return
	var rank := SpawnService.scope_rank_for_wave(event.wave, event.cycle)
	if director.run.phase != expected_phase or not director.session.spawner().is_last_retired_scope(rank):
		return
	if director.session.snapshot().actors.any(func(actor: CombatantSnapshot) -> bool:
		return actor.team == Combatant.Team.ENEMY):
		return
	_closed_receipt_prefix = _receipt_count()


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
	if _salvage_write_pending:
		var busy := SaveResult.new()
		busy.diagnostics.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "checkpoint",
			"Cannot checkpoint while a salvage commit is pending.")
		return busy
	if has_selected_base():
		return _checkpoint_receipt_prefix(_closed_receipt_prefix)
	var no_change := SaveResult.new()
	no_change.status = SaveResult.STATUS_OK
	return no_change


func _receipt_count() -> int:
	var row: Dictionary = _profile["characters"][String(selected_id())]
	return row["reward_claim_ids"].size()


func _checkpoint_receipt_prefix(count: int) -> SaveResult:
	if count <= 0 or count > _receipt_count():
		var full := _store.save_snapshot(SaveSnapshot.create(_profile))
		if full.succeeded():
			_durable_revision = _revision
		return full
	var candidate := _without_receipt_prefix(count)
	var saved := _store.save_snapshot(SaveSnapshot.create(candidate))
	if saved.succeeded():
		# Same committed awards/items and no UI change. On failure leave the
		# whole in-memory graph/frontier untouched for the next checkpoint.
		_profile = candidate
		_closed_receipt_prefix = 0
		_durable_revision = _revision
	return saved


func _without_receipt_prefix(count: int) -> Dictionary:
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(selected_id())]
	var claims: Array = row["reward_claim_ids"]
	row["reward_claim_ids"] = claims.slice(count)
	return candidate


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
	if (_salvage_write_pending or not is_ready() or expected_revision != _revision
			or _revision >= V101ProfileItems.MAX_SAFE_COUNTER):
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
	if _w2_playtest != null:
		context.w2_playtest = _w2_playtest
		for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
			context.family_rules[family] = []
	else:
		for family: StringName in V101W1BattleContent.FAMILIES:
			context.family_rules[family] = []
		context.family_passives = V101W1BattleContent.family_passives()
	return context


func _publish(profile: Dictionary, items: V101ProfileItems, next_revision: int, durable: bool = false) -> void:
	if StringName(profile.get("last_character_id", "")) != selected_id():
		_closed_receipt_prefix = 0
	_profile = profile
	_items = items
	_revision = next_revision
	if durable:
		_durable_revision = _revision
