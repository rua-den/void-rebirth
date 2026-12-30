class_name V101W2BaseWeaponContent
extends RefCounted
## Owner-locked W2 Base combat authoring. Does not install a catalog, bind
## player controllers or approximate a mechanic the shared host cannot represent.

const CODE_PENDING_ACTION: StringName = &"w2_action_prerequisite_missing"
const CODE_PENDING_PASSIVE: StringName = &"w2_primary_passive_prerequisite_missing"

const _SLING_RANGE: float = 280.0
const _SLING_SPEED: float = 420.0
const _SLING_RADIUS: float = 3.0
const _SLING_TTL: int = 81


## Detached authoring for an active with or without a current runtime binding.
## basis_points applies per impact unless split_pre_def_total is set. In that
## case it and the attribute term are summed before rounding, then split by the
## future shared primitive. Nothing in this record evaluates damage.
class ActiveSpec extends RefCounted:
	var action_id: StringName
	var family: StringName
	var damage_channel: StringName
	var delivery: StringName
	var range_units: float
	var basis_points: int
	var cooldown_ticks: int
	var impact_ticks: Array[int] = []
	var chain_coefficients: Array[int] = []
	var zone_coefficient_bps: int = 0
	var zone_pulses: int = 0
	var end_tick: int
	var source_attribute: StringName = &""
	var attribute_basis_points: int = 0
	var split_pre_def_total: bool = false
	var stop_on_invalid_original_target: bool = false
	var freeze_projectile_heading: bool = false
	var area_shape: ImpactShape
	var max_targets: int = 1
	var lunge_ticks: int = 0
	var statuses: Array[StatusDef] = []


class PrimaryPercent extends RefCounted:
	var attribute_id: StringName
	var basis_points: int

	static func make(id: StringName, bps: int) -> PrimaryPercent:
		var out := PrimaryPercent.new()
		out.attribute_id = id
		out.basis_points = bps
		return out


## Detached result of resolving both sides of one authored equipped group.
## Combat consumers receive copies, never the authored rows or a borrowed
## primary snapshot supplied by a caller.
class BoundEquippedPassive extends RefCounted:
	var _family_id: StringName
	var _source_id: StringName
	var _primary_snapshot: EffectivePrimarySnapshot
	var _combat: Array[TypedStatContribution] = []

	func family_id() -> StringName:
		return _family_id

	func source_id() -> StringName:
		return _source_id

	func primary_snapshot() -> EffectivePrimarySnapshot:
		return _primary_snapshot.duplicate_snapshot() if _primary_snapshot != null else null

	func combat_rows() -> Array[TypedStatContribution]:
		var out: Array[TypedStatContribution] = []
		for row: TypedStatContribution in _combat:
			out.append(row.duplicate_contribution())
		return out


## One unit of equipped provenance, irrespective of its number of effects.
## Primary rows are authoring, not allocated points or generic combat stats.
class EquippedPassive extends RefCounted:
	var _source_id: StringName
	var _combat: Array[TypedStatContribution] = []
	var _primary: Array[PrimaryPercent] = []

	func source_id() -> StringName:
		return _source_id

	func primary_rows() -> Array[PrimaryPercent]:
		var out: Array[PrimaryPercent] = []
		for row: PrimaryPercent in _primary:
			out.append(PrimaryPercent.make(row.attribute_id, row.basis_points))
		return out

	## Do not silently omit a primary multiplier from an equipped group.
	func combat_rows(diag: ValidationResult) -> Array[TypedStatContribution]:
		var out: Array[TypedStatContribution] = []
		if not _primary.is_empty():
			diag.add(CODE_PENDING_PASSIVE, String(_source_id), "passive",
				"Effective primary attribute resolver is not bound.")
			return out
		for row: TypedStatContribution in _combat:
			out.append(row.duplicate_contribution())
		return out


	## Internal bridge for a validated group from the authored compiler. Verify
	## the source before resolving the family tag, even when every value is zero.
	func _bind(family: StringName, allocation: AttributeAllocation,
			diag: ValidationResult, class_id: StringName = &"base") -> BoundEquippedPassive:
		if diag == null or not diag.is_valid():
			return null
		var expected_source := V101W2BaseWeaponContent._expected_passive_source(family)
		if expected_source == &"" or _source_id != expected_source:
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(_source_id), "passive.source_id",
				"Passive group source does not match the equipped family.")
			return null
		var terms: Array[EffectivePrimarySnapshot.PassiveTerm] = []
		for row: PrimaryPercent in _primary:
			terms.append(EffectivePrimarySnapshot.PassiveTerm.create(row.attribute_id, row.basis_points))
		var primary := EffectivePrimarySnapshot.from_allocation(allocation, family, family, terms, diag,
			V101ClassCatalog.primary_core_terms(class_id))
		if primary == null or not diag.is_valid():
			return null
		var out := BoundEquippedPassive.new()
		out._family_id = family
		out._source_id = _source_id
		out._primary_snapshot = primary
		for row: TypedStatContribution in _combat:
			out._combat.append(row.duplicate_contribution())
		return out

