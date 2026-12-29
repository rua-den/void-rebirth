class_name V101LoadoutTransaction
extends RefCounted
## W1.03c application seam: stage from current ownership, derive complete inputs,
## reconcile the existing HP owner once, and return accepted ownership.
## No retained candidate, signals, callbacks or persistence. Caller must publish
## the result synchronously and exclusively; durable checkpoint composition is W1.05/06.

const CODE_SCOPE: StringName = &"loadout_scope_mismatch"
const MASTERY_LV5_SOURCE: StringName = &"w2_mastery_lv5"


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
	if not _valid_inputs(items, context, diag):
		return rows
	var family := items.weapon_family(context.character_id)
	if context.w2_playtest != null and family != &"":
		var paired := resolve_playtest_binding(items, context, diag)
		return paired.rows if paired != null else rows
	rows = items.contributions(context.character_id)
	rows.append_array(V101ClassCatalog.core_contributions(context.class_id)) # Empty for Base.
	rows.append_array(SkillLoadoutTransaction.passive_rows(context.skill_tree, context.learned_skills, diag))
	rows.append_array(AttributeScalingRule.resolve(context.allocation, &"class_attributes", context.class_rules, diag))
	if family != &"":
		_append_family(rows, context, family, diag)
	if not diag.is_valid():
		rows.clear()
	return rows


static func _valid_inputs(items: V101ProfileItems, context: V101LoadoutContext, diag: ValidationResult) -> bool:
	if items == null or context == null or context.allocation == null:
		diag.add(ValidationResult.CODE_NULL_VALUE, "loadout", "inputs", "Items, context and allocation required.")
		return false
	if context.allocation.earned() != AttributeAllocation.earned_for(context.level, context.rank_id):
		diag.add(CODE_SCOPE, "loadout", "allocation", "Level/rank entitlement mismatch.")
		return false
	return items.validate_eligibility(context.character_id, context.class_id, context.rank_id, context.level, diag)


## The staged equipped instance supplies family, item rolls and eligibility.
## Never extract a live family from a presentation row or the incoming request.
static func resolve_playtest_binding(items: V101ProfileItems, context: V101LoadoutContext,
		diag: ValidationResult) -> V101W2PlaytestPolicy.BoundLoadout:
	if not _valid_inputs(items, context, diag) or context.w2_playtest == null:
		return null
	var family := items.weapon_family(context.character_id)
	var rules: Array[AttributeScalingRule] = []
	var authored: Variant = context.family_rules.get(family)
	if not authored is Array:
		diag.add(CODE_SCOPE, "loadout", "weapon_rules", "An opted-in equipped family requires explicit rules.")
		return null
	for value: Variant in authored:
		if not value is AttributeScalingRule:
			diag.add(CODE_SCOPE, "loadout", "weapon_rules", "Invalid equipped-family rule.")
			return null
		rules.append(value)
	var rows := items.contributions(context.character_id)
	rows.append_array(V101ClassCatalog.core_contributions(context.class_id))
	rows.append_array(SkillLoadoutTransaction.passive_rows(context.skill_tree, context.learned_skills, diag))
	var mastery: W2MasteryCombatStamp
	if context.w2_mastery != null:
		mastery = _append_mastery(rows, context, family, diag)
		if mastery == null:
			return null
	var paired := context.w2_playtest.compile_loadout(family, context.level, context.allocation,
		rows, context.class_rules, rules, diag, mastery, context.class_id)
	if paired == null:
		return null
	paired.class_actions = SkillLoadoutTransaction.class_actions(context.skill_tree,
		context.learned_skills, context.skill_loadout, family, diag)
	paired.timed_regen_bps = SkillLoadoutTransaction.timed_regen_bps(context.skill_tree, context.learned_skills, diag)
	paired.conditional_effects = SkillLoadoutTransaction.passive_conditions(context.skill_tree,
		context.learned_skills, diag)
	return paired if diag.is_valid() else null


