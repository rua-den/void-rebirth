class_name V101LoadoutTransaction
extends RefCounted
## W1.03c application seam: stage from current ownership, derive complete inputs,
## reconcile the existing HP owner once, and return accepted ownership.
## No retained candidate, signals, callbacks or persistence. Caller must publish
## the result synchronously and exclusively; durable checkpoint composition is W1.05/06.

const CODE_SCOPE: StringName = &"loadout_scope_mismatch"


static func equip(current: V101ProfileItems, state: ActorCombatState,
		context: V101LoadoutContext, item_id: StringName, safe_boundary: bool,
		diag: ValidationResult) -> V101ProfileItems:
	if not _check_scope(current, state, context, safe_boundary, diag):
		return null
	var staged := current.stage_equip(context.character_id, item_id, context.class_id,
		context.rank_id, context.level, safe_boundary, diag)
	return _reconcile(staged, state, context, diag)


static func unequip(current: V101ProfileItems, state: ActorCombatState,
		context: V101LoadoutContext, slot: StringName, safe_boundary: bool,
		diag: ValidationResult) -> V101ProfileItems:
	if not _check_scope(current, state, context, safe_boundary, diag):
		return null
	var staged := current.stage_unequip(context.character_id, slot, safe_boundary, diag)
	return _reconcile(staged, state, context, diag)


## Also usable at spawn: no HP mutation or final-stat arithmetic here.
## Includes only the equipped family's rules and passive, never previous family rows.
## Caller must check diagnostics before using returned rows.
static func resolve(items: V101ProfileItems, context: V101LoadoutContext,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	if items == null or context == null or context.allocation == null:
		diag.add(ValidationResult.CODE_NULL_VALUE, "loadout", "inputs", "Items, context and allocation required.")
		return rows
	if context.allocation.earned() != AttributeAllocation.earned_for(context.level, context.rank_id):
		diag.add(CODE_SCOPE, "loadout", "allocation", "Level/rank entitlement mismatch.")
		return rows
	if not items.validate_eligibility(context.character_id, context.class_id, context.rank_id, context.level, diag):
		return rows
	rows = items.contributions(context.character_id)
	rows.append_array(AttributeScalingRule.resolve(context.allocation, &"class_attributes", context.class_rules, diag))
	var family := items.weapon_family(context.character_id)
	if family != &"":
		_append_family(rows, context, family, diag)
	if not diag.is_valid():
		rows.clear()
	return rows


static func _append_family(rows: Array[TypedStatContribution], context: V101LoadoutContext,
		family: StringName, diag: ValidationResult) -> void:
	var raw_rules: Variant = context.family_rules.get(family)
	var raw_passives: Variant = context.family_passives.get(family)
	if not raw_rules is Array or not raw_passives is Array:
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "weapon_stats", "Explicit family rules and passive required.")
		return
	var rules: Array[AttributeScalingRule] = []
	for value: Variant in raw_rules:
		if not value is AttributeScalingRule:
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "weapon_rules", "Invalid scaling rule.")
			return
		rules.append(value)
	rows.append_array(AttributeScalingRule.resolve(
		context.allocation, StringName("weapon_attributes_" + String(family)), rules, diag))
	var seen: Dictionary = {}
	for value: Variant in raw_passives:
		if not value is TypedStatContribution:
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "weapon_passive", "Invalid contribution.")
			return
		var row: TypedStatContribution = value
		diag.merge(row.validate("weapon_passive"))
		var key := [row.source_id, row.stat_id, row.modifier_kind]
		if seen.has(key):
			diag.add(ValidationResult.CODE_DUPLICATE_ID, String(family), "weapon_passive", "Repeated passive row.")
			return
		seen[key] = true
		rows.append(row.duplicate_contribution())


static func _check_scope(current: V101ProfileItems, state: ActorCombatState,
		context: V101LoadoutContext, safe_boundary: bool, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if not safe_boundary:
		diag.add(V101ProfileItems.CODE_BOUNDARY, "loadout", "command", "Requires non-combat boundary.")
		return false
	if current == null or state == null or context == null or context.actor_ref == null:
		diag.add(ValidationResult.CODE_NULL_VALUE, "loadout", "inputs", "Current ownership, player and scope required.")
		return false
	if not state.actor().equals(context.actor_ref) or state.level() != context.level:
		diag.add(CODE_SCOPE, "loadout", "actor", "Actor generation, identity or level changed.")
		return false
	return current.validate_eligibility(context.character_id, context.class_id,
		context.rank_id, context.level, diag)


static func _reconcile(staged: V101ProfileItems, state: ActorCombatState,
		context: V101LoadoutContext, diag: ValidationResult) -> V101ProfileItems:
	if staged == null or not diag.is_valid():
		return null
	var rows := resolve(staged, context, diag)
	if not diag.is_valid():
		return null
	var result := state.change_stat_inputs_v101(context.level, rows)
	diag.merge(result.diagnostics)
	return staged if result.accepted else null