static func normal_action(family: StringName, diag: ValidationResult) -> ActionDef:
	if not _known_family(family, diag):
		return null
	var action: ActionDef
	match family:
		&"saber":
			action = _new_action(family, false, 45.0, 9000, 14, 33, 33)
			_set_area(action, ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 45.0, 70.0), 3)
			action.mastery_splash_primary = true
		&"hammer":
			action = _new_action(family, false, 40.0, 16000, 22, 48, 48)
		&"spellbook":
			action = _new_action(family, false, 280.0, 6000, 10, 34, 34)
			_set_guided_flight(action, 300.0, 113)
			action.impact_offsets = [10, 20]
			action.prefer_other_target = true
			action.mastery_splash_primary = true
		&"rod":
			action = _new_action(family, false, 300.0, 9500, 14, 36, 36)
			_set_guided_flight(action, 320.0, 114)
			action.splash_radius = 30.0
			action.splash_limit = 3
			action.splash_coefficient_bps = 4750
		&"curved_sword":
			action = _new_action(family, false, 40.0, 8500, 9, 27, 27)
			_set_area(action, ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 40.0, 90.0), 2)
			action.mastery_splash_primary = true
		&"dual_blades":
			action = _new_action(family, false, 30.0, 3000, 5, 18, 18)
			action.impact_offsets = [5, 10]
			action.stop_on_invalid_original_target = true
			action.mastery_splash_primary = true
		&"bow":
			action = _new_action(family, false, 360.0, 9500, 14, 40, 40)
			_set_straight_flight(action, 520.0, 3.0, 84)
		&"crossbow":
			action = _new_action(family, false, 320.0, 15000, 20, 60, 60)
			_set_straight_flight(action, 600.0, 4.0, 65)
		&"knuckle_dusters":
			action = _new_action(family, false, 28.0, 3600, 6, 22, 22)
			action.impact_offsets = [6, 12]
			action.stop_on_invalid_original_target = true
			action.mastery_splash_primary = true
		&"claws":
			action = _new_action(family, false, 32.0, 3500, 6, 30, 30)
			action.impact_offsets = [6, 12, 18]
			action.stop_on_invalid_original_target = true
			action.mastery_splash_primary = true
		&"sword", &"wand":
			action = _w1_action(family, 0)
		&"slingshot":
			action = _new_action(family, false, _SLING_RANGE, 9500, 12, 36, 36)
			_set_straight_flight(action, _SLING_SPEED, _SLING_RADIUS, _SLING_TTL)
		&"gloves":
			action = _new_action(family, false, 30.0, 11000, 10, 33, 33)
		&"dagger":
			action = _new_action(family, false, 35.0, 8000, 8, 24, 24)
	diag.merge(action.validate())
	return action if diag.is_valid() else null


