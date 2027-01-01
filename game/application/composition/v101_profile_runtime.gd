class_name V101ProfileRuntime
extends RefCounted
## Single selected V2 profile/ownership publisher for the existing application.
## No current-entry activation, simulation loop or alternate save store.
## The existing actor is the only live HP authority.

const Offline = preload("res://game/application/composition/v101_offline.gd")
var offline: Offline
const FarmMetrics = preload("res://game/application/projection/farm_session_metrics.gd")
var _farm_metrics: FarmMetrics
const Codex = preload("res://game/application/composition/v101_codex.gd")
var _codex_revision := -1
var _codex_model := {}
var _filter_summary := ""
const Merchant := preload("res://game/application/composition/v101_merchant.gd")
const _SalvagePayouts := preload("res://game/domain/inventory/storage/v101_salvage_payouts.gd")
const _SALVAGE_WALLET_LIMIT: int = SaveWireNumbers.MAX_SAFE_INTEGER
const CODE_LAST_PLAYABLE_WEAPON: StringName = &"salvage_last_playable_weapon"
## Owner lock 04.1: five slots, each open from the start.
const ROSTER_SLOTS := 5
const CODE_ROSTER_FULL: StringName = &"roster_full"

const _W2_REWARD_ROOT_WRITES: Array[String] = ["characters", "item_instances", "next_item_counter"]
const _W2_REWARD_ROW_WRITES: Array[String] = ["level", "exp", "exp_reserve",
	"earned_attribute_points", "unspent_attribute_points", "mastery_by_family",
	"inventory", "reward_claim_ids", "first_loot_state", "wallet"]


## Composition owns awarding and state publication; the injected implementation
## provides only pure staged results on detached inputs. There is no fallback
## reward table, live actor reference, save store or writer in this contract.
class MemoryRewardBatch extends RefCounted:
	var profile: Dictionary = {}
	var receipts: Array[Dictionary] = []
	var mastery_exp: V101ConquestRewards.W2ExpCapture
	## Offers a full Pack refused; they reach the floor only if the batch publishes.
	var lost_offers: V101ConquestRewards.W2LostCapture


## An offer is a detached read from one exact verified primary. The
## facade owns at most one and consumes its confirmation once.
class FirstAdvancementOffer extends RefCounted:
	var _plan: V101FirstAdvancement.Plan
	var _primary: ProfileSaveStore.VerifiedV101Primary

	func character_id() -> StringName:
		return _plan.character_id

	func revision() -> int:
		return _plan.expected_revision

	func values() -> Dictionary:
		return {"character_id": String(character_id()), "profile_revision": revision(),
			"profession": String(_plan.class_id), "rank_id": String(_plan.rank_id),
			"level": _plan.progression().level, "refunded_points": _plan.refunded_points,
			"reserve_released_x100": _plan.reserve_released_x100}


func configure_pickup(rules: Dictionary) -> void:
	if _w2_memory_rewards != null:
		_w2_memory_rewards.pickup_rules = rules.duplicate()


class MemoryRewardStager extends RefCounted:
	var pickup_rules: Dictionary = {}

	func stage(_profile_copy: Dictionary, _owner_copy: V101ProfileItems,
			_claims_copy: Array[Dictionary], _table_copy: LevelingTable,
			_draws: RandomNumberGenerator, diag: ValidationResult) -> MemoryRewardBatch:
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_reward_bridge", "stage",
			"No trusted staging implementation was supplied.")
		return null



## Main-thread notification after a boundary write was joined (success or failure).
signal async_checkpoint_finished(saved: SaveResult)
## Loop rewards published by a transaction (LOOP_SYSTEMS 5.3), after it was accepted.
signal loop_events(events: Array[Dictionary])

var _store: ProfileSaveStore
var _catalog: Dictionary
var _profile: Dictionary = {}
var _items: V101ProfileItems
var _revision: int = 0
var _durable_revision: int = 0
## Revision published straight from the stored primary; 0 for a new or recovered profile.
var _loaded_revision: int = 0
var _menu_write_pending: bool = false
var _reward_pilot: V101ConquestRewards.Pilot
var _w2_playtest: V101W2PlaytestPolicy
var _w2_memory_rewards: MemoryRewardStager
var _w2_reward_binding_sealed := false
var _w2_mastery_binding_enabled := false
var _w2_award_in_progress := false
var _w2_rank1_bound := false
var _initialization_started := false
var _rank1_transaction_active := false
# The selected row appends receipts in phase 5. Only a positively retired
# scope may mark its existing prefix; later active-wave appends stay outside it.
var _closed_receipt_prefix: int = 0
var _floor := FloorLoot.new()
var _skill_trees: Dictionary = {} # profession -> its authored nodes, built once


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


## Trusted, explicit composition can select memory-first awards once before the
## first attempt on this runtime. A cold reopen may bind a new dependency; a live
## scope cannot change engines. Never mix with the old disk-per-kill fixture.
func bind_playtest_memory_rewards(stager: MemoryRewardStager, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if (_w2_playtest == null or stager == null or _reward_pilot != null or _w2_memory_rewards != null
			or _w2_reward_binding_sealed):
		_w2_reward_problem(diag, "binding", "One explicit W2 reward stager before this runtime's first attempt is required.")
		return false
	_w2_memory_rewards = stager
	return true



## Internal composition opt-in for the earned trial only. This binds no
## producer and never grants mastery XP. The literal owner entry does not
## request it. A future verified composition must opt in before its first run.
func bind_playtest_mastery(stager: MemoryRewardStager, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if (not uses_w2_reward_playtest() or stager == null or stager != _w2_memory_rewards
			or _w2_reward_binding_sealed or _w2_mastery_binding_enabled):
		return _w2_reward_problem(diag, "mastery_binding",
			"Mastery loadout binding requires the exact earned-trial stager before the first attempt.")
	_w2_mastery_binding_enabled = true
	return true


## W2 Base path adds Base level growth (P0-WP01); the W1/stock path keeps the zero-growth profile.
func _base_profile() -> ClassStatProfile:
	return V101W1BattleContent.w2_base_profile() if _w2_playtest != null else V101W1BattleContent.base_profile()


func uses_w2_playtest() -> bool:
	return _w2_playtest != null


func uses_w2_reward_playtest() -> bool:
	return uses_w2_playtest() and _w2_memory_rewards != null and _store != null \
		and _store.save_directory == V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY


## Separate internal capability, sealed before any initialization or save
## access. The actual F5 composer does not request it in this slice.
func bind_reward_playtest_rank1(diag: ValidationResult) -> bool:
	if diag == null or not diag.is_valid():
		return false
	if _initialization_started or _w2_rank1_bound or not uses_w2_reward_playtest():
		return _rank1_issue(diag, &"rank1_unavailable", "binding",
			"Rank I is available only to an explicitly initialized earned-reward trial.")
	_w2_rank1_bound = true
	return true


func uses_reward_playtest_rank1() -> bool:
	return _w2_rank1_bound and uses_w2_reward_playtest()


func initialize(initial_seed: int) -> SaveLoadResult:
	_initialization_started = true
	if _store.save_directory == V101W2PlaytestPolicy.REWARD_SAVE_DIRECTORY and not uses_w2_reward_playtest():
		var rejected := SaveLoadResult.new()
		_w2_reward_problem(rejected.diagnostics, "binding", "The reward trial requires its memory-first stager before any save access.")
		return rejected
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
	_loaded_revision = 1 if loaded.status == SaveLoadResult.STATUS_LOADED else 0
	return loaded


func is_ready() -> bool:
	return _items != null


func revision() -> int:
	return _revision


func durable_revision() -> int:
	if _store != null:
		_store.poll_async()
	return _durable_revision


## A write still in flight is NOT durable: this stays true until the worker is joined and committed.
func has_checkpoint_changes() -> bool:
	if _store != null:
		_store.poll_async()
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


## Detached scalar projection without copying the profile, receipt ledger or item graph.
func dashboard_owner_facts() -> Dictionary:
	if not is_ready():
		return {"available": false}
	var row: Dictionary = _profile.get("characters", {}).get(String(selected_id()), {})
	if not _is_playable(row):
		return {"available": false}
	return {"available": true, "level": int(row.get("level", 1)),
		"wallet": {"gold": int(row.wallet.gold), "cogs": int(row.wallet.cogs)},
		"pack_count": row.inventory.size(), "pack_limit": V101ProfileItems.PACK_CAPACITY,
		"profile_revision": _revision, "durable_revision": _durable_revision,
		"checkpoint_pending": _store.has_pending_async(),
		"checkpoint_dirty": _revision != _durable_revision or _closed_receipt_prefix > 0,
		"rank_id": String(row.rank_id), "profession": String(row.class_id), "exp_scale": ProgressionRecord.POINTS_X100_SCALE}


## Detached reader view. `world_progress` is the derived Area 01 shape that W2
## readers use; writes and candidate comparisons use `_stored_row()`.
func selected_row() -> Dictionary:
	var row := _stored_row()
	if row.has("world_progress"):
		row["world_progress"] = WorldProgressionState.legacy_view(row["world_progress"])
	return row


func _stored_row() -> Dictionary:
	var row: Dictionary = _profile.get("characters", {}).get(String(selected_id()), {})
	return row.duplicate(true)


## Detached v4 `world_progress` with every area row (the Loop Director reads per-area facts).
func loop_world() -> Dictionary:
	return _stored_row().get("world_progress", {})


## Detached `character.loop.director` of the selected Base character; empty otherwise.
func loop_director_record() -> Dictionary:
	if not has_selected_playable():
		return {}
	return _stored_row().get("loop", {}).get("director", {})


## Merges director fields (and setting fields) into the in-memory profile. The next normal
## checkpoint writes it; callers that need it durable now run that checkpoint themselves.
## Returns false, changing nothing, when the result would not be a valid v4 loop block.
func note_loop_director(patch: Dictionary) -> bool:
	if not has_selected_playable() or _menu_write_pending or _rank1_transaction_active:
		return false
	var row := _stored_row()
	var block: Dictionary = row.get("loop", {}).duplicate(true)
	var director: Dictionary = block.get("director", {})
	var changed := false
	for key: String in patch:
		if key == "settings":
			for setting: String in patch[key]:
				if not director["settings"].has(setting) or typeof(director["settings"][setting]) != typeof(patch[key][setting]):
					return false
				changed = changed or director["settings"][setting] != patch[key][setting]
				director["settings"][setting] = patch[key][setting]
		elif director.has(key):
			changed = changed or director[key] != patch[key]
			director[key] = patch[key]
		else:
			return false
	if not changed:
		return true
	if not V101LoopSaveBlocks.valid_loop(block, row["world_progress"]["area_unlocks"]):
		return false
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(selected_id())]["loop"] = block
	_publish(candidate, _items, _revision + 1)
	return true


func select_character(id: StringName, expected_revision: int, safe_boundary: bool,
		diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	if not _items.character_ids().has(id) or not _is_playable(_profile["characters"].get(String(id), {})):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "selected_character_id",
			"An existing playable character is required for selection.")
		return false
	if id == selected_id():
		return true
	var candidate := _profile.duplicate(true)
	candidate["last_character_id"] = String(id)
	var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	_publish(candidate, _items, _revision + 1, true)
	return true


## Creates the next Base row with its one-time starters and selects it in one durable write.
## A replayed or stale revision, a full roster or a failed save changes nothing; rows beyond the
## five slots are kept and only block further creation.
func create_character(expected_revision: int, safe_boundary: bool, run_seed: int,
		diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	if _profile["characters"].size() >= ROSTER_SLOTS:
		diag.add(CODE_ROSTER_FULL, "v101_profile_runtime", "characters", "All five character slots are in use.")
		return false
	var candidate := _profile.duplicate(true)
	if not V101ProfileBootstrap.stage_base_character(candidate, run_seed, _catalog, _w2_playtest, diag):
		return false
	var owner := V101ItemWireCodec.decode(candidate, _catalog, diag)
	if owner == null or not diag.is_valid():
		return false
	var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	_publish(candidate, owner, _revision + 1, true)
	return true


func menu_loadout(operation: StringName, id: StringName, expected_revision: int,
		safe_boundary: bool, diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	var context := _context(diag)
	if context == null:
		return false
	var result := V101LoadoutTransaction.checkpoint_menu_command(_items, _stamp(_profile.duplicate(true)), _revision,
		expected_revision, context, _stat_profile(selected_row()), operation, id, safe_boundary, _store, diag)
	if result.is_empty():
		return false
	_publish(result.profile, result.items, result.revision, true)
	return true


## Spend min(step, unspent) earned points in one save, at the same durable boundary as other Base
## menu edits (V101-D105).
func menu_allocate_attribute(attribute: StringName, expected_character: StringName,
		expected_revision: int, safe_boundary: bool, diag: ValidationResult, step: int = 1) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	if not uses_w2_reward_playtest() or expected_character != selected_id():
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "attributes",
			"Allocation requires the selected playable character in the rewarded playtest.")
		return false
	var context := _context(diag)
	if context == null:
		return false
	if not AttributeAllocation.STEPS.has(step) \
			or not context.allocation.allocate(attribute, mini(step, context.allocation.unspent())):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "attributes",
			"A supported attribute, a supported step and an unspent point are required.")
		return false
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(expected_character)]
	row["attribute_allocations"] = context.allocation.allocations()
	row["unspent_attribute_points"] = context.allocation.unspent()
	return _commit_menu_update(candidate, _items, expected_revision, diag)