## Resolve both milestones from one matching equipped-bank read. An explicit
## Level 0 stamp is the initial typed state for an opted-in actor; null is legacy.
static func _append_mastery(rows: Array[TypedStatContribution], context: V101LoadoutContext,
		family: StringName, diag: ValidationResult) -> W2MasteryCombatStamp:
	var input := context.w2_mastery
	var scope := input.scope()
	if (scope == null or scope.character_id != context.character_id
			or scope.rank_id != context.rank_id or scope.character_level != context.level
			or scope.attempt_id != context.mastery_attempt_id):
		diag.add(CODE_SCOPE, "loadout", "w2_mastery_identity", "Mastery character, rank, level and attempt must match the current context.")
		return null
	var actor := context.actor_ref
	var scoped_actor := input.actor_ref()
	var has_actor := actor != null and not actor.is_none()
	var has_scoped_actor := scoped_actor != null and not scoped_actor.is_none()
	if (has_actor != has_scoped_actor or (has_actor and (
			context.mastery_attempt_id < 1 or actor.generation < 0 or actor.actor_id <= 0
			or not actor.equals(scoped_actor)))):
		diag.add(CODE_SCOPE, "loadout", "w2_mastery_actor", "Mastery must match the current live actor and generation.")
		return null
	if ((scope.rank_id == AttributeAllocation.BASE and context.class_id != &"base")
			or (scope.rank_id == AttributeAllocation.RANK_1
			and V101ItemTemplate.FAMILY_CLASSES.get(scope.career_family_id, &"") != context.class_id)):
		diag.add(CODE_SCOPE, "loadout", "w2_mastery_career", "Mastery career must match the committed class.")
		return null
	var bonuses := V101WeaponMasteryRules.equipped_passives(scope, input.banks(), family, diag)
	if bonuses == null:
		return null
	if bonuses.physical_atk_bonus_bps > 0:
		rows.append(TypedStatContribution.create(MASTERY_LV5_SOURCE, StatRegistry.PHYSICAL_ATK,
			StatRegistry.PERCENT_BPS, bonuses.physical_atk_bonus_bps))
	if bonuses.magic_atk_bonus_bps > 0:
		rows.append(TypedStatContribution.create(MASTERY_LV5_SOURCE, StatRegistry.MAGIC_ATK,
			StatRegistry.PERCENT_BPS, bonuses.magic_atk_bonus_bps))
	return W2MasteryCombatStamp.create(family, bonuses.effective_level) if diag.is_valid() else null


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


## Serialized W1.05b composition seam. All arguments except expected_revision,
## operation and item/slot ID are supplied by the trusted application owner.
## No yield, signals or simulation steps between preflight, checkpoint and HP commit.
## A trusted binding preflight may hold the host boundary and return a no-fail
## commit closure. Never call an external observer here or after promotion.
## The caller immediately publishes the returned whole profile/owner/revision together.
## This is not the normal-launch facade; it must bind the real phase/selected actor.
static func checkpoint_command(current: V101ProfileItems, profile: Dictionary,
		current_revision: int, expected_revision: int, state: ActorCombatState,
		context: V101LoadoutContext, operation: StringName, id: StringName,
		safe_boundary: bool, store: ProfileSaveStore, diag: ValidationResult,
		prepare_binding: Callable = Callable()) -> Dictionary:
	if not _checkpoint_scope(store, current_revision, expected_revision, diag):
		return {}
	if not _check_scope(current, state, context, safe_boundary, diag):
		return {}
	if not _match_profile(current, profile, context, diag):
		return {}
	var staged := _stage_operation(current, context, operation, id, diag)
	if staged == null or not diag.is_valid():
		return {}
	var paired: V101W2PlaytestPolicy.BoundLoadout = null
	var rows: Array[TypedStatContribution] = []
	if context.w2_playtest != null:
		paired = resolve_playtest_binding(staged, context, diag)
		if paired == null or not prepare_binding.is_valid():
			return {}
		rows = paired.rows
	else:
		rows = resolve(staged, context, diag)
	if not diag.is_valid():
		return {}
	var primary: EffectivePrimarySnapshot = paired.primary if paired != null else null
	var mastery: W2MasteryCombatStamp = paired.mastery if paired != null else null
	var preserve_current_hp := operation == &"equip" or operation == &"unequip"
	var preview := state.preview_stat_inputs_v101(context.level, rows, primary, mastery, preserve_current_hp)
	diag.merge(preview.diagnostics)
	if not preview.accepted:
		return {}
	var candidate := _profile_with_items(profile, staged, context.character_id, diag)
	if not diag.is_valid():
		return {}
	var finish_binding := Callable()
	if prepare_binding.is_valid():
		finish_binding = (prepare_binding.call(paired, diag) if paired != null
			else prepare_binding.call(staged.weapon_family(context.character_id), diag))
		if not diag.is_valid() or not finish_binding.is_valid():
			return {}
	# No live mutation before durable promotion. Reconciliation after successful
	# promotion is deterministic from the exact prevalidated rows and unchanged actor.
	var saved := store.save_snapshot(SaveSnapshot.create(candidate))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return {}
	var change := state.change_stat_inputs_v101(context.level, rows, primary, mastery, preserve_current_hp)
	# No fallible external work follows promotion. Invariant: application caller
	# exclusively owns the boundary and storage hooks never mutate actor/profile.
	assert(change.accepted and change.hp_after == preview.hp_after and change.new_max_hp == preview.new_max_hp)
	if finish_binding.is_valid():
		finish_binding.call()
	return {"profile": candidate, "items": staged, "revision": current_revision + 1, "stat_change": change}


