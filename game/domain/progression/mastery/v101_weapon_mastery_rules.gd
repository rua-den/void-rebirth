class_name V101WeaponMasteryRules
extends RefCounted
## W2 points_x100 rules: no save writer, entropy, retained ledger, or combat
## effects. The reward owner settles one accepted kill and persists its receipt.
## FINAL_W2_PLAN@9173938, delegated 02:05/02:10 ICT.

enum AwardSource { UNAVAILABLE, KILL, RESERVE_RELEASE }
enum CreditStatus { CREDITED, DUPLICATE, RESERVE_RELEASE, NO_ORIGIN, FROZEN, ZERO }

# Exact JSON-integer domain shared by the profile owner. This is an engineering
# limit, not a gameplay XP limit; an overflow is diagnosed, never saturated.
const MAX_XP_X100: int = (1 << 53) - 1
const MAX_MASTERY_LEVEL: int = AttributeAllocation.RANK_1_CAP
const ATTACK_MILESTONE_LEVEL: int = 5
const ATTACK_MILESTONE_BPS: int = 1000
const SPLASH_MILESTONE_LEVEL: int = 8
const SPLASH_PRE_DEF_BPS: int = 8000
const SPLASH_RADIUS_WORLD_UNITS: float = 48.0

const CODE_BAD_SCOPE: StringName = &"invalid_w2_mastery_scope"
const CODE_BAD_BANK: StringName = &"invalid_w2_mastery_bank"
const CODE_BAD_AWARD: StringName = &"invalid_w2_mastery_award"
const CODE_CAPACITY: StringName = &"w2_mastery_bank_not_representable"


class Scope extends RefCounted:
	var character_id: StringName = &""
	var attempt_id: int = 0
	var rank_id: StringName = &""
	var character_level: int = 0
	## Explicit committed career line after promotion. Empty in Base.
	var career_family_id: StringName = &""

	static func create(id: StringName, attempt: int, rank: StringName, level: int,
			career: StringName = &"") -> Scope:
		var scope := Scope.new()
		scope.character_id = id
		scope.attempt_id = attempt
		scope.rank_id = rank
		scope.character_level = level
		scope.career_family_id = career
		return scope


class CreditPlan extends RefCounted:
	var status: CreditStatus = CreditStatus.NO_ORIGIN
	var claim_key: String = ""
	var family_id: StringName = &""
	var bank_before_x100: int = 0
	var bank_after_x100: int = 0
	var credit_x100: int = 0


class EquippedPassives extends RefCounted:
	var family_id: StringName = &""
	var effective_level: int = 0
	var physical_atk_bonus_bps: int = 0
	var magic_atk_bonus_bps: int = 0
	## Unlock metadata. This is not permission to fire a secondary hit.
	var normal_splash_unlocked: bool = false


## Cumulative threshold for the given mastery level (not the amount from its
## predecessor). Zero is the untrained level; unsupported levels are invalid.
static func threshold_x100(level: int) -> int:
	if level < 0 or level > MAX_MASTERY_LEVEL:
		return -1
	if level == 0:
		return 0
	var steps := level - 1
	return ProgressionRecord.POINTS_X100_SCALE * (100 + 25 * steps + 5 * steps * steps)


## Pure projection: cap the visible/effective level, never the stored XP.
static func effective_level(bank_x100: int, character_level: int, rank_id: StringName) -> int:
	if not _valid_nonnegative(bank_x100) or AttributeAllocation.earned_for(character_level, rank_id) < 0:
		return -1
	var lower := 0
	var upper := mini(character_level, MAX_MASTERY_LEVEL)
	while lower < upper:
		@warning_ignore("integer_division")
		var middle: int = (lower + upper + 1) / 2
		if threshold_x100(middle) <= bank_x100:
			lower = middle
		else:
			upper = middle - 1
	return lower


## Plan a single write to the frozen accepted-action family. Do not pass the
## now-equipped family here. already_paid comes from the caller's authoritative
## persisted receipts; it does not create a separate mastery ledger.
## The caller must publish the returned bank with that receipt and the original
## EXP result in one transaction. Passing the same stale bank and accepted
## receipt as new twice cannot be made idempotent by a pure function.
static func plan_credit(scope: Scope, banks: Dictionary, source: AwardSource,
		claim: RewardEntitlementKey, origin_family_id: StringName, award: ExpAwardResult,
		already_paid: bool, diag: ValidationResult) -> CreditPlan:
	if diag == null or not diag.is_valid() or not _validate_scope(scope, diag) or not _validate_banks(scope, banks, diag):
		return null
	if source == AwardSource.RESERVE_RELEASE:
		return _no_credit(CreditStatus.RESERVE_RELEASE)
	if source != AwardSource.KILL or not _valid_claim(scope, claim):
		_problem(diag, CODE_BAD_AWARD, "claim", "A scoped accepted-kill entitlement is required.")
		return null
	var key_text := claim.to_string_key()
	if already_paid or (award != null and award.accepted and award.duplicate):
		return _no_credit(CreditStatus.DUPLICATE, key_text)
	if (award == null or not award.accepted or award.diagnostics == null
			or not award.diagnostics.is_valid() or not _valid_nonnegative(award.amount)
			or not _valid_nonnegative(award.applied) or not _valid_nonnegative(award.discarded)
			or award.applied > award.amount or award.discarded != award.amount - award.applied):
		_problem(diag, CODE_BAD_AWARD, "exp", "Expected the original accepted character EXP award and exact applied/reserve split.")
		return null
	if origin_family_id == &"":
		return _no_credit(CreditStatus.NO_ORIGIN, key_text)
	if not V101ItemTemplate.FAMILY_CLASSES.has(origin_family_id):
		_problem(diag, CODE_BAD_AWARD, "origin_family", "Unknown authoritative origin family.")
		return null
	if not _can_advance(scope, origin_family_id):
		return _no_credit(CreditStatus.FROZEN, key_text)
	if award.amount == 0:
		return _no_credit(CreditStatus.ZERO, key_text)
	var old: int = banks.get(origin_family_id, 0)
	if award.amount > MAX_XP_X100 - old:
		_problem(diag, CODE_CAPACITY, String(origin_family_id), "Full mastery credit exceeds exact bank storage; no partial write.")
		return null
	var plan := CreditPlan.new()
	plan.status = CreditStatus.CREDITED
	plan.claim_key = key_text
	plan.family_id = origin_family_id
	plan.bank_before_x100 = old
	plan.bank_after_x100 = old + award.amount
	# .amount already includes reserve-bound XP; do not add .discarded again.
	plan.credit_x100 = award.amount
	return plan