static func active_spec(family: StringName, diag: ValidationResult) -> ActiveSpec:
	if not _known_family(family, diag):
		return null
	var spec := ActiveSpec.new()
	spec.family = family
	if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family) or V101W1BattleContent.FAMILIES.has(family):
		var action := (_rank_i_active(family) if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family)
			else _w1_action(family, 1))
		spec.action_id = action.action_id
		spec.damage_channel = action.damage_channel
		spec.delivery = action.delivery_kind
		spec.range_units = action.range_units
		spec.basis_points = action.coefficient_bps
		spec.cooldown_ticks = action.cooldown_ticks
		spec.impact_ticks = [action.windup_ticks]
		if not action.impact_offsets.is_empty():
			spec.impact_ticks.assign(action.impact_offsets)
		spec.freeze_projectile_heading = action.freeze_projectile_heading
		spec.chain_coefficients = action.chain_coefficients.duplicate()
		if action.area_zone_pulse_interval_ticks > 0:
			spec.zone_coefficient_bps = action.area_zone_coefficient_bps
			@warning_ignore("integer_division")
			spec.zone_pulses = action.area_zone_duration_ticks / action.area_zone_pulse_interval_ticks
		spec.end_tick = action.windup_ticks + action.recovery_ticks
		spec.area_shape = action.area_shape
		spec.max_targets = maxi(action.projectile_contact_limit, action.area_max_targets)
		spec.lunge_ticks = action.lunge_ticks
		spec.statuses = action.statuses
		return spec
	spec.action_id = V101W2TrialWeaponDefinitions.active_id(family)
	spec.damage_channel = DamageRequest.PHYSICAL
	spec.delivery = ActionDef.MELEE
	match family:
		&"slingshot":
			spec.delivery = ActionDef.PROJECTILE
			spec.range_units = _SLING_RANGE
			spec.basis_points = 11000
			spec.cooldown_ticks = 180
			spec.impact_ticks = [12, 20, 28]
			spec.end_tick = 40
			spec.freeze_projectile_heading = true
		&"gloves":
			spec.range_units = 30.0
			spec.basis_points = 12000
			spec.cooldown_ticks = 240
			spec.impact_ticks = [12]
			spec.end_tick = 34
			spec.source_attribute = AttributeAllocation.STR
			spec.attribute_basis_points = 2000
		&"dagger":
			spec.range_units = 35.0
			spec.basis_points = 16000
			spec.cooldown_ticks = 240
			spec.impact_ticks = [8, 13, 18]
			spec.end_tick = 28
			spec.source_attribute = AttributeAllocation.AGI
			spec.attribute_basis_points = 1000
			spec.split_pre_def_total = true
			spec.stop_on_invalid_original_target = true
	return spec


static func active_action(family: StringName, diag: ValidationResult) -> ActionDef:
	var spec := active_spec(family, diag)
	if spec == null:
		return null
	if spec.source_attribute != &"" or spec.split_pre_def_total or spec.stop_on_invalid_original_target:
		diag.add(CODE_PENDING_ACTION, String(spec.action_id), "active",
			"Shared effective-attribute damage and any required aggregate split/strict target plan must be bound.")
		return null
	var action: ActionDef
	if V101ItemTemplate.RANK_I_WEAPON_FAMILIES.has(family):
		action = _rank_i_active(family)
	elif V101W1BattleContent.FAMILIES.has(family):
		action = _w1_action(family, 1)
	else:
		action = _new_action(family, true, spec.range_units, spec.basis_points,
			spec.impact_ticks[0], spec.end_tick, spec.cooldown_ticks)
		action.impact_offsets = spec.impact_ticks.duplicate()
		action.freeze_projectile_heading = spec.freeze_projectile_heading
		_set_straight_flight(action, _SLING_SPEED, _SLING_RADIUS, _SLING_TTL)
	diag.merge(action.validate())
	return action if diag.is_valid() else null


## Full binding cannot return a valid normal plus a fake/missing active.
static func complete_action_bundle(family: StringName, diag: ValidationResult) -> Array[ActionDef]:
	var normal := normal_action(family, diag)
	if normal == null:
		return []
	var active := active_action(family, diag)
	if active == null:
		return []
	return [normal, active]


## Rebound with the normal lane. An in-flight projectile keeps its accepted copy.
static func contact_passive(family: StringName) -> ConditionalSkillEffect:
	var effect := ConditionalSkillEffect.new()
	match family:
		&"saber":
			effect.kind = ConditionalSkillEffect.Kind.FULL_HP_PHYSICAL_ATTACK
			effect.value_bps = 1000
		&"claws":
			effect.kind = ConditionalSkillEffect.Kind.LIFE_STEAL
			effect.value_bps = 200
		&"crossbow":
			effect.kind = ConditionalSkillEffect.Kind.TARGET_LARGE_OR_BOSS
			effect.value_bps = 1000
		&"dual_blades":
			effect.kind = ConditionalSkillEffect.Kind.TARGET_REAR
			effect.value_bps = 500
		_:
			return null
	effect.source_id = V101W2TrialWeaponDefinitions.passive_id(family)
	return effect


static func timed_regen_bps(family: StringName) -> int:
	return 1000 if family == &"spellbook" else 0