## One Rank I skill command (SkillLoadoutTransaction) at the same durable boundary: points,
## ranks, slots and a respec's gold are published only after one save holds them all. Refusal order: safe boundary,
## character, revision, then the transaction's reasons.
func menu_skill(operation: StringName, skill_id: StringName, slot: int, expected_character: StringName,
		expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	return _menu_skill_update(SkillLoadoutTransaction.stage.bind(operation, skill_id, slot),
		expected_character, expected_revision, safe_boundary, diag)


func menu_skill_loadout(ordered_slots: Array, expected_character: StringName,
		expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	return _menu_skill_update(SkillLoadoutTransaction.stage_loadout.bind(ordered_slots),
		expected_character, expected_revision, safe_boundary, diag)


func _menu_skill_update(stage: Callable, expected_character: StringName, expected_revision: int,
		safe_boundary: bool, diag: ValidationResult) -> bool:
	_settle()
	if safe_boundary and (not uses_w2_reward_playtest() or expected_character != selected_id()
			or not has_selected_playable()):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "skills",
			"Skills require the selected playable character in the rewarded playtest.")
		return false
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	var staged: SkillLoadoutTransaction.Staged = stage.call(_stored_row())
	if not staged.accepted:
		diag.add(staged.reason, "v101_profile_runtime", "skills", "Skill command refused.")
		return false
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(expected_character)] = staged.row
	return _commit_menu_update(candidate, _items, expected_revision, diag)


## W3-11 read model of the selected ranked character's build; empty for any other.
func skill_build() -> Dictionary:
	if not has_selected_playable():
		return {}
	var row := _stored_row()
	if not _is_ranked(row):
		return {}
	return {"profession": String(row["class_id"]), "rank_id": String(row["rank_id"]), "level": int(row["level"]),
		"points": int(row["skill_points"]), "learned": row["learned_skills"],
		"loadout": row["skill_loadout"],
		"known_capstones": row["known_capstones"], "skill_books": SkillLoadoutTransaction.skill_books(row),
		"available": SkillLoadoutTransaction.available(_skill_tree(StringName(row["class_id"]))),
		"character_id": String(selected_id()), "weapon_family": String(weapon_family()),
		"mastery_by_family": row["mastery_by_family"].duplicate(),
		"revision": _revision,
		"respec_cost": SkillLoadoutTransaction.respec_cost(int(row["level"])),
		"gold": int(row["wallet"]["gold"])}


## The selected row's class id without copying the row (read on every HUD refresh).
func selected_class() -> StringName:
	return StringName(_profile.get("characters", {}).get(String(selected_id()), {}).get("class_id", ""))


func _skill_tree(profession: StringName) -> Array[SkillNodeDef]:
	if not _skill_trees.has(profession):
		_skill_trees[profession] = V101SkillCatalog.for_class(profession)
	return _skill_trees[profession]


## An equipped/Pack weapon on any playable Base, or a withdrawable Stash weapon,
## keeps an entry into Conquest. Read the same catalog as the Start boundary.
func protects_last_weapon(id: StringName) -> bool:
	if not _supports_weapon(id):
		return false
	var stash := stash_ids()
	for character: StringName in _items.character_ids():
		var row: Dictionary = _profile["characters"][String(character)]
		if not _is_playable(row):
			continue
		var candidates := _items.inventory(character)
		candidates.erase(id)
		if candidates.size() < V101ProfileItems.PACK_CAPACITY:
			candidates.append_array(stash)
		candidates.append(StringName(_items.equipment(character).get(&"weapon", &"")))
		for alternative: StringName in candidates:
			if _supports_weapon(alternative, row):
				return false
	return true


## Never publish a removed item or credited wallet before the durable checkpoint.
func codex_model() -> Dictionary:
	if not has_selected_playable():
		return {}
	if _codex_revision != revision():
		_codex_model = Codex.project(_stored_row(), _items, _catalog, _filter_summary)
		_codex_revision = revision()
	return _codex_model.duplicate(true)


func filter_enabled() -> bool:
	return has_selected_playable() and _stored_row().economy.filter


func disable_run_filter(character: StringName, expected_revision: int, diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, true, diag) or character != selected_id() or not filter_enabled():
		return false
	var candidate := _profile.duplicate(true)
	candidate.characters[String(character)].economy.filter = false
	_publish(candidate, _items, _revision + 1)
	return true


func codex_command(operation: StringName, value: String, character: StringName, expected_revision: int,
		diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, true, diag) or not has_selected_playable() or character != selected_id():
		return false
	var candidate := _profile.duplicate(true)
	var data: Dictionary = candidate.characters[String(character)].economy
	match operation:
		&"pin":
			if not value.is_empty() and not codex_model().pages.any(func(page: Dictionary) -> bool:
					return page.pinnable and page.id == value):
				return false
			data.pin = value
		&"title":
			if not Codex.earned(data, value):
				return false
			data.title = value
		&"filter":
			if value not in ["on", "off"]:
				return false
			data.filter = value == "on"
		_:
			return false
	return _commit_menu_update(candidate, _items, expected_revision, diag)


func commit_tactics(draft: Dictionary, expected_revision: int, diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, true, diag) or not has_selected_playable():
		return false
	var candidate := _profile.duplicate(true)
	candidate.characters[String(selected_id())].tactical_rules = draft.duplicate(true)
	return _commit_menu_update(candidate, _items, expected_revision, diag)


func gear_quote(id: StringName) -> Dictionary:
	if not has_selected_playable():
		return {}
	var location := "pack" if inventory_ids().has(id) else "equipped" if equipped_items().values().has(id) else "stash"
	if location == "stash" and not stash_ids().has(id):
		return {}
	var owned := item(id)
	if owned == null:
		return {}
	var template: V101ItemTemplate = _catalog[owned.template_id()]
	var worn := item(equipped_items().get(template.slot_id, &""))
	var wallet: Dictionary = selected_row()["wallet"]
	var level := owned.enhancement
	var cost := V101ItemInstance.price(template.tier, level + 1) if level < owned.cap() else Vector2i.ZERO
	var reason := ""
	if location == "stash":
		reason = "Move this item to the Pack first."
	elif level >= owned.cap():
		reason = "Maximum enhancement reached."
	elif int(wallet.gold) < cost.x or int(wallet.cogs) < cost.y:
		reason = "Not enough gold or cogs."
	var comparison: Array[Dictionary] = []
	var rolls := owned.effective_main()
	var next := owned.effective_main(mini(owned.cap(), level + 1))
	for i: int in rolls.size():
		var roll := rolls[i]
		var equipped := 0
		if worn != null:
			for other: ItemRolledValue in worn.effective_main():
				if other.stat_id == roll.stat_id and other.kind == roll.kind:
					equipped += other.value
		var first := 0
		for n: int in range(level + 1, owned.cap() + 1):
			if owned.effective_main(n)[i].value != roll.value:
				first = n
				break
		comparison.append({"stat_id": roll.stat_id, "kind": roll.kind, "current": roll.value,
			"equipped": equipped, "next": next[i].value, "first_change": first})
	return {"id": id, "character": selected_id(), "revision": revision(), "location": location,
		"level": level, "cap": owned.cap(), "locked": owned.locked, "policy": 1,
		"gold": cost.x, "cogs": cost.y, "wallet_gold": int(wallet.gold), "wallet_cogs": int(wallet.cogs),
		"score": owned.score(), "equipped_score": worn.score() if worn != null else 0,
		"comparison": comparison, "reason": reason}


func commit_gear(quote: Dictionary, operation: StringName, diag: ValidationResult) -> bool:
	_settle()
	if not quote.get("id") is StringName or not quote.get("revision") is int \
			or not _check_menu(quote.revision, true, diag):
		return false
	var current := gear_quote(quote.id)
	if current.is_empty() or current != quote or (operation == &"enhance" and current.reason != ""):
		return false
	var staged := _items.stage_gear(current.character, current.id, operation, diag)
	if staged == null or not diag.is_valid():
		return false
	var candidate := _profile.duplicate(true)
	candidate.merge(V101ItemWireCodec.encode_item_fields(staged, diag), true)
	if not diag.is_valid():
		return false
	if operation == &"enhance":
		var row: Dictionary = candidate.characters[String(current.character)]
		row.wallet.gold = str(int(row.wallet.gold) - int(current.gold))
		row.wallet.cogs = str(int(row.wallet.cogs) - int(current.cogs))
		_note_board(row, {"type": "enhance"})
	return _commit_menu_update(candidate, staged, current.revision, diag)


func menu_salvage_pack(id: StringName, expected_character: StringName, expected_revision: int,
		safe_boundary: bool, diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	var staged := _stage_salvage(id, expected_character, safe_boundary, diag)
	if staged.is_empty():
		return false
	if not _commit_menu_update(staged.profile, staged.items, expected_revision, diag):
		return false
	_announce_loop(staged.unlocked)
	return true


## Salvage during a run: one in-memory publication, written by the next normal checkpoint.
## The item never leaves the Pack without its payout, and no live stat depends on a Pack item.
## The last-weapon guard still runs, but cannot trigger here: a run needs an equipped weapon,
## which counts as the remaining one and cannot be salvaged.
func run_salvage_pack(id: StringName, expected_character: StringName, diag: ValidationResult) -> bool:
	_settle()
	if not diag.is_valid() or not _run_writable():
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "salvage", "Profile is busy.")
		return false
	var staged := _stage_salvage(id, expected_character, true, diag)
	if staged.is_empty() or not _publish_run_items(staged, diag):
		return false
	_announce_loop(staged.unlocked)
	return true


## The one salvage candidate of menu and run: {profile, items, unlocked, loop_base}; empty
## with `diag` when refused. Nothing is published here.
func _stage_salvage(id: StringName, expected_character: StringName, safe_boundary: bool,
		diag: ValidationResult) -> Dictionary:
	var character := selected_id()
	if character != expected_character or not has_selected_playable():
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "salvage",
			"Salvage requires the confirmed selected playable character.")
		return {}
	if _items.inventory(character).has(id) and protects_last_weapon(id):
		diag.add(CODE_LAST_PLAYABLE_WEAPON, "v101_profile_runtime", "salvage.item",
			"Keep at least one weapon that a playable character can equip.")
		return {}
	var staged := _items.stage_salvage_pack(character, id, safe_boundary, diag)
	if staged == null:
		return {}
	var owned := _items.item(id)
	if owned == null:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "salvage.item",
			"Salvage requires a validated committed item.")
		return {}
	var payout := _SalvagePayouts.for_quality(owned.quality_id())
	if payout.x <= 0 or payout.y <= 0:
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, "v101_profile_runtime", "salvage.quality",
			"No salvage payout for this quality.")
		return {}
	var wallet := _salvage_wallet_credit(selected_row().get("wallet"), payout, diag)
	if wallet.is_empty():
		return {}
	var fields := V101ItemWireCodec.encode_item_fields(staged, diag)
	if not diag.is_valid():
		return {}
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(character)]
	row.merge(V101ItemWireCodec.encode_location(staged, character), true)
	row["wallet"] = wallet
	candidate.merge(fields, true)
	var loop_base := _loop_fields(row) # Keeps the payout if a loop write is refused.
	var unlocked := _grant_milestones(row, ["ms.first_salvage"])
	_note_board(row, {"type": "salvage"})
	_queue_first_clears(row)
	return {"profile": candidate, "items": staged, "unlocked": unlocked, "loop_base": loop_base}


func _commit_menu_update(candidate: Dictionary, staged: V101ProfileItems,
		expected_revision: int, diag: ValidationResult) -> bool:
	if staged.next_item_counter() > _items.next_item_counter() and candidate.characters.has(String(selected_id())):
		Codex.recover(candidate.characters[String(selected_id())], staged)
	_menu_write_pending = true
	var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
	_menu_write_pending = false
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


## Menu and reward transactions own the profile while they apply.
func _run_writable() -> bool:
	return (has_selected_playable() and not _menu_write_pending and not _rank1_transaction_active
		and not _w2_award_in_progress and _revision < V101ProfileItems.MAX_SAFE_COUNTER)


## Validates and publishes a run-time item change in memory. A refused loop write is
## dropped, as for kill rewards; the item and wallet change stay together.
func _publish_run_items(staged: Dictionary, diag: ValidationResult) -> bool:
	var candidate: Dictionary = staged.profile
	var check := _store.validate_v101_candidate(candidate)
	if not check.is_valid():
		var row: Dictionary = candidate["characters"][String(selected_id())]
		row.merge(staged.loop_base, true)
		staged.unlocked.clear()
		check = _store.validate_v101_candidate(candidate)
	if not check.is_valid():
		diag.merge(check)
		return false
	_publish(candidate, staged.items, _revision + 1)
	return true


## Detached rows of the run-only floor, oldest first.
func floor_loot_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry: FloorLoot.Entry in _floor.entries():
		rows.append({"floor_id": entry.floor_id, "template_id": String(entry.template_id),
			"quality_id": String(entry.quality_id), "family_id": String(entry.family_id),
			"slot_id": String(entry.slot_id), "position": entry.position})
	return rows


func clear_floor_loot() -> void:
	_floor.clear()
	if _farm_metrics != null:
		_farm_metrics.floor_cleared()


## Uses the current automatic pickup preferences for a guarded death departure.
## All admission, roll preservation and removal still go through the normal staged publication.
func pick_up_fallback_floor_loot(character: StringName, expected_revision: int) -> bool:
	if character != selected_id() or expected_revision != revision():
		return false
	if _w2_memory_rewards == null:
		return true
	var eligible: Array[int] = []
	for entry: FloorLoot.Entry in _floor.entries():
		if entry.character_id == character and _items.matches_pickup(
				entry.template_id, entry.quality_id, _w2_memory_rewards.pickup_rules):
			eligible.append(entry.floor_id)
	return eligible.is_empty() or pick_up_floor_loot(eligible, ValidationResult.new()).reason != &"invalid_state"


