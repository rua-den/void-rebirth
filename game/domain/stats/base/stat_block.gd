class_name StatBlock
extends RefCounted
## Three int stats (D11-e): max HP, attack, defense. Used for base values, per-level growth,
## flat and percent contributions, and calculated final stats. A plain value; no rules here.

var max_hp: int = 0
var attack: int = 0
var defense: int = 0


static func create(p_max_hp: int, p_attack: int, p_defense: int) -> StatBlock:
	var block := StatBlock.new()
	block.max_hp = p_max_hp
	block.attack = p_attack
	block.defense = p_defense
	return block


func duplicate_block() -> StatBlock:
	return StatBlock.create(max_hp, attack, defense)


func equals(other: StatBlock) -> bool:
	return (
		other != null
		and max_hp == other.max_hp
		and attack == other.attack
		and defense == other.defense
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
