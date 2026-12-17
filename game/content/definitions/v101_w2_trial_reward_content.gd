class_name V101W2TrialRewardContent
extends RefCounted
## Owner-approved W2 trial authoring. No launcher, persistence, rewards,
## progression curve or production defaults are enabled by these definitions.
## Bind the same catalog to starter admission, item decoding and drop validation.

const _QUALITIES: Array[StringName] = [&"bronze", &"silver", &"gold"]
const _ATTACK_FLOORS: Array[int] = [20, 23, 26]
const _ATTACK_CEILINGS: Array[int] = [22, 25, 28]


class Starter extends RefCounted:
	var template: V101ItemTemplate
	var roll: ItemRolledValue


## Includes the existing approved +20 Bronze starter values. Expanding the
## catalog never changes the main roll, affixes, or ID of an existing starter.
static func compile(diag: ValidationResult) -> Array[Starter]:
	var rows: Array[Starter] = []
	if diag == null or not diag.is_valid():
		return rows
	for seed: V101W2OwnerPlaytestStarters.Starter in V101W2OwnerPlaytestStarters.compile(diag):
		var main: Array[ItemRollRule] = []
		var affixes: Array[ItemRollRule] = []
		for index: int in _QUALITIES.size():
			var quality: StringName = _QUALITIES[index]
			main.append(ItemRollRule.create(quality, &"", seed.roll.stat_id, StatRegistry.FLAT,
				_ATTACK_FLOORS[index], _ATTACK_CEILINGS[index]))
			if quality != &"bronze":
				affixes.append(ItemRollRule.create(quality, &"guard", StatRegistry.PHYSICAL_DEF,
					StatRegistry.FLAT, 1, 2))
				affixes.append(ItemRollRule.create(quality, &"ward", StatRegistry.MAGIC_DEF,
					StatRegistry.FLAT, 1, 2))
				affixes.append(ItemRollRule.create(quality, &"stamina", StatRegistry.MAX_HP,
					StatRegistry.FLAT, 2, 4))
		var family: StringName = seed.template.weapon_family_id
		var template := V101W2TrialWeaponDefinitions.compile_schema2_item(
			family, _QUALITIES.duplicate(), main, affixes, diag)
		if template == null or not diag.is_valid():
			return []
		if template.template_id != seed.template.template_id or not main[0].matches(&"bronze", seed.roll):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, String(family), "trial_reward_starter",
				"The trial catalog must retain the existing canonical +20 Bronze starter roll.")
			return []
		var row := Starter.new()
		row.template = template
		row.roll = seed.roll
		rows.append(row)
	return rows


static func family_weights() -> Array[V101W2EquipmentRewards.FamilyWeight]:
	var rows: Array[V101W2EquipmentRewards.FamilyWeight] = []
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		rows.append(V101W2EquipmentRewards.FamilyWeight.create(family, 1))
	return rows