## Admits floor entries in the given order until the Pack is full, as one publication. An entry
## leaves the floor only after its item is published. Returns {reason, item_ids}.
func pick_up_floor_loot(floor_ids: Array[int], diag: ValidationResult) -> Dictionary:
	_settle()
	var picked: Array[String] = []
	if not diag.is_valid() or not _run_writable():
		return {"reason": &"invalid_state", "item_ids": picked}
	var character := selected_id()
	var owner := _items
	var taken: Array[int] = []
	var qualities: Array[String] = []
	var reason: StringName = &"floor_item_gone"
	for floor_id: int in floor_ids:
		var entry := _floor.find(floor_id)
		if entry == null or entry.character_id != character:
			continue
		if owner.inventory(character).size() >= V101ProfileItems.PACK_CAPACITY:
			reason = &"pack_full"
			break
		var next := owner.stage_admit(character, entry.template_id, entry.quality_id,
			entry.main, entry.affixes, diag)
		if next == null:
			return {"reason": &"invalid_state", "item_ids": [] as Array[String]}
		owner = next
		taken.append(floor_id)
		picked.append(String(owner.inventory(character).back()))
		qualities.append(String(entry.quality_id))
	if taken.is_empty():
		return {"reason": reason, "item_ids": picked}
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(character)]
	candidate.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
	row.merge(V101ItemWireCodec.encode_location(owner, character), true)
	Codex.recover(row, owner)
	var loop_base := _loop_fields(row)
	var reached: Array[String] = []
	for quality: String in qualities:
		reached.append_array(MilestoneRules.item(quality))
	var staged := {"profile": candidate, "items": owner, "loop_base": loop_base,
		"unlocked": _grant_milestones(row, reached)}
	if not diag.is_valid() or not _publish_run_items(staged, diag):
		return {"reason": &"invalid_state", "item_ids": [] as Array[String]}
	for floor_id: int in taken:
		_floor.remove(floor_id)
	if _farm_metrics != null:
		_farm_metrics.floor_picked(taken)
	_announce_loop(staged.unlocked)
	return {"reason": &"ok", "item_ids": picked}


## Called only after the reward batch published. An offer reaches the floor when its own public
## receipt says the full Pack refused it and the authored rolls still make a valid item.
func _drop_to_floor(lost: V101ConquestRewards.W2LostCapture, step: StepResult,
		events: Array[Dictionary]) -> void:
	if lost == null or lost.entries().is_empty():
		return
	var positions: Dictionary = {}
	for event: SimEvent in step.events:
		if event.type == SimEvent.ACTOR_DIED:
			positions[event.actor.actor_id] = event.death_position
	for offer: V101ConquestRewards.W2LostOffer in lost.entries():
		var receipt: Dictionary = {}
		for event: Dictionary in events:
			if event["spawn_id"] == String(offer.spawn_id):
				receipt = event
		var template: V101ItemTemplate = _catalog.get(offer.template_id)
		if (receipt.is_empty() or receipt.has("loot_floor_id") or template == null
				or receipt.get("loot_rejection_reason") not in [String(V101ProfileItems.CODE_FULL), "manual_pickup"]
				or V101ItemInstance.create(&"item_1", template, offer.quality_id, template.roll_schema_version,
					offer.main, offer.affixes, ValidationResult.new()) == null):
			continue
		var entry := FloorLoot.Entry.new()
		entry.character_id = selected_id()
		entry.template_id = offer.template_id
		entry.quality_id = offer.quality_id
		entry.family_id = template.weapon_family_id
		entry.slot_id = template.slot_id
		entry.position = positions.get(offer.actor_id, Vector2.ZERO)
		entry.main.assign(offer.main)
		entry.affixes.assign(offer.affixes)
		receipt["loot_floor_id"] = _floor.add(entry)
		if _farm_metrics != null:
			_farm_metrics.floor_added(int(receipt["loot_floor_id"]))


## The live exception is an occupied, eligible weapon replacement.
## A detached scope for the existing phase-zero loadout transaction.
## The equipped identity must still match when a running action finishes.
func live_wearable(operation: StringName, id: StringName) -> Dictionary:
	if not uses_w2_playtest() or not has_selected_playable():
		return {}
	var slot := id
	if operation == &"equip":
		if not inventory_ids().has(id):
			return {}
		var row := _inspection_row(id)
		if not row.get("equip_eligible", false):
			return {}
		slot = StringName(row.slot_id)
	elif operation != &"unequip" or inventory_ids().size() >= V101ProfileItems.PACK_CAPACITY:
		return {}
	if slot == &"weapon" or not V101ItemTemplate.SLOT_ORDER.has(slot):
		return {}
	var outgoing: StringName = equipped_items().get(slot, &"")
	if operation == &"unequip" and outgoing == &"":
		return {}
	return {"operation": operation, "incoming": id, "slot": slot, "outgoing": outgoing}


func can_swap_live_weapon(outgoing: StringName, incoming: StringName) -> bool:
	if not has_selected_playable() or outgoing == &"" or incoming == &"" or outgoing == incoming:
		return false
	if equipped_items().get(&"weapon") != outgoing or not inventory_ids().has(incoming):
		return false
	var row: Dictionary = _profile["characters"][String(selected_id())]
	return _supports_weapon(outgoing, row) and _supports_weapon(incoming, row)


func _supports_weapon(id: StringName, character_row: Dictionary = {}) -> bool:
	var stored := item(id)
	var template: V101ItemTemplate = _catalog.get(stored.template_id()) if stored != null else null
	if template == null or template.slot_id != &"weapon":
		return false
	if not character_row.is_empty() and not template.is_eligible(StringName(character_row["class_id"]),
			StringName(character_row["rank_id"]), int(character_row["level"])):
		return false
	var family := template.weapon_family_id
	if _w2_playtest == null:
		return V101W1BattleContent.FAMILIES.has(family)
	if (not V101ItemTemplate.supports_weapon_family(family)
			or stored.roll_schema_version() != V101ItemTemplate.ROLL_SCHEMA_V2):
		return false
	var template_id := stored.template_id()
	return template_id == V101W2TrialWeaponDefinitions.schema2_template_id(family) \
		or template_id == V101CinderEquipmentContent.template_id(family) \
		or template_id == V101AbbeyEquipmentContent.template_id(family) \
		or template_id == V101RustEquipmentContent.template_id(family, false, 2) \
		or template_id == V101RustEquipmentContent.template_id(family, false, 3) \
		or template_id == V101RustEquipmentContent.template_id(family, false, 4) \
		or template_id == V101RustEquipmentContent.template_id(family, false, 5)


## Called by the selected live actor's trusted phase-0 transaction. Use the
## current revision/rolls/rewards, not the full profile from the old Pack view.
func checkpoint_live_weapon(outgoing: StringName, incoming: StringName, host: SimulationHost,
		actor_ref: ActorRef, prepare_binding: Callable, diag: ValidationResult,
		gear_view: Dictionary = {}) -> bool:
	_settle()
	var operation := StringName(gear_view.get("operation", "equip"))
	var eligible: bool = can_swap_live_weapon(outgoing, incoming) if gear_view.is_empty() else (
		gear_view == live_wearable(operation, incoming) and outgoing == gear_view.outgoing)
	if (host == null or host.attempt_id() != selected_attempt_counter()
			or not host.can_prepare_weapon_rebind(actor_ref) or not prepare_binding.is_valid()
			or not eligible):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "live_weapon", "Weapon or actor no longer eligible.")
		return false
	var context := _context(diag, {}, host.attempt_id(), actor_ref)
	if context == null:
		return false
	var actor := host.actor_state(actor_ref)
	var prefix := _closed_receipt_prefix
	var retire := prefix > 0 and prefix <= _receipt_count()
	var staged_profile := _without_receipt_prefix(prefix) if retire else _profile
	var guarded_prepare := func(candidate: Variant, binding_diag: ValidationResult) -> Callable:
		var completed: Callable = prepare_binding.call(candidate, binding_diag)
		if not host.weapon_rebind_in_progress():
			binding_diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "live_weapon", "Prepared host ticket is required for publication.")
			return Callable()
		return completed
	var result := V101LoadoutTransaction.checkpoint_command(_items, _stamp(staged_profile.duplicate(true)), _revision, _revision,
		actor, context, operation, incoming, true, _store, diag, guarded_prepare)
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
	var row := selected_row()
	return StatCalculator.calculate_v101(_stat_profile(row), int(row["level"]), rows, diag)


func playtest_binding(diag: ValidationResult, expected_attempt: int = -1) -> V101W2PlaytestPolicy.BoundLoadout:
	if not uses_w2_playtest() or not has_selected_playable():
		return null
	var context := _context(diag, {}, expected_attempt)
	if context == null:
		return null
	return V101LoadoutTransaction.resolve_playtest_binding(_items, context, diag)


## Detached menu evidence only. It does not mint an offer or authorize
## a save; prepare/confirm still verify their own exact primary.
func first_advancement_status() -> Dictionary:
	if not uses_reward_playtest_rank1() or not is_ready():
		return {}
	var row := selected_row()
	var out := {"class_id": StringName(row["class_id"]), "rank_id": StringName(row["rank_id"]),
		"level": int(row["level"]), "reserve_x100": int(row["exp_reserve"]),
		"verified_primary": false, "foundation": &"unknown", "durable_revision": 0,
		"reason": &"unavailable", "professions": {}}
	var changed := has_checkpoint_changes()
	var world := loop_world()
	if changed:
		out.reason = &"pending"
		if world.get("foundation_complete", false):
			out.foundation = &"pending_save"
		return out
	var diag := ValidationResult.new()
	var primary := _store.capture_verified_v101_primary(diag)
	if primary == null or primary.data() != _profile or _durable_revision <= 0:
		out.reason = &"recovery_only"
		return out
	out.verified_primary = true
	if not world.get("foundation_complete", false):
		out.foundation = &"not_cleared"
	elif V101FirstAdvancement.from_durable_world(selected_id(), _durable_revision, world, diag) != null:
		out.foundation = &"durable_clear"
		out.durable_revision = _durable_revision
	if _is_ranked(row):
		out.reason = &"already_specialized"
	elif _is_base(row):
		if int(row["level"]) < AttributeAllocation.BASE_CAP:
			out.reason = &"level_insufficient"
		elif out.foundation != &"durable_clear":
			out.reason = &"pending"
		else:
			out.reason = &"equipment_incompatible"
			for profession: StringName in V101ItemTemplate.CLASSES:
				if profession == &"base":
					continue
				var eligibility := ValidationResult.new()
				var allowed := _items.validate_eligibility(selected_id(), profession,
					AttributeAllocation.RANK_1, int(row["level"]), eligibility)
				out.professions[profession] = &"eligible" if allowed else &"equipment_incompatible"
				if allowed:
					out.reason = &"eligible"
	return out


## Readiness is requested on a specific menu choice, not on every render.
## A backup-only recovery never supplies a quote or substitutes its data.
func prepare_first_advancement(character: StringName, profession: StringName,
		expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> FirstAdvancementOffer:
	_settle()
	if not _rank1_scope(character, expected_revision, safe_boundary, diag):
		return null
	_rank1_transaction_active = true
	var staged := _stage_rank1(character, profession, expected_revision, null, diag)
	_rank1_transaction_active = false
	return staged.get("offer")


func confirm_first_advancement(offer: FirstAdvancementOffer, safe_boundary: bool,
		diag: ValidationResult) -> bool:
	_settle()
	if diag == null or not diag.is_valid():
		return false
	if offer == null or offer._plan == null or offer._primary == null:
		return _rank1_issue(diag, &"rank1_stale", "confirmation", "A current exact quote is required.")
	if not _rank1_scope(offer.character_id(), offer.revision(), safe_boundary, diag):
		return false
	_rank1_transaction_active = true
	var staged := _stage_rank1(offer.character_id(), offer._plan.class_id,
		offer.revision(), offer._primary, diag)
	var accepted := false
	if not staged.is_empty() and staged.offer.values() == offer.values():
		var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(staged.profile)), offer._primary)
		diag.merge(saved.diagnostics)
		if saved.succeeded():
			_publish(staged.profile, staged.owner, _revision + 1, true)
			_announce_loop(staged.unlocked)
			accepted = true
	elif diag.is_valid():
		_rank1_issue(diag, &"rank1_stale", "confirmation", "The original quote changed.")
	_rank1_transaction_active = false
	return accepted


