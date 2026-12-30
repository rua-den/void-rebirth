class_name V101W2MasteryRewardCredit
extends RefCounted
## Read-only witness intake and detached output. No writer, RNG, level mutation, clock, or reward
## receipt. Only Runtime's already-validated earned reward boundary calls us.

static func reconcile(before: Dictionary, after: Dictionary, claims: Array[Dictionary],
		receipts: Array[Dictionary], table: LevelingTable, capture: V101ConquestRewards.W2ExpCapture,
		session: CombatSession, step: StepResult, player: ActorRef, facts: Dictionary = {}) -> Dictionary:
	facts.clear()
	var bank: Dictionary = before["mastery_by_family"].duplicate(true)
	var rank := StringName(before["rank_id"])
	var career: StringName = career_family(StringName(before.get("class_id", "base"))) \
		if rank == AttributeAllocation.RANK_1 else &""
	if (capture == null or session == null or step == null or player == null or not step.ran
			or session.generation() != step.generation or session.attempt_id() != step.attempt_id
			or player.generation != step.generation or player.actor_id <= 0
			or StringName(before["character_id"]) != step.character_id
			or StringName(after["character_id"]) != step.character_id
			or int(before["attempt_counter"]) != step.attempt_id
			or int(after["attempt_counter"]) != step.attempt_id
			or (rank != AttributeAllocation.BASE and rank != AttributeAllocation.RANK_1)
			or StringName(after["rank_id"]) != rank):
		return bank
	var accepted := capture.entries()
	var cap := AttributeAllocation.RANK_1_CAP if rank == AttributeAllocation.RANK_1 else AttributeAllocation.BASE_CAP
	if not _matches_awarded_exp(before, after, claims, receipts, table, accepted, cap, facts):
		return bank
	for index: int in accepted.size():
		var entry: V101ConquestRewards.W2AcceptedExp = accepted[index]
		var victim := ActorRef.create(step.generation, entry.actor_id)
		var proof := session.w2_lethal_origin_for_step(step, player, victim)
		if proof == null or not proof.matches(step, player, victim):
			continue
		var evidence := proof.values()
		if evidence.get("spawn_id") != entry.key.spawn_id:
			continue
		var scope := V101WeaponMasteryRules.Scope.create(step.character_id,
			step.attempt_id, rank, entry.award.new_level, career)
		var checked := ValidationResult.new()
		var already_paid: bool = before["reward_claim_ids"].has(entry.key.to_string_key())
		var credit := V101WeaponMasteryRules.plan_credit(scope, bank,
			V101WeaponMasteryRules.AwardSource.KILL, entry.key, proof.family_id(),
			entry.award, already_paid, checked)
		if credit != null and checked.is_valid() and credit.status == V101WeaponMasteryRules.CreditStatus.CREDITED:
			bank[String(credit.family_id)] = credit.bank_after_x100
	return bank


## The one trial family of a profession: its Rank I career (V101-D54). Empty for Base.
static func career_family(class_id: StringName) -> StringName:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if V101ItemTemplate.FAMILY_CLASSES.get(family) == class_id:
			return family
	return &""


## Match the untouched original results to the committed ordinary XP arc
## before using any of the optional information. Never recreate an award.
static func _matches_awarded_exp(before: Dictionary, after: Dictionary, claims: Array[Dictionary],
		receipts: Array[Dictionary], table: LevelingTable,
		accepted: Array[V101ConquestRewards.W2AcceptedExp], cap: int, facts: Dictionary = {}) -> bool:
	facts.clear()
	if (table == null or table.max_level != cap
			or accepted.size() != claims.size() or accepted.size() != receipts.size()):
		return false
	var level: int = int(before["level"])
	var exp: int = int(before["exp"])
	var reserve: int = int(before["exp_reserve"])
	var applied := 0
	var capped := 0
	var reserved := 0
	var facts_valid := true
	for index: int in accepted.size():
		var claim := claims[index]
		var entry := accepted[index]
		if (entry == null or entry.key == null or entry.award == null
				or entry.actor_id != claim["actor_id"]
				or entry.key.character_id != claim["character_id"]
				or entry.key.attempt_id != claim["attempt_id"]
				or entry.key.spawn_id != claim["spawn_id"]):
			return false
		var award := entry.award
		var checked := ValidationResult.new()
		var amount := LevelingService.exp_for_kill(table, StringName(claim["profile_id"]), int(claim["scale_wave"]), checked)
		if claim.has("elite"):
			amount *= EliteAffixes.XP_MULT
		if (not checked.is_valid() or not award.accepted or award.duplicate or award.diagnostics == null or not award.diagnostics.is_valid()
				or award.old_level != level or award.new_level < level or award.new_level > table.max_level
				or award.levels_gained != award.new_level - level
				or award.amount != amount or award.amount != receipts[index]["exp"]
				or not SaveWireNumbers.is_safe_integer(award.amount)
				or award.applied < 0 or award.applied > award.amount
				or award.discarded != award.amount - award.applied
				or (award.discarded > 0 and award.new_level != table.max_level)):
			return false
		var remaining := exp + award.applied
		for completed: int in range(level, award.new_level):
			var threshold := table.exp_to_next(completed)
			if threshold <= 0 or remaining < threshold:
				return false
			remaining -= threshold
		if (remaining != award.exp_after
				or (award.new_level == table.max_level and remaining != 0)
				or (award.new_level < table.max_level and remaining >= table.exp_to_next(award.new_level))):
			return false
		exp = remaining
		level = award.new_level
		var grant := mini(SaveWireNumbers.MAX_SAFE_INTEGER - reserve, award.discarded)
		reserve = mini(SaveWireNumbers.MAX_SAFE_INTEGER, reserve + award.discarded)
		var overflow := award.discarded - grant
		if facts_valid:
			var limit := SaveWireNumbers.MAX_SAFE_INTEGER
			if grant > limit - reserved or award.applied > limit - applied or overflow > limit - capped:
				facts_valid = false
			else:
				reserved += grant
				applied += award.applied
				capped += overflow
	var valid := level == int(after["level"]) and exp == int(after["exp"]) and reserve == int(after["exp_reserve"])
	if valid and facts_valid:
		facts.merge({"applied": applied, "reserve": reserved, "capped": capped})
	return valid
