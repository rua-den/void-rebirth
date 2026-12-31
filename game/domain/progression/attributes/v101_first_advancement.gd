class_name V101FirstAdvancement
extends RefCounted
## V101-D02/03/04/05/15/16/31/32, C02. This stages a detached progression
## candidate only; V101-D95 adds Rank II and III through `stage_rank_up`. The authoritative application must bind the selected
## character, use its last durable world, and publish against the same
## revision. No storage, rewards, equipment, or runtime commands are issued.

const EXACT_MAX: int = (1 << 53) - 1
const X100_UNITS: StringName = &"points_x100"
const CODE_SCOPE: StringName = &"invalid_first_advancement_scope"
const CODE_FOUNDATION: StringName = &"durable_foundation_required"
const CODE_PROFESSION: StringName = &"invalid_first_profession"
const CODE_RESERVE_POLICY: StringName = &"invalid_rank1_reserve_policy"
const CODE_GATE: StringName = &"advancement_requirement_missing"
## V101-D95 (temporary tuning): banked EXP released by Rank II/III buys at most this many levels.
const RANK_UP_RELEASE_LEVELS: int = 5


class CharacterInput extends RefCounted:
	var _id: StringName
	var _revision: int
	var _class_id: StringName
	var _rank_id: StringName
	var _record: ProgressionRecord
	var _allocation: AttributeAllocation
	var _reserve_x100: int


## Values derived by the persistence owner from its validated durable
## snapshot, never a battle log, enemy-death cue, or UI boolean.
class FoundationCompletion extends RefCounted:
	var _character_id: StringName
	var _durable_revision: int


class ReservePolicy extends RefCounted:
	var _table: LevelingTable
	var _limit_x100: int


class Plan extends RefCounted:
	var character_id: StringName
	var expected_revision: int
	var class_id: StringName
	var rank_id: StringName = AttributeAllocation.RANK_1
	var career_family_id: StringName
	var refunded_points: int = 0
	var levels_from_reserve: int = 0
	var reserve_released_x100: int = 0
	var reserve_remaining_x100: int = 0
	var _record: ProgressionRecord
	var _allocation: AttributeAllocation

	func progression() -> ProgressionRecord:
		return _record.duplicate_record()

	func allocation() -> AttributeAllocation:
		return AttributeAllocation.restore(_record.level, rank_id, _allocation.earned(),
			_allocation.allocations(), _allocation.unspent(), ValidationResult.new())


## The trusted selected state can be ahead of an older durable boss clear,
## for example a player who completed Foundation before reaching Level 30.
static func capture_character(character: StringName, revision: int, profession: StringName,
		rank: StringName, record: ProgressionRecord, allocation: AttributeAllocation,
		reserve_x100: int, diag: ValidationResult) -> CharacterInput:
	if diag == null or not diag.is_valid():
		return null
	if (not V101ItemTemplate.valid_id(character) or not _safe(revision) or record == null
			or allocation == null or not _safe(reserve_x100) or not _safe(record.exp_points)
			or not V101ItemTemplate.CLASSES.has(profession)
			or ((profession == &"base") != (rank == AttributeAllocation.BASE))):
		_issue(diag, CODE_SCOPE, "character", "Expected a detached, scoped progression and reserve snapshot.")
		return null
	var ledger := AttributeAllocation.restore(record.level, rank, allocation.earned(),
		allocation.allocations(), allocation.unspent(), diag)
	if ledger == null:
		return null
	var out := CharacterInput.new()
	out._id = character
	out._revision = revision
	out._class_id = profession
	out._rank_id = rank
	out._record = record.duplicate_record()
	out._allocation = ledger
	out._reserve_x100 = reserve_x100
	return out


## The trusted owner reads this row only after its successful checkpoint.
## Shape alone does not prove durability. A v4 area block must be wholly valid, and its
## `foundation_complete` is the credit: earned by the Area 03 boss (EXT-05), or kept from an
## older save that beat the Hollow Warden. The W2 shape is only ever an older save:
## never pass `WorldProgressionState.legacy_view`, which has that shape but only tells Area 01.
static func from_durable_world(character: StringName, durable_revision: int,
		committed_world: Dictionary, diag: ValidationResult) -> FoundationCompletion:
	if diag == null or not diag.is_valid():
		return null
	if committed_world.has("foundation_complete"):
		if WorldProgressionState.from_wire_snapshot(committed_world,
				WorldProgressionState.durable_catalog()) == null:
			_issue(diag, CODE_FOUNDATION, "world", "Expected a valid durable area record.")
			return null
		if not _safe(durable_revision) or durable_revision <= 0 or not V101ItemTemplate.valid_id(character) \
				or not committed_world["foundation_complete"]:
			_issue(diag, CODE_FOUNDATION, "world", "A durable Foundation Boss clear is required.")
			return null
		return _completion(character, durable_revision)
	var areas: Variant = committed_world.get("area_unlocks")
	var frontier: Variant = committed_world.get("next_wave")
	if (not V101ItemTemplate.valid_id(character) or durable_revision <= 0 or not _safe(durable_revision)
			or committed_world.size() != 3 or typeof(frontier) != TYPE_INT
			or frontier < 1 or frontier > WaveFixture.FINAL_WAVE
			or typeof(committed_world.get("conquest_complete")) != TYPE_BOOL
			or not committed_world.get("conquest_complete") or not areas is Array
			or areas.size() != 2 or not areas.has("area_01") or not areas.has("area_02")):
		_issue(diag, CODE_FOUNDATION, "world", "A durable Foundation success and its area unlock are required.")
		return null
	for area: Variant in areas:
		if typeof(area) not in [TYPE_STRING, TYPE_STRING_NAME]:
			_issue(diag, CODE_FOUNDATION, "world", "Expected the two canonical area identities.")
			return null
	return _completion(character, durable_revision)