func _rank1_scope(character: StringName, revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	if diag == null or not diag.is_valid():
		return false
	if not uses_reward_playtest_rank1():
		return _rank1_issue(diag, &"rank1_unavailable", "binding", "The earned trial rank capability is not bound.")
	if not _check_menu(revision, safe_boundary, diag):
		return false
	if character != selected_id() or not has_selected_base() or has_checkpoint_changes() or _durable_revision <= 0:
		return _rank1_issue(diag, &"rank1_stale", "scope",
			"Select the same clean, durably committed Base character.")
	return true


func _stage_rank1(character: StringName, profession: StringName, revision: int,
		expected_primary: ProfileSaveStore.VerifiedV101Primary, diag: ValidationResult) -> Dictionary:
	var primary := _store.capture_verified_v101_primary(diag)
	if primary == null:
		return {}
	var candidate := primary.data()
	if candidate != _profile or (expected_primary != null and not expected_primary.matches(primary)):
		_rank1_issue(diag, ProfileSaveStore.CODE_V101_PRIOR_PRIMARY, "primary",
			"The exact verified primary must still match the current profile and quote.")
		return {}
	var row: Dictionary = candidate["characters"][String(character)]
	var foundation := V101FirstAdvancement.from_durable_world(
		character, _durable_revision, row["world_progress"], diag)
	var record := ProgressionRecord.from_dict(row, ExpFixtureData.w1_table(), diag)
	var allocation := AttributeAllocation.restore(int(row["level"]), &"base", int(row["earned_attribute_points"]),
		row["attribute_allocations"], int(row["unspent_attribute_points"]), diag)
	if foundation == null or record == null or allocation == null or not diag.is_valid():
		return {}
	var character_input := V101FirstAdvancement.capture_character(character, revision, &"base", &"base",
		record, allocation, int(row["exp_reserve"]), diag)
	# No authored Rank I leveling policy is bound: leave the entire reserve banked.
	var plan := V101FirstAdvancement.stage(character_input, foundation, profession, null, diag)
	if plan == null:
		return {}
	var progress := plan.progression()
	var refunded := plan.allocation()
	var eligibility := ValidationResult.new()
	if not _items.validate_eligibility(character, plan.class_id, plan.rank_id, progress.level, eligibility):
		_rank1_issue(diag, &"rank1_equipment_incompatible", "equipment",
			"Choose a profession compatible with the equipped item; no item will be relocated.")
		return {}
	row["class_id"] = String(plan.class_id)
	row["rank_id"] = String(plan.rank_id)
	row["level"] = progress.level
	row["exp"] = progress.exp_points
	row["exp_reserve"] = plan.reserve_remaining_x100
	row["earned_attribute_points"] = refunded.earned()
	row["unspent_attribute_points"] = refunded.unspent()
	row["attribute_allocations"] = refunded.allocations()
	var catalog := WorldProgressionState.durable_catalog()
	var world := WorldProgressionState.from_wire_snapshot(row["world_progress"], catalog)
	if world.unlock_eligible(catalog, progress.level, plan.rank_id):
		row["world_progress"] = world.wire_snapshot(catalog)
	var unlocked := _grant_milestones(row, MilestoneRules.transitions(_stored_row(), row))
	diag.merge(_store.validate_v101_candidate(candidate))
	if not diag.is_valid():
		return {}
	var owner := V101ItemWireCodec.decode(candidate, _catalog, diag)
	if owner == null or not diag.is_valid():
		return {}
	var offer := FirstAdvancementOffer.new()
	offer._plan = plan
	offer._primary = primary
	return {"offer": offer, "profile": candidate, "owner": owner, "unlocked": unlocked}


static func _rank1_issue(diag: ValidationResult, kind: StringName, field: String, message: String) -> bool:
	diag.add(kind, "first_advancement", field, message)
	return false


## Display facts of the selected character's next promotion (V101-D91/D92); empty for Base, the
## top rank and an unbound route. It authorizes nothing: `prepare_rank_up` checks again.
func rank_up_status() -> Dictionary:
	if not uses_reward_playtest_rank1() or not is_ready():
		return {}
	var row := _stored_row()
	if not _is_ranked(row):
		return {}
	var target := RankRules.next(StringName(row["rank_id"]))
	var need := AdvancementGate.requirements(target)
	if need.is_empty():
		return {}
	var saved := not has_checkpoint_changes()
	var facts := AdvancementGate.capture(selected_id(), _durable_revision, row,
		GearScore.of_character(_items, selected_id()))
	var missing := AdvancementGate.missing(target, facts)
	var requirements: Array[Dictionary] = []
	var values := {AdvancementGate.MISSING_LEVEL: [facts.level, need.level],
		AdvancementGate.MISSING_AREA_CLEAR: [int(facts.cleared_area_ids.has(need.area_clear)),
			int(need.area_clear != &"")],
		AdvancementGate.MISSING_RIFT_FLOOR: [facts.rift_best_floor, need.rift_floor],
		AdvancementGate.MISSING_FRAGMENTS: [facts.class_fragments, need.class_fragments],
		AdvancementGate.MISSING_GEAR_SCORE: [facts.gear_score, need.gear_score]}
	for id: StringName in values:
		if int(values[id][1]) > 0:
			requirements.append({"id": id, "have": values[id][0], "need": values[id][1],
				"met": not missing.has(id)})
	return {"character_id": String(selected_id()), "profile_revision": _revision,
		"profession": String(row["class_id"]), "target_rank": String(target),
		"requirements": requirements, "saved": saved, "ready": saved and missing.is_empty(),
		"refunded_points": int(row["earned_attribute_points"]) - int(row["unspent_attribute_points"])}


## Equipped Gear Score of the selected character (V101-D94), for display.
func gear_score() -> int:
	return GearScore.of_character(_items, selected_id())


## One quote for Rank II or III; `confirm_rank_up` stages it again from the same verified save.
func prepare_rank_up(character: StringName, expected_revision: int, safe_boundary: bool,
		diag: ValidationResult) -> FirstAdvancementOffer:
	_settle()
	if not _rank_up_scope(character, expected_revision, safe_boundary, diag):
		return null
	_rank1_transaction_active = true
	var staged := _stage_rank_up(character, expected_revision, null, diag)
	_rank1_transaction_active = false
	return staged.get("offer")


## V101-D95: one save holds the whole promotion; a refused or failed write changes nothing.
func confirm_rank_up(offer: FirstAdvancementOffer, safe_boundary: bool, diag: ValidationResult) -> bool:
	_settle()
	if diag == null or not diag.is_valid():
		return false
	if offer == null or offer._plan == null or offer._primary == null:
		return _rank1_issue(diag, &"rank_up_stale", "confirmation", "A current exact quote is required.")
	if not _rank_up_scope(offer.character_id(), offer.revision(), safe_boundary, diag):
		return false
	_rank1_transaction_active = true
	var staged := _stage_rank_up(offer.character_id(), offer.revision(), offer._primary, diag)
	var accepted := false
	if not staged.is_empty() and staged.offer.values() == offer.values():
		var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(staged.profile)), offer._primary)
		diag.merge(saved.diagnostics)
		if saved.succeeded():
			_publish(staged.profile, staged.owner, _revision + 1, true)
			accepted = true
	elif diag.is_valid():
		_rank1_issue(diag, &"rank_up_stale", "confirmation", "The original quote changed.")
	_rank1_transaction_active = false
	return accepted


func _rank_up_scope(character: StringName, revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	if diag == null or not diag.is_valid():
		return false
	if not uses_reward_playtest_rank1():
		return _rank1_issue(diag, &"rank1_unavailable", "binding", "The earned trial rank capability is not bound.")
	if not _check_menu(revision, safe_boundary, diag):
		return false
	if character != selected_id() or not _is_ranked(_stored_row()) or has_checkpoint_changes() \
			or _durable_revision <= 0:
		return _rank1_issue(diag, &"rank_up_stale", "scope",
			"Select the same clean, durably committed ranked character.")
	return true


## Gate facts are captured and staged in one step, so a Gear Score that has since dropped or
## any other stale fact cannot promote. Grants levels, attribute and skill points only (D95).
func _stage_rank_up(character: StringName, revision: int,
		expected_primary: ProfileSaveStore.VerifiedV101Primary, diag: ValidationResult) -> Dictionary:
	var primary := _store.capture_verified_v101_primary(diag)
	if primary == null:
		return {}
	var candidate := primary.data()
	if candidate != _profile or (expected_primary != null and not expected_primary.matches(primary)):
		_rank1_issue(diag, ProfileSaveStore.CODE_V101_PRIOR_PRIMARY, "primary",
			"The exact verified primary must still match the current profile and quote.")
		return {}
	var row: Dictionary = candidate["characters"][String(character)]
	var rank := StringName(row["rank_id"])
	var target := RankRules.next(rank)
	var record := ProgressionRecord.from_dict(row, ExpFixtureData.for_rank(ExpFixtureData.w1_table(), rank), diag)
	var allocation := AttributeAllocation.restore(int(row["level"]), rank, int(row["earned_attribute_points"]),
		row["attribute_allocations"], int(row["unspent_attribute_points"]), diag)
	if record == null or allocation == null or not diag.is_valid():
		return {}
	var input := V101FirstAdvancement.capture_character(character, revision, StringName(row["class_id"]), rank,
		record, allocation, int(row["exp_reserve"]), diag)
	var facts := AdvancementGate.capture(character, revision, row, GearScore.of_character(_items, character))
	var plan := V101FirstAdvancement.stage_rank_up(input, facts,
		ExpFixtureData.for_rank(ExpFixtureData.w1_table(), target), diag)
	if plan == null:
		return {}
	var progress := plan.progression()
	var refunded := plan.allocation()
	row["rank_id"] = String(plan.rank_id)
	row["level"] = progress.level
	row["exp"] = progress.exp_points
	row["exp_reserve"] = plan.reserve_remaining_x100
	row["earned_attribute_points"] = refunded.earned()
	row["unspent_attribute_points"] = refunded.unspent()
	row["attribute_allocations"] = refunded.allocations()
	_sync_skill_points(row)
	var catalog := WorldProgressionState.durable_catalog()
	var world := WorldProgressionState.from_wire_snapshot(row["world_progress"], catalog)
	if world.unlock_eligible(catalog, progress.level, plan.rank_id):
		row["world_progress"] = world.wire_snapshot(catalog)
	diag.merge(_store.validate_v101_candidate(candidate))
	if not diag.is_valid():
		return {}
	var owner := V101ItemWireCodec.decode(candidate, _catalog, diag)
	if owner == null or not diag.is_valid():
		return {}
	var offer := FirstAdvancementOffer.new()
	offer._plan = plan
	offer._primary = primary
	return {"offer": offer, "profile": candidate, "owner": owner}


func has_selected_base() -> bool:
	return is_ready() and _is_base(selected_row())


## Base, or ranked on the route that binds it (V101-D54). Promotion stays on has_selected_base().
func has_selected_playable() -> bool:
	return is_ready() and _is_playable(selected_row())


func _is_playable(row: Dictionary) -> bool:
	return _is_base(row) or (uses_reward_playtest_rank1() and _is_ranked(row))


func _stat_profile(row: Dictionary) -> ClassStatProfile:
	return V101ClassCatalog.profile(StringName(row["class_id"])) if _is_ranked(row) else _base_profile()


func can_start_conquest() -> bool:
	if not has_selected_playable():
		return false
	if _w2_playtest == null:
		return V101W1BattleContent.FAMILIES.has(weapon_family())
	var row: Dictionary = _profile["characters"][String(selected_id())]
	return _supports_weapon(StringName(equipped_items().get(&"weapon", &"")), row)


## Presentation consumes detached values. No runtime actor or item owner escapes.
## Menu-only stash UI asks for detached display rows separately; never scan
## the shared stash on every combat state publication.
func stash_projection() -> Array[Dictionary]:
	var stash: Array[Dictionary] = []
	if has_selected_playable():
		for id: StringName in stash_ids():
			stash.append(_item_row(id))
	return stash


## Read-only inspection for a visible, owned copy. Keep roll rows out of the combat model.
func inspect_item(id: StringName, expected_character: StringName, include_stash: bool) -> Dictionary:
	if not has_selected_playable() or selected_id() != expected_character:
		return {}
	var gear := equipped_items()
	if not inventory_ids().has(id) and not gear.values().has(id) and not (include_stash and stash_ids().has(id)):
		return {}
	var candidate := _inspection_row(id)
	if candidate.is_empty():
		return {}
	var equipped_id: StringName = StringName(gear.get(StringName(candidate["slot_id"]), &""))
	return {"selected": candidate, "equipped": _inspection_row(equipped_id) if equipped_id != &"" else {}}


## Read-only batch form of inspect_item for one Pack build: owned ids only, and every equipped
## item is read once however many Pack items are compared with it.
func inspection_rows(ids: Array, expected_character: StringName, include_stash: bool) -> Dictionary:
	var result: Dictionary = {}
	if not has_selected_playable() or selected_id() != expected_character:
		return result
	var owned := inventory_ids()
	if include_stash:
		owned.append_array(stash_ids())
	var gear := equipped_items()
	owned.append_array(gear.values())
	var worn: Dictionary = {}
	for slot: StringName in gear:
		worn[String(slot)] = _inspection_row(StringName(gear[slot]))
	for id: Variant in ids:
		if not owned.has(StringName(id)):
			continue
		var row := _inspection_row(StringName(id))
		if not row.is_empty():
			result[String(id)] = {"selected": row, "equipped": worn.get(row["slot_id"], {})}
	return result


func _inspection_row(id: StringName) -> Dictionary:
	var row := _item_row(id)
	if row.is_empty():
		return row
	var stored := item(id)
	var template: V101ItemTemplate = _catalog[stored.template_id()]
	var character := _stored_row()
	row["equip_eligible"] = not character.is_empty() and template.is_eligible(
		StringName(character["class_id"]), StringName(character["rank_id"]), int(character["level"]))
	row["locked"] = stored.locked
	row["main_rolls"] = _inspection_roll_rows(stored.effective_main())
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
		if not _is_playable(row):
			continue
		# class_id stays "base": the body and motion are locked; Rank I names its profession apart.
		var entry := {"character_id": id, "class_id": "base", "ready": true,
			"level": int(row["level"]), "selected": String(selected_id()) == id}
		if _is_ranked(row):
			entry["rank_id"] = row["rank_id"]
			entry["profession"] = row["class_id"]
		roster.append(entry)
	var pack: Array[Dictionary] = []
	var gear: Dictionary = {}
	var visible := has_selected_playable()
	if visible:
		for id: StringName in inventory_ids():
			pack.append(_item_row(id))
		var slots := equipped_items()
		for slot: StringName in V101ItemTemplate.SLOT_ORDER:
			if slots.has(slot):
				gear[String(slot)] = _item_row(slots[slot])
	# `roster_used` counts every stored row, also one this route cannot offer for selection.
	return {"available_characters": roster, "roster_slot_limit": ROSTER_SLOTS, "roster_used": characters.size(),
		"inventory": pack, "equipment": gear,
		"equipment_slots": V101ItemTemplate.SLOT_ORDER.duplicate(),
		"weapon_family": String(weapon_family()) if visible else ""}


## Reserve the high-water mark in both recoverable copies before combat starts.
## A successful first promotion consumes the ID even if backup replication fails.
func reserve_attempt(expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> int:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag) or not can_start_conquest():
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "attempt", "Select Base and equip a W1 weapon.")
		return 0
	if _w2_playtest != null and playtest_binding(diag) == null:
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_playtest", "attempt", "No complete equipped W2 binding.")
		return 0
	if _w2_playtest != null:
		_w2_reward_binding_sealed = true
	var attempt := int(selected_row()["attempt_counter"]) + 1
	if not SaveWireNumbers.is_safe_integer(attempt):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "attempt", "Attempt counter exhausted.")
		return 0
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(selected_id())]["attempt_counter"] = attempt
	var primary := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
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
	return _reward_pilot != null or _w2_memory_rewards != null