static func equipped_passive(family: StringName, diag: ValidationResult) -> EquippedPassive:
	if not _known_family(family, diag):
		return null
	var source := V101W2TrialWeaponDefinitions.passive_id(family)
	var combat: Array[TypedStatContribution] = []
	var primary: Array[PrimaryPercent] = []
	match family:
		&"hammer":
			combat = [TypedStatContribution.create(source, StatRegistry.PHYSICAL_DEF, StatRegistry.PERCENT_BPS, 800)]
		&"saber", &"claws", &"crossbow", &"dual_blades", &"spellbook":
			# These supported families can resolve a primary snapshot without a static contribution.
			var out := EquippedPassive.new()
			out._source_id = source
			return out
		&"sword", &"wand":
			combat.assign(V101W1BattleContent.family_passives()[family])
			source = combat[0].source_id
		&"bow":
			combat = [
				TypedStatContribution.create(source, StatRegistry.PROJECTILE_SPEED, StatRegistry.FLAT, 500),
				TypedStatContribution.create(source, StatRegistry.PHYSICAL_ATK, StatRegistry.PERCENT_BPS, 300),
			]
		&"slingshot", &"knuckle_dusters":
			combat = [TypedStatContribution.create(source, StatRegistry.ATTACK_SPEED, StatRegistry.FLAT, 500)]
		&"gloves":
			primary = [PrimaryPercent.make(AttributeAllocation.VIT, 500), PrimaryPercent.make(AttributeAllocation.STR, 300)]
		&"rod":
			combat = [TypedStatContribution.create(source, StatRegistry.CAST_SPEED, StatRegistry.FLAT, 500)]
		&"curved_sword":
			# Movement uses flat units only. Convert from base speed once, as for EliteAffixes.
			var speed := V101W1BattleContent.base_profile().base.move_speed
			combat = [TypedStatContribution.create(source, StatRegistry.MOVE_SPEED,
				StatRegistry.FLAT, roundi(speed * 300 / StatRegistry.BPS))]
			primary = [PrimaryPercent.make(AttributeAllocation.AGI, 500)]
		&"dagger":
			primary = [PrimaryPercent.make(AttributeAllocation.AGI, 500)]
	return compile_passive_group(source, combat, primary, diag)


## Select the active authored family internally, then resolve one trusted
## allocation against that same group's primary and direct combat effects.
static func resolve_equipped_passive(family: StringName, allocation: AttributeAllocation,
		diag: ValidationResult, class_id: StringName = &"base") -> BoundEquippedPassive:
	if diag == null:
		return null
	var group := equipped_passive(family, diag)
	return group._bind(family, allocation, diag, class_id) if group != null else null


static func _expected_passive_source(family: StringName) -> StringName:
	match family:
		&"sword":
			return &"w1_sword_passive"
		&"wand":
			return &"w1_wand_passive"
		_:
			return V101W2TrialWeaponDefinitions.passive_id(family)

## Bounded additive compiler of one equipped passive group. Combat outputs
## remain ordinary shared contribution rows; primary inputs remain separate.
static func compile_passive_group(source: StringName, combat: Array[TypedStatContribution],
		primary: Array[PrimaryPercent], diag: ValidationResult) -> EquippedPassive:
	var count := combat.size() + primary.size()
	if (not V101ItemTemplate.valid_id(source) or count == 0
			or count > StatCalculator.MAX_V101_CONTRIBUTIONS):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, String(source), "passive", "Expected one bounded authored passive.")
		return null
	var seen_combat: Dictionary = {}
	for row: TypedStatContribution in combat:
		if row == null or row.source_id != source:
			diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(source), "passive", "Passive rows must share one source.")
			return null
		var key := [row.stat_id, row.modifier_kind]
		if seen_combat.has(key):
			diag.add(ValidationResult.CODE_DUPLICATE_ID, String(source), "passive", "Repeated combat contribution.")
			return null
		seen_combat[key] = true
		diag.merge(row.validate("passive"))
	var seen_primary: Dictionary = {}
	for row: PrimaryPercent in primary:
		if (row == null or not AttributeAllocation.IDS.has(row.attribute_id)
				or row.basis_points <= 0 or row.basis_points > StatRegistry.MAX_PERCENT_BPS):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, String(source), "passive", "Invalid bounded primary bonus.")
			return null
		if seen_primary.has(row.attribute_id):
			diag.add(ValidationResult.CODE_DUPLICATE_ID, String(source), "passive", "Repeated primary contribution.")
			return null
		seen_primary[row.attribute_id] = true
	if not diag.is_valid():
		return null
	var out := EquippedPassive.new()
	out._source_id = source
	for row: TypedStatContribution in combat:
		out._combat.append(row.duplicate_contribution())
	for row: PrimaryPercent in primary:
		out._primary.append(PrimaryPercent.make(row.attribute_id, row.basis_points))
	return out


static func _known_family(family: StringName, diag: ValidationResult) -> bool:
	if not V101ItemTemplate.supports_weapon_family(family):
		diag.add(ValidationResult.CODE_UNKNOWN_KIND, String(family), "weapon_family", "Expected a supported weapon family.")
		return false
	return diag.is_valid()


