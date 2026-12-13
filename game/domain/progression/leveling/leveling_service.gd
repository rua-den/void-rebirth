class_name LevelingService
extends RefCounted
## EXP entitlement, threshold/overflow/cap rules (D10) and the level payoff hand-off (D15-h).
## Pure and stateless: the record and ledger are passed in and mutated only on success.
##
## D11-b ordering is the caller's: phase 5(b) per enemy death in ascending actor id call
## award() (EXP for the kill, once per key); phase 5(c) calls reconcile_stats() once for the
## player after the batch. Level-ups take effect on the NEXT tick's damage (D15-i) because the
## combat state only changes in 5(c).


## EXP entitlement for one kill: normal enemies floor(base * (100 + scale*(wave-1)) / 100);
## bosses are fixed. Returns -1 with diagnostics on unknown enemy or wave < 1.
@warning_ignore("integer_division")
static func exp_for_kill(
	table: LevelingTable, enemy_id: StringName, wave: int, diagnostics: ValidationResult
) -> int:
	if table.boss_exp.has(enemy_id):
		return int(table.boss_exp[enemy_id])
	if not table.base_exp.has(enemy_id):
		diagnostics.add(LevelingTable.CODE_UNKNOWN_ENEMY, String(enemy_id), "enemy_id", "No EXP value.")
		return -1
	if wave < 1:
		diagnostics.add(ValidationResult.CODE_OUT_OF_RANGE, String(enemy_id), "wave", "Wave must be >= 1.")
		return -1
	var scale_pct: int = 100 + table.exp_scale_pct_per_wave * (wave - 1)
	return int(table.base_exp[enemy_id]) * scale_pct / 100


## Grants EXP for one enemy kill once per (character, attempt, spawn) key, then applies it.
## An invalid input leaves record and ledger untouched (the key is not consumed).
static func award_kill(
	record: ProgressionRecord,
	ledger: ExpLedger,
	table: LevelingTable,
	character_id: StringName,
	attempt_id: int,
	spawn_id: StringName,
	enemy_id: StringName,
	wave: int
) -> ExpAwardResult:
	var result := ExpAwardResult.new()
	result.old_level = record.level
	result.new_level = record.level
	result.exp_after = record.exp_points
	if character_id == &"" or spawn_id == &"" or attempt_id < 0:
		result.diagnostics.add(ValidationResult.CODE_EMPTY_ID, "exp_key", "key", "Invalid entitlement key.")
		return result
	var amount: int = exp_for_kill(table, enemy_id, wave, result.diagnostics)
	if amount < 0:
		return result
	var record_issues: ValidationResult = record.validate(table)
	if not record_issues.is_valid():
		result.diagnostics.merge(record_issues)
		return result
	result.accepted = true
	if not ledger.try_grant(character_id, attempt_id, spawn_id):
		result.duplicate = true
		return result
	result.amount = amount
	_apply(record, table, amount, result)
	return result


## Applies raw EXP (no entitlement). Negative amounts and invalid records are rejected.
static func apply_exp(record: ProgressionRecord, table: LevelingTable, amount: int) -> ExpAwardResult:
	var result := ExpAwardResult.new()
	result.old_level = record.level
	result.new_level = record.level
	result.exp_after = record.exp_points
	if amount < 0:
		result.diagnostics.add(ValidationResult.CODE_NEGATIVE, "exp", "amount", "Amount must be >= 0.")
		return result
	var record_issues: ValidationResult = record.validate(table)
	if not record_issues.is_valid():
		result.diagnostics.merge(record_issues)
		return result
	result.accepted = true
	result.amount = amount
	_apply(record, table, amount, result)
	return result


## Loop bounded by max_level - level; each pass consumes a positive threshold.
static func _apply(record: ProgressionRecord, table: LevelingTable, amount: int, result: ExpAwardResult) -> void:
	var remaining: int = amount
	while record.level < table.max_level:
		var need: int = table.exp_to_next(record.level) - record.exp_points
		if remaining < need:
			record.exp_points += remaining
			remaining = 0
			break
		remaining -= need
		record.level += 1
		record.exp_points = 0
	if record.level >= table.max_level:
		record.exp_points = 0  # held at 0; leftover EXP is discarded
		result.discarded = remaining
	result.applied = amount - result.discarded
	result.new_level = record.level
	result.levels_gained = record.level - result.old_level
	result.exp_after = record.exp_points


## D15-h/D11-b 5(c): brings a player's combat state to the record's level through F02's
## single authority (hp + delta, no full heal). `contributions` are the current equipment
## contributions; level is passed as the level input, never as a contribution. Returns null
## when the state already has the record's level (nothing to do).
##
## Same-tick death: if the player died in phase 4, change_stat_inputs rejects with
## ActorCombatState.CODE_ACTOR_DEAD and mutates nothing. The progression record keeps the
## new level (earned EXP is kept, D03/D10); the consumer applies that level when the next
## attempt creates a fresh ActorCombatState (full HP, D03), so no heal or revival occurs now.
static func reconcile_stats(
	record: ProgressionRecord, state: ActorCombatState, contributions: Array[StatContribution]
) -> StatChangeResult:
	if state.level() == record.level:
		return null
	return state.change_stat_inputs(record.level, contributions)