## Stores an area whose level gate opened after its predecessor was cleared. Returns true when
## the profile lists it; false, changing nothing, when the rows do not allow it.
func note_area_unlocked(area: StringName) -> bool:
	if not has_selected_playable() or _menu_write_pending or _rank1_transaction_active:
		return false
	var row := _stored_row()
	var catalog := WorldProgressionState.durable_catalog()
	var state := WorldProgressionState.from_wire_snapshot(row["world_progress"], catalog)
	var level := int(row["level"])
	var rank := StringName(row["rank_id"])
	if state == null or not state.rank_gates_met(catalog, level, rank):
		return false
	if state.contains(area):
		return true
	state.unlock_eligible(catalog, level, rank)
	if not state.contains(area):
		return false
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(selected_id())]["world_progress"] = state.wire_snapshot(catalog)
	_publish(candidate, _items, _revision + 1)
	return true


## Reservation for a run that replaces the current one, taken before that run is torn down.
## Unlike reserve_attempt, nothing in memory changes unless both recoverable copies hold the new
## high-water mark, so a failed write leaves the current attempt able to earn and save.
func reserve_attempt_ahead(expected_revision: int, diag: ValidationResult) -> int:
	_settle()
	if not _check_menu(expected_revision, true, diag) or not can_start_conquest():
		if diag.is_valid():
			diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "attempt", "Select Base and equip a W1 weapon.")
		return 0
	if _w2_playtest != null:
		if playtest_binding(diag) == null:
			if diag.is_valid():
				diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_playtest", "attempt", "No complete equipped W2 binding.")
			return 0
		_w2_reward_binding_sealed = true
	var attempt := int(selected_row()["attempt_counter"]) + 1
	if not SaveWireNumbers.is_safe_integer(attempt):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "v101_profile_runtime", "attempt", "Attempt counter exhausted.")
		return 0
	var candidate := _profile.duplicate(true)
	candidate["characters"][String(selected_id())]["attempt_counter"] = attempt
	for copy: int in 2: # Primary, then the write that rotates it into the backup.
		var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
		diag.merge(saved.diagnostics)
		if not saved.succeeded():
			return 0
	_publish(candidate, _items, _revision + 1, true)
	# Retiring older receipts is housekeeping: the next checkpoint retries it. Without receipts
	# there is nothing to retire and no third write.
	if _receipt_count() > 0:
		_checkpoint_receipt_prefix(_receipt_count())
	return attempt


## D11 phase 5(b)/(c): accepted kills and any level reconciliation publish
## once in memory. D07 checkpoint_current persists this whole state later.
func apply_conquest_rewards(step: StepResult, director: ConquestDirector, player: ActorRef,
		table: LevelingTable, rng: RandomNumberGenerator, diag: ValidationResult) -> Array[Dictionary]:
	_settle()
	var none: Array[Dictionary] = []
	if not has_reward_pilot() or not has_selected_playable() or not diag.is_valid():
		return none
	if (step == null or director == null or director.run.phase != ConquestRun.Phase.WAVE
			or step.character_id != selected_id() or step.attempt_id != director.session.attempt_id()
			or step.attempt_id != director.run.attempt_id or step.generation != director.session.generation()
			or step.attempt_id != int(selected_row()["attempt_counter"])):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "reward_attempt", "Stale reward scope.")
		return none
	# V101-D49/D89: every rank earns on the same curve with its own cap.
	var earner := selected_row()
	if _is_ranked(earner):
		table = ExpFixtureData.for_rank(table, StringName(earner["rank_id"]))
	# Collection requires live scope metadata: retired spawn→actor mappings
	# are gone, including prior waves/cycles of this same generation/attempt.
	var claims := V101ConquestRewards.collect(step, director, player)
	if _w2_memory_rewards != null:
		return _apply_memory_playtest_rewards(step, director, player, claims, table, rng, diag)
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


## The source is this host's completed typed step, not presentation or a caller's
## requested item/XP action. No disk operation or receipt compaction occurs here.
func _apply_memory_playtest_rewards(step: StepResult, director: ConquestDirector, player: ActorRef,
		claims: Array[Dictionary], table: LevelingTable, rng: RandomNumberGenerator,
		diag: ValidationResult) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	var host := director.session.host()
	# The host increments its next tick before stepped/phase-5 observers.
	if (not step.ran or step.tick + 1 != host.tick() or host.is_quiescent() or not director.session.is_running()
			or player == null or not player.equals(director.player) or player.generation != step.generation
			or table == null or rng == null or _w2_award_in_progress):
		_w2_reward_problem(diag, "scope", "Expected the current typed step and selected actor.")
		return none
	_w2_award_in_progress = true
	var rewards := _stage_memory_reward_step(step, director.session, player, claims, table, rng, diag)
	_w2_award_in_progress = false
	return rewards


func _stage_memory_reward_step(step: StepResult, session: CombatSession, player: ActorRef,
		claims: Array[Dictionary], table: LevelingTable, rng: RandomNumberGenerator,
		diag: ValidationResult) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	var host := session.host()
	var selected := String(selected_id())
	var current_row := _stored_row()
	var fresh: Array[Dictionary] = []
	var keys: Array[String] = []
	var last_actor_id: int = 0
	for claim: Dictionary in claims:
		var source_id := int(claim.get("actor_id", 0))
		var scope := RewardEntitlementKey.create(StringName(claim.get("character_id", "")),
			int(claim.get("attempt_id", 0)), StringName(claim.get("spawn_id", "")))
		if (source_id <= last_actor_id or not scope.is_valid() or scope.character_id != step.character_id
				or scope.attempt_id != step.attempt_id):
			_w2_reward_problem(diag, "claim", "Authoritative death claims must be unique and in actor order.")
			return none
		last_actor_id = source_id
		var key := scope.to_string_key()
		if current_row["reward_claim_ids"].has(key):
			continue
		if keys.has(key):
			_w2_reward_problem(diag, "claim", "Multiple deaths claimed the same spawn receipt.")
			return none
		keys.append(key)
		fresh.append(claim.duplicate(true))
	if fresh.is_empty():
		return none

	var live := host.actor_state(player)
	var old_context := _context(diag, {}, step.attempt_id, player)
	if old_context == null:
		return none
	var previous := V101LoadoutTransaction.resolve_playtest_binding(_items, old_context, diag)
	if previous == null or not diag.is_valid():
		return none
	if not _matches_current_reward_binding(host, step, player, live, previous, int(current_row["level"])):
		_w2_reward_problem(diag, "family", "Current live actor or exact retired-family witness must match the equipped binding.")
		return none
	# V101ProfileItems is staged-copy only: every stage_* call returns a new graph and
	# never mutates this one, so the live owner is safe to hand to the stager. It equals
	# a fresh decode of _profile (same revision), without the per-step decode cost.
	var detached_owner := _items
	var draws := RandomNumberGenerator.new()
	draws.seed = rng.seed
	draws.state = rng.state
	var initial_revision := _revision
	var before_rng := rng.state
	var source_seed := rng.seed
	var detached_table := LevelingTable.create(table.label, table.max_level, table.threshold_constant,
		table.threshold_linear, table.threshold_quadratic, table.exp_scale_pct_per_wave, table.base_exp, table.boss_exp)
	var staged := _w2_memory_rewards.stage(snapshot(), detached_owner, fresh.duplicate(true), detached_table, draws, diag)
	if staged == null or not diag.is_valid():
		if diag.is_valid():
			_w2_reward_problem(diag, "stage", "A fresh trusted batch requires an explicit result.")
		return none
	if (_revision != initial_revision or host.tick() != step.tick + 1 or host.actor_state(player) != live
			or draws.seed != source_seed or rng.seed != source_seed or rng.state != before_rng
			or not _matches_current_reward_binding(host, step, player, live, previous, int(current_row["level"]))):
		_w2_reward_problem(diag, "scope", "Live ownership, actor or RNG changed during staging.")
		return none

	var candidate := staged.profile.duplicate(true)
	if _w2_mastery_binding_enabled:
		# The ordinary stager is never a bank authority in the opted-in path.
		# Use the previously accepted bank unless both exact witnesses agree.
		var characters: Variant = candidate.get("characters")
		if characters is Dictionary and characters.get(selected) is Dictionary:
			characters[selected]["mastery_by_family"] = current_row["mastery_by_family"].duplicate(true)
	# Points follow the level just earned, before the codec checks them (V101-D50).
	var staged_rows: Variant = candidate.get("characters")
	var staged_row: Variant = staged_rows.get(selected) if staged_rows is Dictionary else null
	if _is_ranked(current_row) and staged_row is Dictionary and typeof(staged_row.get("level")) == TYPE_INT:
		var earned_row := current_row.duplicate()
		earned_row["level"] = staged_row["level"]
		_sync_skill_points(earned_row)
		staged_row["skill_points"] = earned_row["skill_points"]
	var receipts: Array[Dictionary] = []
	receipts.assign(staged.receipts)  # Read proposals; never recurse into arbitrary producer metadata.
	# check_items=false is valid ONLY because this same function decodes the candidate with
	# V101ItemWireCodec.decode below and returns on a null owner or invalid diag before _publish.
	# Do not move _publish or that decode check ahead of this point.
	diag.merge(_store.validate_v101_candidate(candidate, false))
	if not diag.is_valid():
		return none
	if not _valid_memory_reward_delta(candidate, selected, current_row, fresh, keys, receipts, table, diag):
		return none
	var accepted_xp_facts := {}
	if _w2_mastery_binding_enabled and staged.mastery_exp != null:
		var next_row: Dictionary = candidate["characters"][selected]
		var bank := V101W2MasteryRewardCredit.reconcile(current_row, next_row, fresh, receipts,
			table, staged.mastery_exp, session, step, player, accepted_xp_facts)
		if bank != next_row["mastery_by_family"]:
			next_row["mastery_by_family"] = bank
			if not _store.validate_v101_candidate(candidate, false).is_valid():
				# The ordinary candidate already passed in this exact scope.
				next_row["mastery_by_family"] = current_row["mastery_by_family"].duplicate(true)
	# _catalog is this runtime's private detach_catalog output (see create()).
	var owner := V101ItemWireCodec.decode(candidate, _catalog, diag, true)
	var context := _context(diag, candidate, step.attempt_id, player)
	if owner == null or context == null or not diag.is_valid():
		return none
	var paired := V101LoadoutTransaction.resolve_playtest_binding(owner, context, diag)
	if paired == null or paired.family != previous.family or not diag.is_valid():
		if diag.is_valid():
			_w2_reward_problem(diag, "family", "A reward cannot install a different equipped family.")
		return none

	var preview: StatChangeResult = null
	# The exact retired player authorizes persistence for the next spawn,
	# never level preview, HP change or resurrection of the removed body.
	if live != null and (context.level != live.level()
			or not live.final_stats().equals(paired.final_stats)
			or not _matches_mastery_stamp(live, paired.mastery)):
		preview = live.preview_stat_inputs_v101(context.level, paired.rows, paired.primary, paired.mastery)
		diag.merge(preview.diagnostics)
		if not preview.accepted:
			return none
	if (_revision != initial_revision or host.tick() != step.tick + 1 or host.actor_state(player) != live
			or rng.seed != source_seed or rng.state != before_rng
			or not _matches_current_reward_binding(host, step, player, live, previous, int(current_row["level"]))):
		_w2_reward_problem(diag, "scope", "Live state changed while validating the staged reward.")
		return none
	var events := _memory_reward_events(receipts, candidate, selected, current_row)
	var next_row: Dictionary = candidate["characters"][selected]
	# Witness the ordinary accepted arc before optional milestone/bounty credits.
	var ordinary_delta := {}
	if _farm_metrics != null:
		for coin: String in V101ProfileSaveCodec.WALLET_FIELDS:
			ordinary_delta[coin] = int(next_row.wallet[coin]) - int(current_row.wallet[coin])
		ordinary_delta["complete"] = _matches_memory_currency(receipts, events)
	var reached := MilestoneRules.kills(fresh)
	for event: Dictionary in events:
		if event["loot_status"] == LootDelivery.STATUS_ADMITTED:
			reached.append_array(MilestoneRules.item(String(event.get("loot_quality_id", ""))))
	var unlocked: Array[Dictionary] = []
	if uses_w2_reward_playtest():
		# Loop writes come after the delta check, so the finished candidate is validated again.
		# A refused loop write is dropped; the kill rewards are published without it.
		var accepted := _loop_fields(next_row)
		for kill: Dictionary in fresh:
			var key := String(kill["profile_id"])
			var counters: Dictionary = next_row.economy.kills
			counters[key] = mini(SaveWireNumbers.MAX_SAFE_INTEGER, int(counters.get(key, 0)) + 1)
		for receipt: Dictionary in events:
			if receipt.has("loot_item_instance_id"):
				Codex.observe(next_row.economy, owner.item(StringName(receipt.loot_item_instance_id)))
		unlocked = _grant_milestones(next_row, reached + MilestoneRules.transitions(current_row, next_row))
		BountyService.rewards(next_row, current_row, fresh, events,
			_lethal_proofs(session, step, player, fresh), step.tick)
		if not _store.validate_v101_candidate(candidate, false).is_valid():
			next_row.merge(accepted, true)
			unlocked.clear()
	# Final mutation window is synchronous. No dependency, signal or IO call
	# occurs between stat/HP authority, ownership revision and RNG publication.
	if preview != null:
		var changed := live.change_stat_inputs_v101(context.level, paired.rows, paired.primary, paired.mastery)
		if not changed.accepted:
			diag.merge(changed.diagnostics)
			return none
		assert(changed.hp_after == preview.hp_after and changed.new_max_hp == preview.new_max_hp)
	var filtered := events.filter(func(e: Dictionary) -> bool: return e.loot_status == &"filtered").size()
	if filtered > 0:
		_filter_summary = "Auto-salvaged %d · +%d gold · +%d cogs" % [filtered, filtered, filtered]
	_publish(candidate, owner, _revision + 1)
	rng.state = draws.state
	_drop_to_floor(staged.lost_offers, step, events)
	if _farm_metrics != null:
		_farm_metrics.accept_rewards(step, events, accepted_xp_facts, ordinary_delta)
	_announce_loop(unlocked)
	return events


