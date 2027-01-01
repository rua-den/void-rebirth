class_name V101W2PlaytestPolicy
extends RefCounted
## Explicit, isolated playtest inputs. This policy never infers owner tuning,
## advances a wave, changes battle defaults or writes a profile.

const LAUNCH_FLAG: String = "--w2-playtest"
const SAVE_DIRECTORY: String = ProfileSaveStore.V101_DIRECTORY + "w2_playtest/"

const REWARD_LAUNCH_FLAG: String = "--w2-reward-playtest"
const REWARD_SAVE_DIRECTORY: String = ProfileSaveStore.V101_DIRECTORY + "w2_reward_playtest/"

enum Launch { W1_DEFAULT, W2_OPT_IN, INVALID, W2_REWARD_OPT_IN }


class StarterRow extends RefCounted:
	var template: V101ItemTemplate
	var main_rolls: Array[ItemRolledValue] = []

	static func create(item: V101ItemTemplate, rolls: Array[ItemRolledValue]) -> StarterRow:
		var row := StarterRow.new()
		row.template = item
		row.main_rolls = rolls
		return row


## One detached candidate for the selected family, used for spawn, preview and
## the serialized swap boundary. The typed host copies it again on admission.
class BoundLoadout extends RefCounted:
	var family: StringName = &""
	var actions: Array[ActionDef] = []
	## Slotted class actives in slot order, compiled for `family` (V101-D64). Empty for Base.
	var class_actions: Array[ActionDef] = []
	var timed_regen_bps: int = 0
	var conditional_effects: Array[ConditionalSkillEffect] = []
	var rows: Array[TypedStatContribution] = []
	var primary: EffectivePrimarySnapshot
	var final_stats: StatBlock
	var mastery: W2MasteryCombatStamp
	var class_id: StringName = &"base"

	func player_spawn(character: StringName, level: int, position: Vector2) -> ActorSpawn:
		if (not V101ItemTemplate.valid_id(character) or primary == null or primary.family_id() != family
				or (mastery != null and not mastery.valid_for(primary, level))
				or actions.size() != 2 or actions[0].origin_family_id != family or actions[1].origin_family_id != family
				or class_actions.any(func(action: ActionDef) -> bool:
					return action.category != ActionDef.CLASS_ACTIVE or action.origin_family_id != family)):
			return null
		var spawn := ActorSpawn.new()
		spawn.team = Combatant.Team.PLAYER
		spawn.critical_chance_bps = 1000
		spawn.definition_id = &"base"
		spawn.character_id = character
		spawn.profile = V101W2PlaytestPolicy.stat_profile(class_id)
		spawn.level = level
		spawn.position = position
		spawn.radius = FixtureCombatTables.radius(&"warrior")
		for row: TypedStatContribution in rows:
			spawn.typed_contributions.append(row.duplicate_contribution())
		for effect: ConditionalSkillEffect in conditional_effects:
			spawn.conditional_effects.append(effect.duplicate_effect())
		spawn.effective_primary = primary.duplicate_snapshot()
		if mastery != null:
			spawn.w2_mastery = mastery.duplicate_stamp()
		spawn.normal_action_id = actions[0].action_id
		spawn.action_definitions = [actions[0].duplicate_def(), actions[1].duplicate_def()]
		for action: ActionDef in class_actions:
			spawn.action_definitions.append(action.duplicate_def())
		return spawn

	## Modify only periodic recovery. Hit and kill awards retain their authored values.
	@warning_ignore("integer_division")
	func resource_rule() -> ClassResourceRule:
		var rule := ClassResourceRule.from_row(V101ClassCatalog.resource_row(class_id))
		if rule == null or timed_regen_bps < 0 or timed_regen_bps > StatRegistry.MAX_PERCENT_BPS:
			return null
		var bonus := timed_regen_bps + V101W2BaseWeaponContent.timed_regen_bps(family)
		if bonus > StatRegistry.MAX_PERCENT_BPS:
			return null
		rule.regen_x100 = rule.regen_x100 * (StatRegistry.BPS + bonus) / StatRegistry.BPS
		return rule if rule.is_valid() else null

	## The class resource pool and slots of the spawned actor, before its first tick. A class
	## character has the pool even with no slotted skill; Base registers nothing. `rank_id` bounds
	## the slot count (V101-D89).
	func register_class_pool(host: SimulationHost, actor: ActorRef,
			rank_id: StringName = AttributeAllocation.RANK_1) -> bool:
		if not V101ClassCatalog.has_class(class_id):
			return true
		var rule := resource_rule()
		var ids: Array[StringName] = []
		for action: ActionDef in class_actions:
			ids.append(action.action_id)
		return rule != null and host.register_class_actions(actor, rank_id, ids,
			rule.resource_id, rule.capacity_x100, rule.initial_x100, rule.regen_x100,
			rule.regen_interval_ticks, rule)