static func _completion(character: StringName, durable_revision: int) -> FoundationCompletion:
	var out := FoundationCompletion.new()
	out._character_id = character
	out._durable_revision = durable_revision
	return out


## No default release table, progression rate or policy budget. The caller
## supplies authored Rank I x100 data and a deliberate maximum release.
static func create_reserve_policy(table: LevelingTable, units: StringName,
		max_release_x100: int, diag: ValidationResult) -> ReservePolicy:
	if diag == null or not diag.is_valid():
		return null
	if units != X100_UNITS or not _valid_policy(table, max_release_x100, diag):
		if diag.is_valid():
			_issue(diag, CODE_RESERVE_POLICY, "units", "Reserve release must explicitly use points_x100.")
		return null
	var out := ReservePolicy.new()
	out._limit_x100 = max_release_x100
	out._table = LevelingTable.create(table.label, table.max_level, table.threshold_constant,
		table.threshold_linear, table.threshold_quadratic, table.exp_scale_pct_per_wave,
		table.base_exp, table.boss_exp)
	return out


## Can produce the same candidate twice from one old input without applying
## anything. The caller must not publish a stale revision; a current Rank I
## snapshot always rejects. No reserve release can mint a new entitlement.
static func stage(current: CharacterInput, completion: FoundationCompletion, profession: StringName,
		policy: ReservePolicy, diag: ValidationResult) -> Plan:
	if diag == null or not diag.is_valid():
		return null
	if (current == null or current._record == null or current._allocation == null
			or current._class_id != &"base" or current._rank_id != AttributeAllocation.BASE
			or current._record.level != AttributeAllocation.BASE_CAP or current._record.exp_points != 0
			or not V101ItemTemplate.valid_id(current._id) or not _safe(current._revision)
			or not _safe(current._reserve_x100)):
		_issue(diag, CODE_SCOPE, "character", "Only a current Base Level 30 character can choose a first profession.")
		return null
	if (completion == null or completion._character_id != current._id
			or completion._durable_revision <= 0 or completion._durable_revision > current._revision):
		_issue(diag, CODE_FOUNDATION, "scope", "Foundation completion must be durable for the selected character.")
		return null
	var family := _career_family(profession)
	if family == &"":
		_issue(diag, CODE_PROFESSION, "profession", "Choose one canonical Rank I profession, not an alias or trial item.")
		return null
	if policy != null and not _valid_policy(policy._table, policy._limit_x100, diag):
		return null
	var ledger := current._allocation.stage_first_advancement(
		current._record.level, current._rank_id, true)
	if ledger == null:
		_issue(diag, CODE_SCOPE, "allocation", "Cannot stage the first advancement refund.")
		return null
	var record := current._record.duplicate_record()
	var released := 0
	if policy != null:
		var offered := mini(current._reserve_x100, policy._limit_x100)
		if offered > 0:
			var result := LevelingService.apply_exp(record, policy._table, offered)
			diag.merge(result.diagnostics)
			if not result.accepted or not diag.is_valid():
				return null
			if result.levels_gained > 0 and not ledger.grant_levels(
					current._record.level, record.level, AttributeAllocation.RANK_1):
				_issue(diag, CODE_SCOPE, "allocation", "Reserve level transition cannot grant Rank I points.")
				return null
			# The shared service calls capped overflow discarded. This caller
			# subtracts only applied points; the unspent remainder stays banked.
			released = result.applied
	return _plan(current, profession, family, AttributeAllocation.RANK_1, record, ledger, released)