## Staged receipts belong to the private reward dependency. Publish a fresh,
## scalar palette instead of recursively copying or exposing that object graph.
## The actual accepted wallet arc bounds displayed credits across the whole batch.
func _memory_reward_events(receipts: Array[Dictionary], candidate: Dictionary,
		selected: String, previous: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var admitted: Dictionary = candidate["item_instances"]
	var committed_wallet: Dictionary = candidate["characters"][selected]["wallet"]
	var original_wallet: Dictionary = previous["wallet"]
	var remaining := {"gold": int(committed_wallet["gold"]) - int(original_wallet["gold"]),
		"cogs": int(committed_wallet["cogs"]) - int(original_wallet["cogs"])}
	for draft: Dictionary in receipts:
		var status := _public_reward_id(draft.get("loot_status"))
		if status not in [LootDelivery.STATUS_ADMITTED, LootDelivery.STATUS_REJECTED, &"filtered",
				LootDelivery.STATUS_NO_DROP, LootDelivery.STATUS_INVALID]:
			status = LootDelivery.STATUS_INVALID
		var item_id := _public_reward_id(draft.get("loot_item_instance_id"))
		var wire_item: Dictionary = admitted.get(String(item_id), {})
		if status == LootDelivery.STATUS_ADMITTED and wire_item.is_empty():
			status = LootDelivery.STATUS_INVALID
		var template_id := &""
		if status == LootDelivery.STATUS_ADMITTED:
			template_id = _public_reward_id(wire_item.get("template_id"))
		elif status in [LootDelivery.STATUS_REJECTED, &"filtered"]:
			template_id = _public_reward_id(draft.get("loot_template_id"))
		var template: V101ItemTemplate = _catalog.get(template_id)
		if template == null:
			template_id = &""
			if status in [LootDelivery.STATUS_ADMITTED, LootDelivery.STATUS_REJECTED]:
				status = LootDelivery.STATUS_INVALID
		var event := {"spawn_id": String(draft["spawn_id"]),
			"origin_family": String(draft["origin_family"]), "exp": _public_reward_integer(draft["exp"]),
			"loot_status": status, "loot_template_id": String(template_id)}
		if status == LootDelivery.STATUS_ADMITTED:
			event["loot_item_instance_id"] = String(item_id)
		if template != null:
			# Optional W2 loot descriptors come from matching catalog/item
			# values, not unchecked strings or extra producer fields.
			if draft.has("loot_family_id"):
				event["loot_family_id"] = String(template.weapon_family_id)
			if draft.has("loot_slot_id"):
				event["loot_slot_id"] = String(template.slot_id)
			var quality := _public_reward_id(wire_item.get("quality_id")) if status == LootDelivery.STATUS_ADMITTED \
				else _public_reward_id(draft.get("loot_quality_id"))
			if draft.has("loot_quality_id") and template.allowed_quality_ids.has(quality):
				event["loot_quality_id"] = String(quality)
			if typeof(draft.get("loot_first_ordinary_offer")) == TYPE_BOOL:
				event["loot_first_ordinary_offer"] = draft["loot_first_ordinary_offer"]
		elif status == LootDelivery.STATUS_NO_DROP or status == LootDelivery.STATUS_INVALID:
			# Existing typed producer can intentionally emit empty descriptors.
			if draft.get("loot_family_id") == "":
				event["loot_family_id"] = ""
			if draft.get("loot_slot_id") == "":
				event["loot_slot_id"] = ""
			if draft.get("loot_quality_id") == "":
				event["loot_quality_id"] = ""
			if typeof(draft.get("loot_first_ordinary_offer")) == TYPE_BOOL and not draft["loot_first_ordinary_offer"]:
				event["loot_first_ordinary_offer"] = false
		if status == LootDelivery.STATUS_REJECTED:
			var rejection := _public_reward_id(draft.get("loot_rejection_reason"))
			if rejection in [V101ProfileItems.CODE_FULL, &"manual_pickup", &"item_counter_exhausted"]:
				event["loot_rejection_reason"] = String(rejection)
		elif status == LootDelivery.STATUS_INVALID:
			var loot_error := _public_reward_id(draft.get("loot_error"))
			if loot_error in [&"invalid_w2_equipment_claim", &"unknown_w2_equipment_group", &"w2_equipment_draw_exhausted"]:
				event["loot_error"] = String(loot_error)
		var raw_wallet: Variant = draft.get("wallet_credit")
		if raw_wallet is Dictionary:
			var wallet := {"gold": 0, "cogs": 0, "capped_gold": 0, "capped_cogs": 0}
			for coin: String in V101ProfileSaveCodec.WALLET_FIELDS:
				var paid := mini(remaining[coin], _public_reward_integer(raw_wallet.get(coin)))
				remaining[coin] -= paid
				wallet[coin] = paid
				var capped := "capped_" + coin
				wallet[capped] = _public_reward_integer(raw_wallet.get(capped))
			var error := _public_reward_id(raw_wallet.get("error"))
			if error in [V101CurrencyRoll.ERROR_UNKNOWN_GROUP, V101CurrencyRoll.ERROR_INVALID_CLAIM,
					V101CurrencyRoll.ERROR_DRAW_EXHAUSTED]:
				wallet["error"] = String(error)
			event["wallet_credit"] = wallet
		result.append(event)
	return result


## The public event palette intentionally clamps/omits untrusted reward metadata.
## Preserve that contract, but do not call the private dashboard subtotal complete
## if any proposed direct/capped value was missing, malformed or altered.
static func _matches_memory_currency(receipts: Array[Dictionary], events: Array[Dictionary]) -> bool:
	if receipts.size() != events.size():
		return false
	for index: int in receipts.size():
		var proposed: Variant = receipts[index].get("wallet_credit")
		var accepted: Variant = events[index].get("wallet_credit")
		if not proposed is Dictionary or not accepted is Dictionary:
			return false
		for key: String in ["gold", "cogs", "capped_gold", "capped_cogs"]:
			var amount: Variant = proposed.get(key)
			if typeof(amount) != TYPE_INT or amount < 0 or amount > SaveWireNumbers.MAX_SAFE_INTEGER \
					or accepted.get(key) != amount:
				return false
	return true


static func _public_reward_integer(raw: Variant) -> int:
	# Do not coerce strings, bools or floats, even if they look numeric.
	return clampi(raw, 0, SaveWireNumbers.MAX_SAFE_INTEGER) if typeof(raw) == TYPE_INT else 0


static func _public_reward_id(raw: Variant) -> StringName:
	if (not raw is String and not raw is StringName) or String(raw).length() > 128:
		return &""
	return StringName(raw)


func _matches_current_reward_binding(host: SimulationHost, step: StepResult, player: ActorRef,
		live: ActorCombatState, pair: V101W2PlaytestPolicy.BoundLoadout, level: int) -> bool:
	if live == null:
		var retired := host.retired_w2_player_for_step(step, player)
		return retired != null and retired.family_id() == pair.family and retired.level() == level
	if (not live.is_alive() or live.level() != level or not live.final_stats().equals(pair.final_stats)
			or not _matches_mastery_stamp(live, pair.mastery)):
		return false
	if host.equipped_weapon_active_status(player).get("family", &"") != pair.family:
		return false
	var primary := live.effective_primary_snapshot()
	if primary == null or primary.family_id() != pair.family:
		return false
	for attribute: StringName in AttributeAllocation.IDS:
		if primary.value_q(attribute) != pair.primary.value_q(attribute):
			return false
	return true


static func _matches_mastery_stamp(live: ActorCombatState, expected: W2MasteryCombatStamp) -> bool:
	var installed := live.mastery_combat_stamp()
	return installed == null if expected == null else expected.equals(installed)


func _valid_memory_reward_delta(candidate: Dictionary, selected: String, previous: Dictionary,
		fresh: Array[Dictionary], keys: Array[String], receipts: Array[Dictionary],
		table: LevelingTable, diag: ValidationResult) -> bool:
	for k: String in _profile:
		if k not in _W2_REWARD_ROOT_WRITES and _profile[k] != candidate[k]:
			return _w2_reward_problem(diag, k, "Awards cannot rewrite unrelated profile fields.")
	var before_characters: Dictionary = _profile.characters
	var after_characters: Dictionary = candidate.characters
	if before_characters.size() != after_characters.size():
		return _w2_reward_problem(diag, "characters", "Awards cannot create or remove characters.")
	for id: String in before_characters:
		if not after_characters.has(id) or (id != selected and before_characters[id] != after_characters[id]):
			return _w2_reward_problem(diag, "characters", "Awards cannot change another character.")
	var row: Dictionary = after_characters[selected]
	for k: String in previous:
		if k == "skill_points" and _is_ranked(previous):
			continue # Derived from the new level; the codec has checked it.
		if k not in _W2_REWARD_ROW_WRITES and previous[k] != row[k]:
			return _w2_reward_problem(diag, k, "Awards cannot rewrite unrelated selected-character fields.")
	if (int(row["level"]) < int(previous["level"]) or int(row["exp_reserve"]) < int(previous["exp_reserve"])
			or (row["level"] == previous["level"] and int(row["exp"]) < int(previous["exp"]))
			or ProgressionRecord.from_dict(row, table, diag) == null):
		return _w2_reward_problem(diag, "progression", "Invalid or decreasing accepted progression.")
	if (row["first_loot_state"] != previous["first_loot_state"]
			and not (previous["first_loot_state"] == V101ProfileSaveCodec.FIRST_LOOT_ELIGIBLE
				and row["first_loot_state"] == V101ProfileSaveCodec.FIRST_LOOT_CONSUMED)):
		return _w2_reward_problem(diag, "first_loot_state", "An already settled first loot cannot be changed.")
	for field: String in V101ProfileSaveCodec.WALLET_FIELDS:
		if int(row["wallet"][field]) < int(previous["wallet"][field]):
			return _w2_reward_problem(diag, "wallet", "A reward cannot spend currency.")
	for family: String in previous["mastery_by_family"]:
		if int(row["mastery_by_family"].get(family, -1)) < int(previous["mastery_by_family"][family]):
			return _w2_reward_problem(diag, "mastery", "Previously earned mastery cannot be lost.")
	var receipt_ids: Array = previous["reward_claim_ids"].duplicate()
	receipt_ids.append_array(keys)
	if receipts.size() != fresh.size() or row["reward_claim_ids"] != receipt_ids:
		return _w2_reward_problem(diag, "receipts", "Exactly one ordered receipt per fresh authoritative death is required.")

	var old_counter := int(_profile.next_item_counter)
	var issued: Array[String] = []
	var filtered := 0
	var old_items: Dictionary = _profile.item_instances
	var new_items: Dictionary = candidate.item_instances
	for id: String in old_items:
		if not new_items.has(id) or new_items[id] != old_items[id]:
			return _w2_reward_problem(diag, "items", "A reward cannot rewrite existing item identities or rolls.")
	for index: int in receipts.size():
		var event := receipts[index]
		if (event.get("spawn_id") != String(fresh[index]["spawn_id"])
				or event.get("origin_family") != String(fresh[index]["origin_family"])
				or typeof(event.get("exp")) != TYPE_INT or event["exp"] < 0
				or not event.get("loot_item_instance_id", "") is String):
			return _w2_reward_problem(diag, "receipt", "Receipt identity, origin or award data did not match its source.")
		var admitted := String(event.get("loot_item_instance_id", ""))
		if event.get("loot_status") == &"filtered":
			var expected_id := "item_%d" % (old_counter + issued.size() + filtered)
			if not previous.economy.filter or not previous.economy.gear.has(event.get("loot_template_id")) \
					or event.get("filtered_id") != expected_id or not admitted.is_empty() \
					or event.get("loot_quality_id") != "bronze" or event.get("loot_first_ordinary_offer", true):
				return _w2_reward_problem(diag, "items", "Invalid automatic salvage receipt.")
			filtered += 1
			continue
		if admitted.is_empty():
			continue
		if old_items.has(admitted) or admitted != "item_%d" % (old_counter + issued.size() + filtered) or not new_items.has(admitted):
			return _w2_reward_problem(diag, "items", "A new Pack admission must own the next unique stable ID.")
		if (event.get("loot_status") != LootDelivery.STATUS_ADMITTED
				or event.get("loot_template_id") != new_items[admitted].get("template_id")):
			return _w2_reward_problem(diag, "receipt", "Item receipt must match an actual admitted roll.")
		issued.append(admitted)
	var expected_inventory: Array = previous["inventory"].duplicate()
	expected_inventory.append_array(issued)
	if (row["inventory"] != expected_inventory or new_items.size() != old_items.size() + issued.size()
			or int(candidate.next_item_counter) != old_counter + issued.size() + filtered
			or int(row.wallet.gold) - int(previous.wallet.gold) < filtered
			or int(row.wallet.cogs) - int(previous.wallet.cogs) < filtered):
		return _w2_reward_problem(diag, "items", "Only witnessed Pack admissions may advance ownership and IDs.")
	return true


static func _w2_reward_problem(diag: ValidationResult, field: String, message: String) -> bool:
	diag.add(V101LoadoutTransaction.CODE_SCOPE, "w2_reward_bridge", field, message)
	return false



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
	var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(staged.profile)))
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
			or not has_selected_playable() or event.character_id != selected_id()):
		return
	# The receipt frontier is derived from the live profile. Join a boundary write
	# before reading it so a completion cannot be compacted from a stale snapshot.
	_settle()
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
	if director.session.host().actor_count(Combatant.Team.ENEMY) > 0:
		return
	_closed_receipt_prefix = _receipt_count()