var _uses_reward_namespace := false
var _catalog: Dictionary = {}
var _starters: Dictionary[StringName, V101ItemInstance] = {}


## Ordinary entry and the exact F5 compatibility alias select identical W2.
## Reserve the W2 option family: malformed, retired and repeated options
## cannot reach a composer. Unrelated render arguments stay untouched.
static func launch_mode(user_args: PackedStringArray, diag: ValidationResult,
		engine_args: PackedStringArray = PackedStringArray()) -> Launch:
	# Godot can retain an unrecognized pre-separator option in engine args.
	# Do not mistake a misplaced reserved option for ordinary no-args launch.
	for arg: String in engine_args:
		if _reserved_launch_option(arg):
			_problem(diag, "launch", "W2 launch options must follow the argument separator.")
			return Launch.INVALID
	var seen_reward_alias := false
	for arg: String in user_args:
		if not _reserved_launch_option(arg):
			continue
		if arg == LAUNCH_FLAG:
			_problem(diag, "launch", "The old W2 option is no longer supported. Start normally.")
			return Launch.INVALID
		if arg != REWARD_LAUNCH_FLAG or seen_reward_alias:
			_problem(diag, "launch", "Invalid or repeated W2 launch option. Start normally.")
			return Launch.INVALID
		seen_reward_alias = true
	return Launch.W2_REWARD_OPT_IN


static func _reserved_launch_option(arg: String) -> bool:
	return arg.strip_edges().to_lower().begins_with("--w2")


## Historical owner kit is retained for explicit, isolated test composition.
static func create_owner_kit(diag: ValidationResult) -> V101W2PlaytestPolicy:
	var rows: Array[StarterRow] = []
	for starter: V101W2OwnerPlaytestStarters.Starter in V101W2OwnerPlaytestStarters.compile(diag):
		rows.append(StarterRow.create(starter.template, [starter.roll]))
	return create(rows, diag)


## Construct the separate reward-trial namespace only from its authored table.
static func create_reward_kit(diag: ValidationResult, include_frontier: bool = false) -> V101W2PlaytestPolicy:
	var rows: Array[StarterRow] = []
	for starter: V101W2TrialRewardContent.Starter in V101W2TrialRewardContent.compile(diag):
		rows.append(StarterRow.create(starter.template, [starter.roll]))
	var policy := create(rows, diag)
	if policy == null:
		return null
	# The rewarded namespace also admits the Tier I wearable drops. Starter
	# grants stay the five weapons; the owner kit is unchanged.
	var admitted: Dictionary = policy._catalog.duplicate()
	for template: V101ItemTemplate in V101W2WearableContent.compile(diag):
		admitted[template.template_id] = template
	if not diag.is_valid() or admitted.size() != rows.size() + V101W2WearableContent.SLOTS.size():
		return null
	if include_frontier:
		var stock := admitted.duplicate()
		for frontier: Array in [V101CinderEquipmentContent.compile(stock, diag),
			V101AbbeyEquipmentContent.compile(stock, diag), V101RustEquipmentContent.compile(stock, diag, 2),
			V101RustEquipmentContent.compile(stock, diag, 3), V101RustEquipmentContent.compile(stock, diag, 4),
			V101RustEquipmentContent.compile(stock, diag, 5)]:
			if frontier.size() != stock.size() + V101ItemTemplate.RANK_I_WEAPON_FAMILIES.size():
				return null
			for template: V101ItemTemplate in frontier:
				if admitted.has(template.template_id):
					return null
				admitted[template.template_id] = template
	policy._catalog = V101ProfileItems.detach_catalog(admitted, diag)
	if not diag.is_valid():
		return null
	policy._uses_reward_namespace = true
	return policy


