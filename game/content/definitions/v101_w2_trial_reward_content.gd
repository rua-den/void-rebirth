class_name V101W2TrialRewardContent
extends RefCounted
## Owner-approved W2 trial authoring. No launcher, persistence, rewards,
## progression curve or production defaults are enabled by these definitions.
## Bind the same catalog to starter admission, item decoding and drop validation.

const _QUALITIES: Array[StringName] = [&"bronze", &"silver", &"gold"]
const _ATTACK_FLOORS: Array[int] = [V101W2TrialWeaponDefinitions.SCHEMA2_STARTER_ATTACK, 23, 26]
const _ATTACK_CEILINGS: Array[int] = [22, 25, 28]


class Starter extends RefCounted:
	var template: V101ItemTemplate
	var roll: ItemRolledValue


## Author the reward catalog from canonical schema-2 starter rolls, not from
## the mechanics-only playtest catalog.
static func compile(diag: ValidationResult) -> Array[Starter]:
	var rows: Array[Starter] = []
	if diag == null or not diag.is_valid():
		return rows
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		var roll := V101W2TrialWeaponDefinitions.schema2_starter_roll(family)
		if roll == null:
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, String(family), "trial_reward_starter",
				"An explicit canonical starter roll is required for each Base trial family.")
			return []
		var main: Array[ItemRollRule] = []
		var affixes: Array[ItemRollRule] = []
		for index: int in _QUALITIES.size():
			var quality: StringName = _QUALITIES[index]
			main.append(ItemRollRule.create(quality, &"", roll.stat_id, roll.kind,
				_ATTACK_FLOORS[index], _ATTACK_CEILINGS[index]))
			if quality != &"bronze":
				affixes.append(ItemRollRule.create(quality, &"guard", StatRegistry.PHYSICAL_DEF,
					StatRegistry.FLAT, 1, 2))
				affixes.append(ItemRollRule.create(quality, &"ward", StatRegistry.MAGIC_DEF,
					StatRegistry.FLAT, 1, 2))
				affixes.append(ItemRollRule.create(quality, &"stamina", StatRegistry.MAX_HP,
					StatRegistry.FLAT, 2, 4))
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(
			family, _QUALITIES.duplicate(), main, affixes, diag)
		if template == null or not diag.is_valid():
			return []
		if not main[0].matches(&"bronze", roll):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, String(family), "trial_reward_starter",
				"The trial catalog must retain the existing canonical +20 Bronze starter roll.")
			return []
		var row := Starter.new()
		row.template = template
		row.roll = roll
		rows.append(row)
	return rows


static func family_weights() -> Array[V101W2EquipmentRewards.FamilyWeight]:
	var rows: Array[V101W2EquipmentRewards.FamilyWeight] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		rows.append(V101W2EquipmentRewards.FamilyWeight.create(family, 1))
	return rows