## Durable state records the next legal Conquest entry, not transient actors or queues.
func note_conquest_completion(attempt_id: int, wave: int,
		confirmed_unlocks: Array[StringName] = [], area_id: StringName = &"area_01") -> Vector2i:
	# Returns the first-clear currency credited by this call: x gold, y cogs.
	if not has_selected_playable() or attempt_id != int(selected_row()["attempt_counter"]) \
			or wave < 1 or wave > WaveFixture.FINAL_WAVE:
		return Vector2i.ZERO
	# Completion mutates world progress, so apply any prior boundary result first.
	_settle()
	var candidate := _profile.duplicate(true)
	var next_row: Dictionary = candidate["characters"][String(selected_id())]
	var world: Dictionary = next_row["world_progress"]
	var catalog := WorldProgressionState.durable_catalog()
	var definition := catalog.find(area_id)
	# Refuse completion that cannot belong to this saved frontier.
	var state := WorldProgressionState.from_wire_snapshot(world, catalog)
	if state == null or definition == null or not state.contains(area_id) \
			or wave > definition.final_wave or (not confirmed_unlocks.is_empty() and wave != definition.boss_wave):
		return Vector2i.ZERO
	var level := int(next_row["level"])
	var rank := StringName(next_row["rank_id"])
	if not state.rank_gates_met(catalog, level, rank):
		return Vector2i.ZERO
	var bonus := Vector2i.ZERO
	var area: Dictionary = world["areas"][String(area_id)]
	var final_wave := definition.final_wave
	if definition.rank_gate != AttributeAllocation.BASE and not bool(area["cleared"]) \
			and int(area["next_wave"]) != wave:
		return Vector2i.ZERO
	area["next_wave"] = mini(final_wave, wave + 1)
	if not confirmed_unlocks.is_empty():
		# First clear: paid in the same publication that records the clear, so both are saved
		# together or neither is.
		if not area["cleared"]:
			bonus = _credit_wallet(candidate["characters"][String(selected_id())],
				AreaCatalog.first_clear_currency(area_id))
		area["cleared"] = true
		# One per accepted boss clear (first clear and every rematch).
		area["boss_clears"] = mini(SaveWireNumbers.MAX_SAFE_INTEGER, int(area["boss_clears"]) + 1)
		if area_id == WorldProgressionState.FOUNDATION_AREA:
			world["foundation_complete"] = true
		if area_id != &"area_01":
			area["next_wave"] = final_wave
		var previous: Array = world["area_unlocks"]
		world["area_unlocks"] = AreaCatalog.AREA_IDS.filter(func(id: StringName) -> bool:
			return confirmed_unlocks.has(id) or previous.has(String(id))
		).map(func(id: StringName) -> String: return String(id))
	state = WorldProgressionState.from_wire_snapshot(world, catalog)
	if state == null or not state.rank_gates_met(catalog, level, rank):
		return Vector2i.ZERO
	if uses_w2_reward_playtest() and area_id == &"area_02" and area.cleared:
		Merchant.ensure(next_row, selected_id(), _catalog)
	_sync_skill_points(next_row) # A first bonus-area clear earns its point (V101-D50).
	var accepted := _loop_fields(next_row)
	var unlocked := _grant_milestones(next_row, MilestoneRules.transitions(_stored_row(), next_row))
	_queue_first_clears(next_row) # The promised item is recorded with the clear that earns it.
	# The boss wave reports twice: as a wave here, then as the accepted clear with its unlocks.
	_note_board(next_row, {"type": "wave", "area": String(area_id), "wave": wave, "farm": false}
		if confirmed_unlocks.is_empty() else {"type": "boss", "area": String(area_id)})
	if uses_w2_reward_playtest() and not _store.validate_v101_candidate(candidate, false).is_valid():
		next_row.merge(accepted, true)
		unlocked.clear()
	_publish(candidate, _items, _revision + 1)
	_announce_loop(unlocked)
	return bonus


## Adds to a candidate row's wallet, up to the largest safe integer; returns what was paid.
static func _credit_wallet(row: Dictionary, amount: Vector2i) -> Vector2i:
	var wallet: Dictionary = row["wallet"]
	var paid := Vector2i(mini(amount.x, SaveWireNumbers.MAX_SAFE_INTEGER - int(wallet["gold"])),
		mini(amount.y, SaveWireNumbers.MAX_SAFE_INTEGER - int(wallet["cogs"])))
	wallet["gold"] = str(int(wallet["gold"]) + paid.x)
	wallet["cogs"] = str(int(wallet["cogs"]) + paid.y)
	return paid


## V101-D50/D96: skill points are derived, so a ranked row always holds earned minus spent.
func _sync_skill_points(row: Dictionary) -> void:
	if not _is_ranked(row):
		return
	var spent := SkillPointLedger.spent_for(
		_skill_tree(StringName(row["class_id"])), row["learned_skills"])
	row["skill_points"] = maxi(0, SkillPointLedger.earned_for(int(row["level"]),
		StringName(row["rank_id"]), V101ProfileSaveCodec.cleared_area_ids(row["world_progress"])) - spent)


## Detached copy of the row fields that loop rewards may write.
static func _loop_fields(row: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["wallet", "skill_points", "collection", "loop"]:
		var value: Variant = row.get(key)
		if value != null:
			out[key] = value.duplicate(true) if value is Dictionary else value
	return out


## A finished Farm cycle of the running area; it also counts as one cleared wave.
func note_farm_cycle(area_id: StringName, ticks: int) -> void:
	_note_live([{"type": "farm_cycle", "area": String(area_id), "ticks": ticks},
		{"type": "wave", "area": String(area_id), "wave": 0, "farm": true}])


func note_run_death() -> void:
	_note_live([{"type": "death"}])


## In-memory like the other run facts: the next checkpoint writes it with its cause.
func _note_live(events: Array) -> void:
	if not _loop_writable():
		return
	var candidate := _profile.duplicate(true)
	for event: Dictionary in events:
		var row: Dictionary = candidate["characters"][String(selected_id())]
		if event.type == "farm_cycle":
			Merchant.ensure(row, selected_id(), _catalog)
			Merchant.cycle(row, selected_id(), _catalog)
		_note_board(row, event)
	_publish_loop(candidate)


func _note_board(row: Dictionary, event: Dictionary) -> void:
	if uses_w2_reward_playtest():
		BountyBoard.apply(row["loop"]["bounties"], event)


## The selected character has loop records to show and claim: Base, or Rank I with its leftovers.
func _loop_owner() -> bool:
	return uses_w2_reward_playtest() and is_ready() and (has_selected_playable() or _is_ranked(_stored_row()))


func _loop_writable() -> bool:
	return _loop_owner() and not _menu_write_pending and not _rank1_transaction_active


## Publishes an in-memory loop change only when it is still a writable v4 record.
func _publish_loop(candidate: Dictionary) -> bool:
	var row: Dictionary = candidate["characters"][String(selected_id())]
	if candidate == _profile or not V101LoopSaveBlocks.valid_loop(row["loop"], row["world_progress"]["area_unlocks"]) \
			or not V101LoopSaveBlocks.valid_collection(row["collection"]):
		return false
	_publish(candidate, _items, _revision + 1)
	return true


## Fills an empty board before a run, so progress counts from the first kill.
func _refinable() -> bool:
	for id: Variant in inventory_ids() + equipped_items().values():
		var gear := item(StringName(id))
		if gear != null and gear.enhancement < gear.cap():
			return true
	return false


func draw_bounties() -> void:
	if not _loop_writable() or not has_selected_playable():
		return
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(selected_id())]
	if BountyService.refill(row, weapon_family(), _refinable()):
		_publish_loop(candidate)


func _queue_first_clears(row: Dictionary) -> void:
	if uses_w2_reward_playtest():
		BountyBoard.queue_first_clears(row)


## The Director's claim points only: whatever a cleared area still owes enters the queue in
## memory and the run's next write carries chest and marker together. Loading or selecting a
## character changes nothing: the menu has no such write, so the board lists what is owed and
## its command queues it.
func queue_first_clear_chests() -> void:
	if not _loop_writable():
		return
	var candidate := _profile.duplicate(true)
	if BountyBoard.queue_first_clears(candidate["characters"][String(selected_id())]):
		_publish_loop(candidate)


## Director auto-claim (every 10 Farm cycles and on Return to Menu): the same claim as the menu's,
## written by the following checkpoint together with its wallet and replacement card.
func auto_claim_bounties() -> void:
	if not _loop_writable():
		return
	for bounty_id: String in BountyService.claimable(_stored_row()):
		var candidate := _profile.duplicate(true)
		var events := BountyService.claim(candidate["characters"][String(selected_id())], bounty_id, weapon_family(), _refinable())
		if not events.is_empty() and _publish_loop(candidate):
			_announce_loop(events)
	queue_first_clear_chests()


## Durable Bounty Board menu commands: &"draw", &"claim", &"reroll" (id = bounty) and
## &"open_chest" (id = chest). Nothing is published unless the save succeeded.
func menu_bounty(operation: StringName, id: String, expected_character: StringName,
		expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	_settle()
	if not _check_menu(expected_revision, safe_boundary, diag):
		return false
	if not _loop_owner() or expected_character != selected_id():
		return _bounty_issue(diag, "Bounties need the selected character in the rewarded route.")
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate["characters"][String(expected_character)]
	var block: Dictionary = row["loop"]["bounties"]
	var owner := _items
	var events: Array[Dictionary] = []
	_queue_first_clears(row) # An owed item the board listed is queued by this same write.
	match operation:
		&"draw":
			# An older profile can already qualify. Seed once in the same durable board command.
			var serial := int(row.economy.merchant.serial)
			Merchant.ensure(row, expected_character, _catalog)
			var drew := BountyService.draws_cards(row) and BountyService.refill(row, weapon_family(), _refinable())
			if not drew and serial == row.economy.merchant.serial:
				return true
		&"claim":
			events = BountyService.claim(row, id, weapon_family(), _refinable())
			if events.is_empty():
				return _bounty_issue(diag, "That bounty cannot be claimed.")
		&"reroll":
			var gold := int(row["wallet"]["gold"])
			var stock: Dictionary = row.economy.merchant
			if stock.tokens == 0 and gold < BountyBoard.REROLL_GOLD:
				return _bounty_issue(diag, "A reroll costs %d gold." % BountyBoard.REROLL_GOLD)
			if not BountyService.draws_cards(row) or not BountyBoard.reroll(block, id, BountyService.facts(row, weapon_family(), _refinable())):
				return _bounty_issue(diag, "Only an unfinished bounty can be rerolled.")
			if stock.tokens > 0:
				stock.tokens -= 1
			else:
				row["wallet"]["gold"] = str(gold - BountyBoard.REROLL_GOLD)
		&"merchant":
			owner = Merchant.transact(row, expected_character, _catalog, _items, id, diag)
			if owner == null:
				return _bounty_issue(diag, "Offer unavailable. Check stock, gold and Pack space.")
			if owner != _items:
				candidate.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
				row.merge(V101ItemWireCodec.encode_location(owner, expected_character), true)
		&"open_chest":
			var opened := BountyService.open_chest(row, _items, expected_character, _catalog, id, diag)
			if opened.is_empty():
				return false
			owner = opened["items"]
			candidate.merge(V101ItemWireCodec.encode_item_fields(owner, diag), true)
			row.merge(V101ItemWireCodec.encode_location(owner, expected_character), true)
			var item_id := StringName(opened["item_id"])
			events.append({"type": "chest_opened", "id": id, "item_instance_id": String(item_id),
				"template_id": String(owner.item(item_id).template_id())})
			events.append_array(_grant_milestones(row, MilestoneRules.item(String(owner.item(item_id).quality_id()))))
		_:
			return _bounty_issue(diag, "Unknown bounty command.")
	if not diag.is_valid():
		return false
	_queue_first_clears(row) # A chest just opened may have freed the place an item waits for.
	var written := ValidationResult.new()
	if not _commit_menu_update(candidate, owner, expected_revision, written):
		_bounty_issue(diag, "Could not save. Nothing changed; try again.")
		diag.merge(written)
		return false
	_announce_loop(events)
	return true


func _bounty_issue(diag: ValidationResult, message: String) -> bool:
	diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "bounty", message)
	return false


var _loop_model_key: Array = []
var _loop_model: Dictionary = {}


## Detached goals of the selected character, plus the board and milestone lists for the
## menu (`lists`). Empty on other routes. Cached per revision.
func loop_reward_model(lists: bool) -> Dictionary:
	if not _loop_owner():
		return {}
	var key: Array = [selected_id(), _revision, lists]
	if key != _loop_model_key:
		_loop_model_key = key
		var row := _stored_row()
		_loop_model = {"loop_goals": BountyService.goals(row)}
		if lists:
			_loop_model["bounty_board"] = BountyService.board(row, inventory_ids().size())
			_loop_model["merchant"] = Merchant.board(row, _catalog, inventory_ids().size() >= V101ProfileItems.PACK_CAPACITY)
			_loop_model["milestones"] = MilestoneRules.board(row)
	return _loop_model.duplicate(true)


## The lethal hit of each claim, for the weapon-skill and splash bounties.
func _lethal_proofs(session: CombatSession, step: StepResult, player: ActorRef,
		claims: Array[Dictionary]) -> Dictionary:
	var proofs := {}
	for index: int in claims.size():
		var victim := ActorRef.create(step.generation, int(claims[index]["actor_id"]))
		var proof := session.w2_lethal_origin_for_step(step, player, victim)
		if proof != null and proof.matches(step, player, victim):
			proofs[index] = proof.values()
	return proofs