## Trusted authored input only. Tests may supply an explicit fixture table,
## but there is no embedded test tuning or missing-value fallback here.
static func create(starters: Array[StarterRow], diag: ValidationResult) -> V101W2PlaytestPolicy:
	if not diag.is_valid():
		return null
	if starters.size() != V101ItemTemplate.TRIAL_FAMILIES.size():
		_problem(diag, "starters", "Provide five deliberate schema-2 Bronze starter rows.")
		return null
	var catalog_rows: Dictionary = {}
	var validated: Dictionary[StringName, V101ItemInstance] = {}
	for row: StarterRow in starters:
		if row == null or row.template == null:
			_problem(diag, "starters", "Missing supplied starter template.")
			return null
		var item := row.template
		var family := item.weapon_family_id
		if (not V101ItemTemplate.TRIAL_FAMILIES.has(family) or validated.has(family)
				or item.template_id != V101W2TrialWeaponDefinitions.schema2_template_id(family)
				or item.roll_schema_version != V101ItemTemplate.ROLL_SCHEMA_V2 or item.slot_id != &"weapon"
				or not item.is_eligible(&"base", &"base", 1)):
			_problem(diag, "starters", "Expected one distinct canonical Base-eligible schema-2 weapon per family.")
			return null
		# This instance only validates supplied exact rows. The real owner
		# allocates its own stable ID below, after namespace and freshness checks.
		var starter := V101ItemInstance.create(&"fixture_validation", item, &"bronze", item.roll_schema_version,
			row.main_rolls, [], diag)
		if starter == null or not diag.is_valid():
			return null
		validated[family] = starter
		catalog_rows[item.template_id] = item
	var detached := V101ProfileItems.detach_catalog(catalog_rows, diag)
	if not diag.is_valid():
		return null
	var policy := V101W2PlaytestPolicy.new()
	policy._catalog = detached
	policy._starters = validated
	policy._starters.make_read_only()
	return policy


## Construction is the only route to a usable policy; never silently bind W1
## or any caller-supplied save directory when the exact table is missing.
func catalog(diag: ValidationResult) -> Dictionary:
	if not _ready():
		_problem(diag, "starters", "No approved W2 playtest starter table is bound.")
		return {}
	return V101ProfileItems.detach_catalog(_catalog, diag)


func create_store(diag: ValidationResult) -> ProfileSaveStore:
	if not _ready() or not diag.is_valid():
		_problem(diag, "starters", "No approved W2 playtest starter table is bound.")
		return null
	return ProfileSaveStore.create_v101(_catalog, diag, save_directory(), V101SkillCatalog.save_projection())


func save_directory() -> String:
	return REWARD_SAVE_DIRECTORY if _uses_reward_namespace else SAVE_DIRECTORY


## Called only for STATUS_NEW_PROFILE by bootstrap. Ownership stays detached
## until the whole graph succeeds; no equip choice or prior-save upgrade.
func stage_new_starters(items: V101ProfileItems, character: StringName, diag: ValidationResult) -> V101ProfileItems:
	if (not diag.is_valid() or not _ready() or items == null or items.character_ids() != [character]
			or not items.item_ids().is_empty() or items.next_item_counter() != 1):
		_problem(diag, "starters", "Starter staging requires one brand-new untouched character graph.")
		return null
	return _admit_starters(items, character, diag)


## The one-time trial grant of a newly created roster character (M2.1). Only the row being
## created in the same checkpoint may pass: it owns nothing and no other row changes.
func stage_character_starters(items: V101ProfileItems, character: StringName, diag: ValidationResult) -> V101ProfileItems:
	if (not diag.is_valid() or not _ready() or items == null or not items.character_ids().has(character)
			or not items.inventory(character).is_empty() or not items.equipment(character).is_empty()):
		_problem(diag, "starters", "Starter staging requires a character that owns nothing.")
		return null
	return _admit_starters(items, character, diag)


func _admit_starters(items: V101ProfileItems, character: StringName, diag: ValidationResult) -> V101ProfileItems:
	var staged := items
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var starter: V101ItemInstance = _starters[family]
		staged = staged.stage_admit(character, starter.template_id(), starter.quality_id(),
			starter.main_stats(), starter.affixes(), diag)
		if staged == null or not diag.is_valid():
			return null
	return staged


