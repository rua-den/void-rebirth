class_name LootRoller
extends RefCounted
## Pure, deterministic loot selection (D06, D08, D11-d). The RandomNumberGenerator is the run's
## `loot_rng`, owned and seeded by the caller. Draw order per roll:
##   starter: pick only; normal kill: drop roll then (on success) pick; boss: pick only.
## Rolling never looks at inventory state, so draws are identical whether or not the item is
## later rejected as full (D06).

var _content: LootContent


static func create(content: LootContent) -> LootRoller:
	var roller := LootRoller.new()
	roller._content = content
	return roller


## Table for a normal kill: waves 1..tier1_max -> tier1, ..tier2_max -> tier2, above and farm -> tier3.
func table_for_wave(wave: int, is_farm: bool) -> StringName:
	if is_farm or wave > _content.tier2_max_wave:
		return LootContent.TABLE_TIER3
	if wave > _content.tier1_max_wave:
		return LootContent.TABLE_TIER2
	return LootContent.TABLE_TIER1


## First-ever kill (is_first_kill == item_counter == 0): one tier1 pick, no drop roll.
func roll_normal(
	enemy_type: StringName,
	wave: int,
	is_farm: bool,
	is_first_kill: bool,
	rng: RandomNumberGenerator
) -> LootRollResult:
	var result := LootRollResult.new()
	if _content == null:
		result.error = LootRollResult.ERROR_INVALID_CONTENT
		return result
	if rng == null:
		result.error = LootRollResult.ERROR_NO_RNG
		return result
	if wave < 1:
		result.error = LootRollResult.ERROR_INVALID_WAVE
		return result
	if is_first_kill:
		result.source = LootRollResult.SOURCE_STARTER
		_pick(result, LootContent.TABLE_TIER1, rng)
		return result
	if not _content.drop_pct_by_enemy.has(enemy_type):
		result.error = LootRollResult.ERROR_UNKNOWN_ENEMY_TYPE
		return result
	result.source = LootRollResult.SOURCE_NORMAL
	result.drop_roll = rng.randi_range(1, 100)
	result.draws_consumed += 1
	var chance: int = _content.drop_pct_by_enemy[enemy_type]
	if result.drop_roll > chance:
		result.table_id = table_for_wave(wave, is_farm)
		return result
	_pick(result, table_for_wave(wave, is_farm), rng)
	return result


## Boss kill: always one pick from the boss table (takes priority over the starter drop).
func roll_boss(rng: RandomNumberGenerator) -> LootRollResult:
	var result := LootRollResult.new()
	if _content == null:
		result.error = LootRollResult.ERROR_INVALID_CONTENT
		return result
	if rng == null:
		result.error = LootRollResult.ERROR_NO_RNG
		return result
	result.source = LootRollResult.SOURCE_BOSS
	_pick(result, LootContent.TABLE_BOSS, rng)
	return result


func _pick(result: LootRollResult, table_id: StringName, rng: RandomNumberGenerator) -> void:
	result.table_id = table_id
	result.pick_roll = rng.randi_range(1, _content.table_total(table_id))
	result.draws_consumed += 1
	result.template_id = template_for_roll(table_id, result.pick_roll)
	result.dropped = true


## Walks the table in order; returns &"" when roll is outside 1..total.
func template_for_roll(table_id: StringName, roll: int) -> StringName:
	if not _content.tables.has(table_id) or roll < 1:
		return &""
	return id_for_weight_roll(_content.tables[table_id]["ids"], _content.tables[table_id]["weights"], roll)


## Pure ordered walk; callers own validation of parallel IDs/positive weights.
static func id_for_weight_roll(ids: Array, weights: Array, roll: int) -> StringName:
	if roll < 1:
		return &""
	var remaining: int = roll
	for index: int in ids.size():
		remaining -= weights[index]
		if remaining <= 0:
			return ids[index]
	return &""