## Loop rewards belong to the rewarded route only; W1 and fixture runtimes keep their numbers.
func _grant_milestones(row: Dictionary, ids: Array[String]) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return MilestoneRules.grant(row, ids) if uses_w2_reward_playtest() else none


func _announce_loop(events: Array[Dictionary]) -> void:
	if not events.is_empty():
		loop_events.emit(events)


func _stamp(candidate: Dictionary) -> Dictionary:
	if offline != null:
		offline.stamp(candidate)
	return candidate


## Only the rewarded host binds a clock. A failed write leaves both anchor and revision untouched.
func settle_away(expected: int, diag: ValidationResult, live: ActorCombatState = null) -> bool:
	_settle()
	if offline == null or not _check_menu(expected, true, diag):
		return false
	if not has_selected_playable():
		return true
	var candidate := _profile.duplicate(true)
	var report := offline.settle(candidate, diag)
	if int(report.get("levels", 0)) > 0:
		_sync_skill_points(candidate.characters[String(selected_id())])
	if not diag.is_valid():
		return false
	if _profile.offline_clock.active:
		# Crash fallback. An active session has no known absence. Preserve read-only opens.
		offline.summary = report
		return true
	var paired: V101W2PlaytestPolicy.BoundLoadout
	var level := int(candidate.characters[String(selected_id())].level)
	if live != null and live.level() != level:
		var context := _context(diag, candidate)
		paired = V101LoadoutTransaction.resolve_playtest_binding(_items, context, diag)
		if paired == null or not live.preview_stat_inputs_v101(level, paired.rows, paired.primary, paired.mastery).accepted:
			return false
	_menu_write_pending = true
	var saved := _store.save_snapshot(SaveSnapshot.create(candidate))
	_menu_write_pending = false
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return false
	if paired != null:
		live.change_stat_inputs_v101(level, paired.rows, paired.primary, paired.mastery)
	_publish(candidate, _items, expected + 1, true)
	offline.suspended_ms = -1
	offline.summary = report
	return true


func close_away() -> SaveResult:
	_settle()
	if offline == null or not has_selected_playable() or _menu_write_pending or _rank1_transaction_active:
		return checkpoint_current()
	# A passive open without measured rates must preserve legacy bytes until first mutation.
	if _revision == _loaded_revision and _closed_receipt_prefix == 0 and _stored_row().offline.source.is_empty():
		offline.interrupt()
		return checkpoint_current()
	if not _profile.offline_clock.active:
		var unchanged := SaveResult.new()
		unchanged.status = SaveResult.STATUS_OK
		return unchanged
	var count := _closed_receipt_prefix
	var candidate := _without_receipt_prefix(count) if count > 0 else _profile.duplicate(true)
	offline.stamp(candidate, false)
	_menu_write_pending = true
	var saved := _store.save_snapshot(SaveSnapshot.create(candidate))
	_menu_write_pending = false
	if saved.succeeded():
		offline.suspended_ms = int(offline.uptime.call())
		offline.interrupt()
		_profile = candidate
		_closed_receipt_prefix = 0
		_durable_revision = _revision
	return saved


func farm_started(area: StringName, event: ConquestEvent, retry: bool) -> bool:
	var row := _stored_row()
	if offline == null or not offline.start(row, String(area), event.attempt_id, event.cycle, event.tick, retry):
		return false
	var candidate := _profile.duplicate(true)
	candidate.characters[String(selected_id())] = row
	_publish(candidate, _items, _revision + 1)
	return true


func farm_progress() -> Dictionary:
	return Offline.best(_profile.characters[String(selected_id())].offline)


## Unsupported selection is a readable preservation state, never a write target.
func checkpoint_current() -> SaveResult:
	if _store != null:
		_store.wait_async() # Settle (and apply) any in-flight boundary write before a synchronous one.
	if _menu_write_pending or _rank1_transaction_active:
		var busy := SaveResult.new()
		var message := "Cannot checkpoint while first advancement is pending." if _rank1_transaction_active \
			else "Cannot checkpoint while a menu commit is pending."
		busy.diagnostics.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "checkpoint", message)
		return busy
	# Nothing changed since the primary was read: write nothing, so an older save stays as it is
	# (and is upgraded, with its copy, by the first real change).
	if has_selected_playable() and not (_revision == _loaded_revision and _closed_receipt_prefix == 0):
		return _checkpoint_receipt_prefix(_closed_receipt_prefix)
	var no_change := SaveResult.new()
	no_change.status = SaveResult.STATUS_OK
	return no_change


## P0-WP04: wave-boundary checkpoint off the frame. Same bytes as `checkpoint_current()` (the store
## runs the identical protocol on a detached snapshot); durability, the receipt prefix and the
## first-advancement read models only change when the committed result is joined on the main thread.
## Returns false when the caller must use the synchronous path.
func checkpoint_current_async() -> bool:
	if (_store == null or _menu_write_pending or _rank1_transaction_active or not has_selected_playable()
			or _store.wire_version() != V101ProfileSaveCodec.SAVE_VERSION):
		return false
	var count := _closed_receipt_prefix
	var retire := count > 0 and count <= _receipt_count()
	var candidate := _without_receipt_prefix(count) if retire else _profile.duplicate(true)
	var rev := _revision
	var handle := _store.begin_async_checkpoint(SaveSnapshot.create(_stamp(candidate)),
		func(saved: SaveResult) -> void: _on_async_checkpoint(saved, rev, retire, count, candidate))
	return handle != null


func _on_async_checkpoint(saved: SaveResult, rev: int, retire: bool, count: int, candidate: Dictionary) -> void:
	if saved == null or not saved.succeeded():
		# Stays dirty; the application surfaces the failure and the next checkpoint retries synchronously.
		async_checkpoint_finished.emit(saved)
		return
	if offline != null:
		_profile.offline_clock = candidate.offline_clock.duplicate()
	if rev == _revision and retire and count == _closed_receipt_prefix:
		_profile = candidate
		_closed_receipt_prefix = 0
	_durable_revision = maxi(_durable_revision, rev)
	async_checkpoint_finished.emit(saved)


## Join any in-flight boundary write (applying its completion) before a candidate is built from `_profile`.
func _settle() -> void:
	if _store != null:
		_store.wait_async()


func _receipt_count() -> int:
	var row: Dictionary = _profile["characters"][String(selected_id())]
	return row["reward_claim_ids"].size()


func _checkpoint_receipt_prefix(count: int) -> SaveResult:
	if count <= 0 or count > _receipt_count():
		var stamped := _stamp(_profile.duplicate(true))
		var full := _store.save_snapshot(SaveSnapshot.create(stamped))
		if full.succeeded():
			_profile = stamped
			_durable_revision = _revision
		return full
	var candidate := _without_receipt_prefix(count)
	var saved := _store.save_snapshot(SaveSnapshot.create(_stamp(candidate)))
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
		"quality_id": String(stored.quality_id()), "weapon_family": String(template.weapon_family_id),
		"visual_key": String(template.visual_key), "icon_key": String(template.icon_key)}


static func _is_base(row: Dictionary) -> bool:
	return row.get("class_id") == "base" and row.get("rank_id") == "base"


## Rank I or higher (V101-D89), with a profession.
static func _is_ranked(row: Dictionary) -> bool:
	return RankRules.order(StringName(row.get("rank_id", ""))) >= 1 \
		and row.get("class_id") != "base" and V101ItemTemplate.CLASSES.has(StringName(row.get("class_id", "")))


func _check_menu(expected_revision: int, safe_boundary: bool, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if not safe_boundary:
		diag.add(V101ProfileItems.CODE_BOUNDARY, "v101_profile_runtime", "menu", "Requires a safe menu boundary.")
		return false
	if (_menu_write_pending or _rank1_transaction_active or not is_ready() or expected_revision != _revision
			or _revision >= V101ProfileItems.MAX_SAFE_COUNTER):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "revision", "Unavailable profile or stale menu command.")
		return false
	return true


func _context(diag: ValidationResult, snapshot_data: Dictionary = {}, expected_attempt: int = -1,
		actor: ActorRef = null) -> V101LoadoutContext:
	var row: Dictionary = selected_row() if snapshot_data.is_empty() else (
		snapshot_data.get("characters", {}).get(String(selected_id()), {}))
	if not is_ready() or not _is_playable(row):
		diag.add(V101LoadoutTransaction.CODE_SCOPE, "v101_profile_runtime", "selected_character", "A selected playable character is required.")
		return null
	var context := V101LoadoutContext.new()
	context.character_id = selected_id()
	context.actor_ref = actor.duplicate_ref() if actor != null else null
	context.class_id = StringName(row["class_id"])
	context.rank_id = StringName(row["rank_id"])
	context.level = int(row["level"])
	context.allocation = AttributeAllocation.restore(context.level, context.rank_id,
		int(row["earned_attribute_points"]), row["attribute_allocations"],
		int(row["unspent_attribute_points"]), diag)
	if context.allocation == null:
		return null
	if _is_ranked(row):
		context.skill_tree = _skill_tree(context.class_id)
		context.learned_skills = row["learned_skills"].duplicate()
		context.skill_loadout = row["skill_loadout"].duplicate()
	if _w2_playtest != null:
		context.w2_playtest = _w2_playtest
		if _w2_mastery_binding_enabled:
			var attempt := int(row["attempt_counter"])
			if ((expected_attempt >= 0 and attempt != expected_attempt)
					or (actor != null and (expected_attempt <= 0 or actor.is_none() or actor.generation < 0))
					or row.get("character_id") != String(context.character_id)
					or not row.get("mastery_by_family") is Dictionary):
				_w2_reward_problem(diag, "mastery_scope", "The mastery bank requires the same committed character and attempt.")
				return null
			context.mastery_attempt_id = attempt
			var scope := V101WeaponMasteryRules.Scope.create(context.character_id, attempt,
				context.rank_id, context.level, V101W2MasteryRewardCredit.career_family(context.class_id))
			context.w2_mastery = V101LoadoutContext.MasteryInput.create(scope, row["mastery_by_family"], actor)
		# P0-WP01 (EXT-06): coefficients are explicit for every playable weapon.
		context.class_rules = AttributeScalingRule.class_rules()
		for family: StringName in V101ItemTemplate.weapon_families():
			context.family_rules[family] = AttributeScalingRule.family_rules(family)
	else:
		for family: StringName in V101W1BattleContent.FAMILIES:
			context.family_rules[family] = []
		context.family_passives = V101W1BattleContent.family_passives()
	return context


func _publish(profile: Dictionary, items: V101ProfileItems, next_revision: int, durable: bool = false) -> void:
	if StringName(profile.get("last_character_id", "")) != selected_id():
		_closed_receipt_prefix = 0
		_floor.clear()
		_filter_summary = ""
	_profile = profile
	_items = items
	_revision = next_revision
	if durable:
		_durable_revision = _revision


## The live session supplies the only clear proof. Never reuse the campaign attempt,
## its receipt list, the loot roller or the conquest reward publisher.
const Rift = preload("res://game/application/composition/v101_rift.gd")


func rift_write(operation: StringName, expected_revision: int, floor_id: int = 0,
		serial: int = 0) -> bool:
	_settle()
	var diag := ValidationResult.new()
	if not _loop_owner() or not _check_menu(expected_revision, true, diag):
		return false
	var candidate := _profile.duplicate(true)
	var row: Dictionary = candidate.characters[String(selected_id())]
	var state: Dictionary = row.rift
	var staged := _items
	var paid := 0
	var admitted_silver := false
	match operation:
		&"start":
			if not Rift.legal(row, floor_id) or not can_start_conquest():
				return false
			state.runs = int(state.runs) + 1
			state.start = floor_id
			state.last_floor = 0
		&"clear":
			var next := int(state.start) if state.last_floor == 0 else int(state.last_floor) + 1
			if serial < 1 or state.runs != serial or not state.pending.is_empty() or floor_id != next \
					or not Rift.representable(row, floor_id):
				return false
			paid = Rift.cogs(floor_id)
			if int(row.wallet.cogs) > SaveWireNumbers.MAX_SAFE_INTEGER - paid:
				return false
			row.wallet.cogs = str(int(row.wallet.cogs) + paid)
			state.last_floor = floor_id
			state.best_floor = maxi(floor_id, int(state.best_floor))
			if floor_id % 10 == 0:
				state.pending = Rift.silver(row, _catalog, floor_id)
				if state.pending.is_empty():
					return false
		&"claim":
			if state.pending.is_empty() or inventory_ids().size() >= V101ProfileItems.PACK_CAPACITY:
				return false
		_:
			return false
	if not state.pending.is_empty() and inventory_ids().size() < V101ProfileItems.PACK_CAPACITY:
		var offer: Dictionary = state.pending
		staged = _items.stage_admit(selected_id(), StringName(offer.template_id), &"silver",
			V101ItemWireCodec._decode_rows(offer.main, false, diag),
			V101ItemWireCodec._decode_rows(offer.affixes, true, diag), diag)
		if staged == null:
			return false
		state.pending = {}
		admitted_silver = true
		candidate.merge(V101ItemWireCodec.encode_item_fields(staged, diag), true)
		row.merge(V101ItemWireCodec.encode_location(staged, selected_id()), true)
	var accepted := diag.is_valid() and _commit_menu_update(candidate, staged, expected_revision, diag)
	if accepted and _farm_metrics != null:
		if operation == &"clear":
			_farm_metrics.rift_cleared(selected_id(), serial, floor_id, paid, admitted_silver, not state.pending.is_empty())
		elif operation == &"claim" and admitted_silver:
			_farm_metrics.rift_claimed(selected_id(), int(state.runs), int(state.last_floor))
	return accepted


func rift_model(current: int) -> Dictionary:
	var model := Rift.model(_profile.characters[String(selected_id())], current)
	model.has_room = inventory_ids().size() < V101ProfileItems.PACK_CAPACITY
	return model