## Menu transaction: no live actor exists. Validate detached inputs with the
## same StatCalculator, then checkpoint before returning publishable values.
static func checkpoint_menu_command(current: V101ProfileItems, profile: Dictionary,
		current_revision: int, expected_revision: int, context: V101LoadoutContext,
		base_stats: ClassStatProfile, operation: StringName, id: StringName,
		safe_boundary: bool, store: ProfileSaveStore, diag: ValidationResult) -> Dictionary:
	if not _checkpoint_scope(store, current_revision, expected_revision, diag):
		return {}
	if not safe_boundary:
		diag.add(V101ProfileItems.CODE_BOUNDARY, "loadout", "command", "Requires a safe menu boundary.")
		return {}
	if current == null or context == null:
		diag.add(ValidationResult.CODE_NULL_VALUE, "loadout", "inputs", "Current ownership and selection scope required.")
		return {}
	if not _match_profile(current, profile, context, diag):
		return {}
	var staged := _stage_operation(current, context, operation, id, diag)
	if staged == null or not diag.is_valid():
		return {}
	var rows := resolve(staged, context, diag)
	if not diag.is_valid() or StatCalculator.calculate_v101(base_stats, context.level, rows, diag) == null:
		return {}
	var candidate := _profile_with_items(profile, staged, context.character_id, diag)
	if not diag.is_valid():
		return {}
	var saved := store.save_snapshot(SaveSnapshot.create(candidate))
	diag.merge(saved.diagnostics)
	if not saved.succeeded():
		return {}
	return {"profile": candidate, "items": staged, "revision": current_revision + 1}


static func _checkpoint_scope(store: ProfileSaveStore, current_revision: int,
		expected_revision: int, diag: ValidationResult) -> bool:
	if not diag.is_valid():
		return false
	if store == null or store.wire_version() != V101ProfileSaveCodec.SAVE_VERSION \
			or current_revision < 0 or current_revision >= V101ProfileItems.MAX_SAFE_COUNTER \
			or current_revision != expected_revision:
		diag.add(CODE_SCOPE, "loadout", "revision", "Stale command or unavailable checkpoint.")
		return false
	return true


static func _stage_operation(current: V101ProfileItems, context: V101LoadoutContext,
		operation: StringName, id: StringName, diag: ValidationResult) -> V101ProfileItems:
	match operation:
		&"equip":
			return current.stage_equip(context.character_id, id, context.class_id,
				context.rank_id, context.level, true, diag)
		&"unequip":
			return current.stage_unequip(context.character_id, id, true, diag)
		&"deposit", &"withdraw":
			return current.stage_transfer(context.character_id, id, operation == &"deposit", true, diag)
		_:
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, "loadout", "operation", "Unknown inventory command.")
			return null


static func _profile_with_items(profile: Dictionary, staged: V101ProfileItems,
		character_id: StringName, diag: ValidationResult) -> Dictionary:
	var candidate := profile.duplicate(true)
	candidate.merge(V101ItemWireCodec.encode_item_fields(staged, diag), true)
	candidate["characters"][String(character_id)].merge(
		V101ItemWireCodec.encode_location(staged, character_id), true)
	return candidate


static func _match_profile(current: V101ProfileItems, profile: Dictionary,
		context: V101LoadoutContext, diag: ValidationResult) -> bool:
	var selected := String(context.character_id)
	if profile.get("save_version") != V101ProfileSaveCodec.SAVE_VERSION or profile.get("last_character_id") != selected \
			or not profile.get("characters") is Dictionary:
		diag.add(CODE_SCOPE, "loadout", "selection", "Selected character does not match current profile.")
		return false
	var characters: Dictionary = profile["characters"]
	var rec: Variant = characters.get(selected)
	if not rec is Dictionary or rec.get("character_id") != selected \
			or rec.get("class_id") != String(context.class_id) or rec.get("rank_id") != String(context.rank_id) \
			or rec.get("level") != context.level or context.allocation == null \
			or rec.get("earned_attribute_points") != context.allocation.earned() \
			or rec.get("unspent_attribute_points") != context.allocation.unspent():
		diag.add(CODE_SCOPE, "loadout", "character", "Profile progression and context differ.")
		return false
	var allocations: Variant = rec.get("attribute_allocations")
	if not allocations is Dictionary or allocations.size() != AttributeAllocation.IDS.size():
		diag.add(CODE_SCOPE, "loadout", "allocation", "Profile allocation missing.")
		return false
	for stat: StringName in AttributeAllocation.IDS:
		if allocations.get(String(stat)) != context.allocation.points(stat):
			diag.add(CODE_SCOPE, "loadout", "allocation", "Stale allocated points.")
			return false
	var graph := V101ItemWireCodec.encode_item_fields(current, diag)
	for key: String in graph:
		if profile.get(key) != graph[key]:
			diag.add(CODE_SCOPE, "loadout", "ownership", "Current item owner does not match profile.")
			return false
	if not diag.is_valid() or characters.size() != current.character_ids().size():
		diag.add(CODE_SCOPE, "loadout", "ownership", "Character ownership set differs.")
		return false
	for char_id: StringName in current.character_ids():
		var row: Variant = characters.get(String(char_id))
		var location := V101ItemWireCodec.encode_location(current, char_id)
		if not row is Dictionary or row.get("inventory") != location["inventory"] \
				or row.get("equipment") != location["equipment"]:
			diag.add(CODE_SCOPE, "loadout", "ownership", "Character locations differ.")
			return false
	return true