## A different equipped family never borrows a bank, and a frozen old family
## does not become a Rank I passive. This returns numbers, not stat writes.
static func equipped_passives(scope: Scope, banks: Dictionary, equipped_family: StringName,
		diag: ValidationResult) -> EquippedPassives:
	if diag == null or not diag.is_valid() or not _validate_scope(scope, diag) or not _validate_banks(scope, banks, diag):
		return null
	var result := EquippedPassives.new()
	if equipped_family == &"":
		return result
	if not V101ItemTemplate.FAMILY_CLASSES.has(equipped_family):
		_problem(diag, CODE_BAD_SCOPE, "equipped_family", "Expected a canonical equipped weapon family.")
		return null
	result.family_id = equipped_family
	if not _can_advance(scope, equipped_family):
		return result
	result.effective_level = effective_level(banks.get(equipped_family, 0), scope.character_level, scope.rank_id)
	if result.effective_level >= ATTACK_MILESTONE_LEVEL:
		result.physical_atk_bonus_bps = ATTACK_MILESTONE_BPS
		result.magic_atk_bonus_bps = ATTACK_MILESTONE_BPS
	result.normal_splash_unlocked = result.effective_level >= SPLASH_MILESTONE_LEVEL
	return result


## The combat caller supplies the effective level frozen on the accepted
## action. This does not choose a secondary, compute damage, or trigger a hit.
static func normal_splash_eligible(frozen_origin_family: StringName, mastery_level_at_start: int,
		equipped_family_at_impact: StringName, category: StringName, is_secondary: bool) -> bool:
	return (not is_secondary and category == ActionDef.NORMAL and V101ItemTemplate.supports_weapon_family(frozen_origin_family)
		and frozen_origin_family == equipped_family_at_impact
		and mastery_level_at_start >= SPLASH_MILESTONE_LEVEL and mastery_level_at_start <= MAX_MASTERY_LEVEL)


static func _validate_scope(scope: Scope, diag: ValidationResult) -> bool:
	if (scope == null or not V101ItemTemplate.valid_id(scope.character_id)
			or not _valid_nonnegative(scope.attempt_id)
			or AttributeAllocation.earned_for(scope.character_level, scope.rank_id) < 0
			or (scope.rank_id == AttributeAllocation.BASE and scope.career_family_id != &"")
			or (RankRules.order(scope.rank_id) >= 1
			and not V101ItemTemplate.TRIAL_FAMILIES.has(scope.career_family_id))):
		_problem(diag, CODE_BAD_SCOPE, "scope", "Expected a valid rank level and committed career context.")
		return false
	return true


static func _validate_banks(scope: Scope, banks: Dictionary, diag: ValidationResult) -> bool:
	var seen: Dictionary = {}
	var profession: StringName = V101ItemTemplate.FAMILY_CLASSES.get(scope.career_family_id, &"")
	for key: Variant in banks:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or typeof(banks[key]) != TYPE_INT:
			_problem(diag, CODE_BAD_BANK, "banks", "Canonical family and exact nonnegative x100 integer required.")
			return false
		var family := StringName(key)
		if (seen.has(family) or not V101ItemTemplate.FAMILY_CLASSES.has(family)
				or not _valid_nonnegative(banks[key])
				or (not V101ItemTemplate.TRIAL_FAMILIES.has(family)
				and (RankRules.order(scope.rank_id) < 1 or V101ItemTemplate.FAMILY_CLASSES[family] != profession))):
			_problem(diag, CODE_BAD_BANK, String(family), "Invalid bank scope, duplicate identity, or unsafe integer.")
			return false
		seen[family] = true
	return true


static func _can_advance(scope: Scope, family_id: StringName) -> bool:
	if scope.rank_id == AttributeAllocation.BASE:
		return V101ItemTemplate.TRIAL_FAMILIES.has(family_id)
	var profession: StringName = V101ItemTemplate.FAMILY_CLASSES.get(scope.career_family_id, &"")
	return V101ItemTemplate.is_weapon_family_eligible(family_id, profession, scope.rank_id)


static func _valid_claim(scope: Scope, claim: RewardEntitlementKey) -> bool:
	return (claim != null and claim.is_valid() and claim.character_id == scope.character_id
		and claim.attempt_id == scope.attempt_id and V101ItemTemplate.valid_id(claim.spawn_id))


static func _valid_nonnegative(value: int) -> bool:
	return value >= 0 and value <= MAX_XP_X100


static func _no_credit(status: CreditStatus, claim_key: String = "") -> CreditPlan:
	var plan := CreditPlan.new()
	plan.status = status
	plan.claim_key = claim_key
	return plan


static func _problem(diag: ValidationResult, code: StringName, field: String, message: String) -> void:
	diag.add(code, "v101_weapon_mastery", field, message)