## Reuse the checked old/straight actions. For a primary-bound melee active,
## translate the existing exact authoring record into the already-reviewed
## ActionDef fields; no timing, balancing or weapons-specific evaluation here.
static func actions_for_family(family: StringName, diag: ValidationResult) -> Array[ActionDef]:
	var normal := V101W2BaseWeaponContent.normal_action(family, diag)
	var spec := V101W2BaseWeaponContent.active_spec(family, diag)
	if normal == null or spec == null or not diag.is_valid():
		return []
	var active: ActionDef
	if spec.source_attribute == &"":
		active = V101W2BaseWeaponContent.active_action(family, diag)
	else:
		if spec.delivery != ActionDef.MELEE or spec.impact_ticks.is_empty():
			_problem(diag, "binding", "Only the checked primary-bound melee authoring is supported by this slice.")
			return []
		active = ActionDef.new()
		active.action_id = spec.action_id
		active.origin_family_id = spec.family
		active.category = ActionDef.WEAPON_ACTIVE
		active.cooldown_group = V101W2TrialWeaponDefinitions.ACTIVE_LANE
		active.delivery_kind = spec.delivery
		active.damage_channel = spec.damage_channel
		active.range_units = spec.range_units
		active.coefficient_bps = spec.basis_points
		active.supplemental_attribute_id = spec.source_attribute
		active.supplemental_coefficient_bps = spec.attribute_basis_points
		active.windup_ticks = spec.impact_ticks[0]
		active.recovery_ticks = spec.end_tick - active.windup_ticks
		active.cooldown_ticks = spec.cooldown_ticks
		if spec.impact_ticks.size() > 1:
			active.impact_offsets = spec.impact_ticks.duplicate()
		active.split_total_pre_defense = spec.split_pre_def_total
		active.stop_on_invalid_original_target = spec.stop_on_invalid_original_target
	if (active == null or active.action_id == normal.action_id or normal.origin_family_id != family
			or active.origin_family_id != family or normal.category != ActionDef.NORMAL
			or active.category != ActionDef.WEAPON_ACTIVE or normal.cooldown_group != V101W2TrialWeaponDefinitions.NORMAL_LANE
			or active.cooldown_group != V101W2TrialWeaponDefinitions.ACTIVE_LANE):
		_problem(diag, "binding", "Family, action identity or cooldown lane mismatch.")
		return []
	diag.merge(active.validate())
	var result: Array[ActionDef] = []
	if diag.is_valid():
		result.assign([normal, active])
	return result


func compile_loadout(family: StringName, level: int, allocation: AttributeAllocation,
		item_rows: Array[TypedStatContribution], class_rules: Array[AttributeScalingRule],
		family_rules: Array[AttributeScalingRule], diag: ValidationResult,
		mastery: W2MasteryCombatStamp = null, class_id: StringName = &"base") -> BoundLoadout:
	if not _ready():
		_problem(diag, "binding", "No approved W2 playtest starter table is bound.")
		return null
	var rank := AttributeAllocation.BASE if class_id == &"base" else AttributeAllocation.RANK_1
	if not V101ItemTemplate.is_weapon_family_eligible(family, class_id, rank):
		_problem(diag, "binding", "Weapon family is ineligible for this profession and rank.")
		return null
	var actions := actions_for_family(family, diag)
	if actions.size() != 2 or not diag.is_valid():
		return null
	var bound := V101W2BaseWeaponContent.resolve_equipped_passive(family, allocation, diag, class_id)
	if bound == null or not diag.is_valid():
		return null
	var primary := bound.primary_snapshot()
	if primary == null or bound.family_id() != family or primary.family_id() != family:
		_problem(diag, "binding", "Equipped passive source did not attest to the committed family.")
		return null
	if mastery != null and not mastery.valid_for(primary, level):
		_problem(diag, "mastery", "The mastery snapshot must match the resolved family and level.")
		return null
	if mastery != null:
		# V101-D99: the bound definition carries the evolved values into every acceptance.
		actions[1] = V101WeaponEvolution.evolved(actions[1], mastery.effective_level())
	var combat := bound.combat_rows()
	var rows: Array[TypedStatContribution] = []
	rows.assign(item_rows)
	rows.append_array(AttributeScalingRule.resolve_effective(primary, &"class_attributes", class_rules, diag))
	rows.append_array(AttributeScalingRule.resolve_effective(
		primary, StringName("weapon_attributes_" + String(family)), family_rules, diag))
	rows.append_array(combat)
	if not diag.is_valid():
		return null
	var stats := StatCalculator.calculate_v101(stat_profile(class_id), level, rows, diag)
	if stats == null or not diag.is_valid():
		return null
	var out := BoundLoadout.new()
	out.family = family
	out.class_id = class_id
	out.actions = actions
	out.rows = rows
	out.primary = primary
	out.final_stats = stats
	out.mastery = mastery.duplicate_stamp() if mastery != null else null
	return out


## The W2 growth profile; a Rank I class adds its own growth from Lv.31 (V101-D48).
static func stat_profile(class_id: StringName) -> ClassStatProfile:
	return V101ClassCatalog.profile(class_id) if V101ClassCatalog.has_class(class_id) \
		else V101W1BattleContent.w2_base_profile()


func _ready() -> bool:
	return _starters.size() == V101ItemTemplate.TRIAL_FAMILIES.size()


static func _problem(diag: ValidationResult, path: String, message: String) -> void:
	diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w2_playtest", path, message)