static func _w1_action(family: StringName, index: int) -> ActionDef:
	return V101W1BattleContent.player_spawn(&"char_1", family, 1, Vector2.ZERO, []).action_definitions[index]


static func _new_action(family: StringName, active: bool, range_units: float,
		bps: int, windup: int, end_tick: int, cooldown: int) -> ActionDef:
	var action := ActionDef.new()
	action.action_id = V101W2TrialWeaponDefinitions.active_id(family) if active else (
		V101W2TrialWeaponDefinitions.normal_id(family))
	action.origin_family_id = family
	if V101ItemTemplate.FAMILY_CLASSES[family] == &"wizard":
		action.damage_channel = DamageRequest.MAGIC
		action.speed_channel = StatRegistry.CAST_SPEED
	action.cooldown_group = V101W2TrialWeaponDefinitions.ACTIVE_LANE if active else (
		V101W2TrialWeaponDefinitions.NORMAL_LANE)
	action.category = ActionDef.WEAPON_ACTIVE if active else ActionDef.NORMAL
	action.coefficient_bps = bps
	action.range_units = range_units
	action.windup_ticks = windup
	action.recovery_ticks = end_tick - windup
	action.cooldown_ticks = cooldown
	return action


static func _set_guided_flight(action: ActionDef, speed: float, expiry: int) -> void:
	action.delivery_kind = ActionDef.PROJECTILE
	action.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	action.projectile_speed_units_s = speed
	action.projectile_hit_radius = 8.0
	action.projectile_expiry_ticks = expiry


static func _set_straight_flight(action: ActionDef, speed: float, radius: float, ttl: int) -> void:
	action.delivery_kind = ActionDef.PROJECTILE
	action.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	action.projectile_travel_limit_units = action.range_units
	action.projectile_speed_units_s = speed
	action.projectile_hit_radius = radius
	action.projectile_expiry_ticks = ttl


static func _rank_i_active(family: StringName) -> ActionDef:
	var action: ActionDef
	match family:
		&"saber":
			action = _new_action(family, true, 60.0, 15000, 14, 36, 240)
			_set_area(action, ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, 60.0, 120.0), 5)
		&"hammer":
			action = _new_action(family, true, 70.0, 17000, 20, 44, 300)
			_set_area(action, ImpactShape.circle(Vector2.ZERO, 70.0), 6)
			action.statuses = [StatusDef.create(StatusDef.STUN, 0, 18)]
		&"spellbook":
			action = _new_action(family, true, 280.0, 0, 18, 36, 480)
			_set_area(action, ImpactShape.circle(Vector2.ZERO, 60.0), 6)
			action.area_center_source = false
			action.area_zone_duration_ticks = 240
			action.area_zone_pulse_interval_ticks = 30
			action.area_zone_coefficient_bps = 3500
			action.area_zone_ends_with_source = true
		&"rod":
			action = _new_action(family, true, 260.0, 14000, 16, 36, 270)
			action.delivery_kind = ActionDef.INSTANT
			action.impact_offsets = [16, 20, 24, 28]
			action.chain_radius = 90.0
			action.chain_coefficients = [11200, 8960, 7168]
		&"curved_sword":
			action = _new_action(family, true, 100.0, 15000, 12, 30, 270)
			_set_area(action, ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 100.0, 30.0), 5)
			action.traverse_line = true
		&"dual_blades":
			action = _new_action(family, true, 30.0, 4000, 6, 36, 270)
			action.impact_offsets = [6, 10, 14, 18, 22, 26]
			action.stop_on_invalid_original_target = true
		&"bow":
			action = _new_action(family, true, 360.0, 20000, 24, 48, 300)
			_set_straight_flight(action, 520.0, 3.0, 84)
			action.projectile_contact_limit = 3
		&"crossbow":
			action = _new_action(family, true, 320.0, 9000, 12, 40, 240)
			action.impact_offsets = [12, 18, 24]
			action.freeze_projectile_heading = true
			_set_straight_flight(action, 600.0, 4.0, 65)
		&"knuckle_dusters":
			action = _new_action(family, true, 90.0, 16000, 12, 32, 240)
			_set_area(action, ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, 90.0, 24.0), 5)
		&"claws":
			action = _new_action(family, true, 120.0, 20000, 14, 34, 300)
			action.lunge_ticks = 10
			action.lunge_contact_units = 32.0
	return action


static func _set_area(action: ActionDef, shape: ImpactShape, max_targets: int) -> void:
	action.delivery_kind = ActionDef.INSTANT
	action.area_shape = shape
	action.area_center_source = true
	action.area_max_targets = max_targets
	action.area_locks_movement = true
