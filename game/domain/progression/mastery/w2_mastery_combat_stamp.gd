class_name W2MasteryCombatStamp
extends RefCounted
## Detached, trusted PvE loadout input. The application owns the actual
## equipped family and capped level; there is no profile or bank read here.
## No setter. Legacy and unbound typed actors have no stamp at all.

var _family_id: StringName = &""
var _effective_level: int = -1


static func create(family: StringName, effective_level: int) -> W2MasteryCombatStamp:
	var out := W2MasteryCombatStamp.new()
	out._family_id = family
	out._effective_level = effective_level
	return out


func family_id() -> StringName:
	return _family_id


func effective_level() -> int:
	return _effective_level


func duplicate_stamp() -> W2MasteryCombatStamp:
	return create(_family_id, _effective_level)


func equals(other: W2MasteryCombatStamp) -> bool:
	return other != null and _family_id == other._family_id and _effective_level == other._effective_level


func valid_for(primary: EffectivePrimarySnapshot, character_level: int) -> bool:
	return (primary != null and primary.family_id() == _family_id and V101ItemTemplate.supports_weapon_family(_family_id)
		and character_level >= 1 and character_level <= RankRules.MAX_LEVEL
		and _effective_level >= 0
		and _effective_level <= mini(character_level, V101WeaponMasteryRules.MAX_MASTERY_LEVEL))


func qualifies_for(definition: ActionDef) -> bool:
	return (definition != null
		and ((definition.area_shape == null and definition.impact_offsets.is_empty())
			or (definition.mastery_splash_primary and definition.area_zone_duration_ticks == 0))
		and V101WeaponMasteryRules.normal_splash_eligible(
			_family_id, _effective_level, definition.origin_family_id, definition.category, false))