## V101-D91/D92/D95: Rank II or III, one candidate for one save. The profession is kept, all
## allocated points are refunded and banked EXP buys at most five levels; the rest stays banked.
## `table` is the x100 table of the target rank (`ExpFixtureData.for_rank`). Grants levels and
## attribute points only; skill points follow from the level.
static func stage_rank_up(current: CharacterInput, facts: AdvancementGate.Facts,
		table: LevelingTable, diag: ValidationResult) -> Plan:
	if diag == null or not diag.is_valid():
		return null
	if (current == null or current._record == null or current._allocation == null
			or RankRules.order(current._rank_id) < 1 or RankRules.next(current._rank_id) == &""
			or current._record.level != RankRules.cap(current._rank_id) or current._record.exp_points != 0
			or not V101ItemTemplate.valid_id(current._id) or not _safe(current._revision)
			or not _safe(current._reserve_x100)):
		_issue(diag, CODE_SCOPE, "character", "Only a current character at its rank cap can advance.")
		return null
	var target := RankRules.next(current._rank_id)
	if (facts == null or facts.character_id != current._id or facts.rank_id != current._rank_id
			or facts.level != current._record.level or facts.durable_revision <= 0
			or facts.durable_revision != current._revision):
		_issue(diag, CODE_SCOPE, "facts", "Gate facts must be durable and current for the selected character.")
		return null
	var unmet := AdvancementGate.missing(target, facts)
	if not unmet.is_empty():
		for requirement: StringName in unmet:
			_issue(diag, CODE_GATE, String(requirement), "Advancement requirement not met.")
		return null
	if not _valid_policy(table, 0, diag, RankRules.cap(target)):
		return null
	var ledger := current._allocation.stage_rank_advancement(current._record.level, current._rank_id)
	if ledger == null:
		_issue(diag, CODE_SCOPE, "allocation", "Cannot stage the advancement refund.")
		return null
	var record := current._record.duplicate_record()
	var budget := 0
	for level: int in range(record.level, mini(record.level + RANK_UP_RELEASE_LEVELS, table.max_level)):
		budget += table.exp_to_next(level)
	var offered := mini(current._reserve_x100, budget)
	var released := 0
	if offered > 0:
		var result := LevelingService.apply_exp(record, table, offered)
		diag.merge(result.diagnostics)
		if not result.accepted or not diag.is_valid():
			return null
		if result.levels_gained > 0 and not ledger.grant_levels(current._record.level, record.level, target):
			_issue(diag, CODE_SCOPE, "allocation", "Reserve level transition cannot grant points.")
			return null
		released = result.applied
	return _plan(current, current._class_id, _career_family(current._class_id), target, record,
		ledger, released)


static func _plan(current: CharacterInput, profession: StringName, family: StringName,
		target: StringName, record: ProgressionRecord, ledger: AttributeAllocation,
		released: int) -> Plan:
	var out := Plan.new()
	out.character_id = current._id
	out.expected_revision = current._revision
	out.class_id = profession
	out.rank_id = target
	out.career_family_id = family
	out.refunded_points = current._allocation.earned() - current._allocation.unspent()
	out.levels_from_reserve = record.level - current._record.level
	out.reserve_released_x100 = released
	out.reserve_remaining_x100 = current._reserve_x100 - released
	out._record = record
	out._allocation = ledger
	return out


static func _career_family(profession: StringName) -> StringName:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if V101ItemTemplate.FAMILY_CLASSES[family] == profession:
			return family
	return &""


## Validate the existing table before using it; guard its polynomial from
## integer overflow first, including unusually large but authored thresholds.
@warning_ignore("integer_division")
static func _valid_policy(table: LevelingTable, limit: int, diag: ValidationResult,
		cap: int = AttributeAllocation.RANK_1_CAP) -> bool:
	if (table == null or table.max_level != cap or not _safe(limit)
			or not _safe(table.threshold_constant) or not _safe(table.threshold_linear)
			or not _safe(table.threshold_quadratic) or not _safe(table.exp_scale_pct_per_wave)
			or not _valid_award_values(table.base_exp) or not _valid_award_values(table.boss_exp)):
		_issue(diag, CODE_RESERVE_POLICY, "table", "Expected an exact target-rank table and bounded release allowance.")
		return false
	var last_threshold_level := mini(cap - 1, RankRules.XP_CURVE_FLAT_LEVEL)
	var budget := EXACT_MAX - table.threshold_constant
	if table.threshold_linear > budget / last_threshold_level:
		_issue(diag, CODE_RESERVE_POLICY, "thresholds", "Linear threshold exceeds the exact x100 domain.")
		return false
	budget -= table.threshold_linear * last_threshold_level
	if table.threshold_quadratic > budget / (last_threshold_level * last_threshold_level):
		_issue(diag, CODE_RESERVE_POLICY, "thresholds", "Quadratic threshold exceeds the exact x100 domain.")
		return false
	diag.merge(table.validate())
	return diag.is_valid()


static func _valid_award_values(values: Dictionary) -> bool:
	for key: Variant in values:
		if (typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or not V101ItemTemplate.valid_id(StringName(key))
				or typeof(values[key]) != TYPE_INT or not _safe(values[key])):
			return false
	return true


static func _safe(value: int) -> bool:
	return value >= 0 and value <= EXACT_MAX


static func _issue(diag: ValidationResult, code: StringName, field: String, description: String) -> void:
	diag.add(code, "v101_first_advancement", field, description)
