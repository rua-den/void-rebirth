class_name StatBlock
extends RefCounted
## Detached stat value. V1 attack/defense remain compatibility names for physical_atk/def.
## V1.0.1 adds distinct magic and speed channels; no duplicated physical storage.
## Zero speed fields on legacy blocks mean unset, not a valid V1.0.1 base profile.

var max_hp: int = 0
var attack: int = 0
var defense: int = 0

var physical_atk: int:
	get:
		return attack
	set(value):
		attack = value
var physical_def: int:
	get:
		return defense
	set(value):
		defense = value
var magic_atk: int = 0
var magic_def: int = 0
var attack_speed: int = 0
var cast_speed: int = 0
var cooldown_reduction: int = 0
var projectile_speed: int = 0
var move_speed: float = 0.0


static func create(p_max_hp: int, p_attack: int, p_defense: int) -> StatBlock:
	var block := StatBlock.new()
	block.max_hp = p_max_hp
	block.attack = p_attack
	block.defense = p_defense
	return block


func duplicate_block() -> StatBlock:
	var copy := StatBlock.create(max_hp, attack, defense)
	copy.magic_atk = magic_atk
	copy.magic_def = magic_def
	copy.attack_speed = attack_speed
	copy.cast_speed = cast_speed
	copy.cooldown_reduction = cooldown_reduction
	copy.projectile_speed = projectile_speed
	copy.move_speed = move_speed
	return copy


func equals(other: StatBlock) -> bool:
	return (
		other != null
		and max_hp == other.max_hp
		and attack == other.attack
		and defense == other.defense
		and magic_atk == other.magic_atk
		and magic_def == other.magic_def
		and attack_speed == other.attack_speed
		and cast_speed == other.cast_speed
		and cooldown_reduction == other.cooldown_reduction
		and projectile_speed == other.projectile_speed
		and move_speed == other.move_speed
	)


## Reports every negative field; used for base, growth and contribution inputs.
func validate_nonnegative(source_id: String, field_prefix: String) -> ValidationResult:
	var result := ValidationResult.new()
	if max_hp < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source_id, field_prefix + ".max_hp", "Must be nonnegative.")
	if attack < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source_id, field_prefix + ".attack", "Must be nonnegative.")
	if defense < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source_id, field_prefix + ".defense", "Must be nonnegative.")
	return result

## Explicit mapping for registry-validated integer IDs; movement is a separate float.
func get_integer(stat_id: StringName) -> int:
	match stat_id:
		StatRegistry.MAX_HP: return max_hp
		StatRegistry.PHYSICAL_ATK: return physical_atk
		StatRegistry.MAGIC_ATK: return magic_atk
		StatRegistry.PHYSICAL_DEF: return physical_def
		StatRegistry.MAGIC_DEF: return magic_def
		StatRegistry.ATTACK_SPEED: return attack_speed
		StatRegistry.CAST_SPEED: return cast_speed
		StatRegistry.COOLDOWN_REDUCTION: return cooldown_reduction
		StatRegistry.PROJECTILE_SPEED: return projectile_speed
	assert(false, "Expected a registered integer stat")
	return 0


func set_integer(stat_id: StringName, value: int) -> void:
	match stat_id:
		StatRegistry.MAX_HP: max_hp = value
		StatRegistry.PHYSICAL_ATK: physical_atk = value
		StatRegistry.MAGIC_ATK: magic_atk = value
		StatRegistry.PHYSICAL_DEF: physical_def = value
		StatRegistry.MAGIC_DEF: magic_def = value
		StatRegistry.ATTACK_SPEED: attack_speed = value
		StatRegistry.CAST_SPEED: cast_speed = value
		StatRegistry.COOLDOWN_REDUCTION: cooldown_reduction = value
		StatRegistry.PROJECTILE_SPEED: projectile_speed = value
		_: assert(false, "Expected a registered integer stat")
