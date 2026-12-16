extends RefCounted
## Deliberately synthetic numeric payloads; never used by production content.
const Definitions = preload("res://game/content/definitions/v101_w2_trial_weapon_definitions.gd")


static func normal(family: StringName) -> ActionDef:
	var action := ActionDef.new()
	action.action_id = Definitions.normal_id(family)
	action.origin_family_id = family
	action.cooldown_group = Definitions.NORMAL_LANE
	action.windup_ticks = 6
	action.recovery_ticks = 12
	action.cooldown_ticks = 24
	action.range_units = 30.0
	if family == &"slingshot":
		# Shared selected-target straight fixture only: this doesn't define
		# future free aiming or the actual upcoming Slingshot tuning.
		action.delivery_kind = ActionDef.PROJECTILE
		action.range_units = 90.0
		action.projectile_speed_units_s = 300.0
		action.projectile_hit_radius = 8.0
		action.projectile_expiry_ticks = 25
	return action


static func active(family: StringName) -> ActionDef:
	var action := normal(family)
	action.action_id = Definitions.active_id(family)
	action.category = ActionDef.WEAPON_ACTIVE
	action.cooldown_group = Definitions.ACTIVE_LANE
	action.coefficient_bps = 15000
	action.cooldown_ticks = 60
	return action


static func passive(family: StringName) -> TypedStatContribution:
	return TypedStatContribution.create(Definitions.passive_id(family), StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 5)


static func main_rules() -> Array[ItemRollRule]:
	return [
		ItemRollRule.create(&"bronze", &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 1, 3),
		ItemRollRule.create(&"silver", &"", StatRegistry.PHYSICAL_ATK, StatRegistry.FLAT, 4, 6),
	]


static func affix_rules() -> Array[ItemRollRule]:
	return [
		ItemRollRule.create(&"bronze", &"qa_hp", StatRegistry.MAX_HP, StatRegistry.FLAT, 1, 2),
		ItemRollRule.create(&"silver", &"qa_hp", StatRegistry.MAX_HP, StatRegistry.FLAT, 2, 4),
		ItemRollRule.create(&"silver", &"qa_def", StatRegistry.PHYSICAL_DEF, StatRegistry.FLAT, 1, 3),
	]


static func profile(family: StringName, diagnostics: ValidationResult) -> Definitions.Weapon:
	return Definitions.compile(family, normal(family), active(family), passive(family),
		main_rules(), affix_rules(), diagnostics)
