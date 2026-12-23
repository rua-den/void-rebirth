class_name EliteAffixes
extends RefCounted
## P1-WP08 (EXT-52): elite numbers and affix data. Every affix is a set of shared stat
## contributions and action data; there is no per-affix combat code.

const HASTED: StringName = &"hasted"
const ARMORED: StringName = &"armored"
const VAMPIRIC: StringName = &"vampiric"
const VOLATILE: StringName = &"volatile"

## Affixes the uniform draw picks from, in draw order.
const AFFIX_IDS: Array[StringName] = [HASTED, ARMORED]
## Specified, but not in the draw: each needs a shared primitive that does not exist yet
## (vampiric: heal on damage dealt; volatile: telegraphed impact from a dead source).
const PENDING_PRIMITIVE_IDS: Array[StringName] = [VAMPIRIC, VOLATILE]

const CHANCE_BPS: int = 100
const MAX_ALIVE: int = 2
const HP_BONUS_BPS: int = 20000  # x3 HP
const ATK_BONUS_BPS: int = 3000  # x1.3 ATK
const XP_MULT: int = 3
const GOLD_MULT: int = 3
const HASTED_MOVE_BONUS_BPS: int = 4000
const HASTED_INTERVAL_BPS: int = 7000
const ARMORED_BASE_DEF: int = 8

const _NAMES: Dictionary = {HASTED: "Hasted", ARMORED: "Armored",
	VAMPIRIC: "Vampiric", VOLATILE: "Volatile"}


static func display_name(affix_id: StringName) -> String:
	return _NAMES.get(affix_id, "")


## Rows kept for the actor's whole life, on top of area and wave scaling.
## `area_def_add` is the area's DEF add; `move_speed` the unmodified row speed.
static func contributions(affix_id: StringName, area_def_add: int,
		move_speed: float) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	var source := StringName("elite_%s" % affix_id)
	# One percent row holds at most +100%.
	@warning_ignore("integer_division")
	for part: int in HP_BONUS_BPS / StatRegistry.MAX_PERCENT_BPS:
		rows.append(TypedStatContribution.create(&"elite", StatRegistry.MAX_HP,
			StatRegistry.PERCENT_BPS, StatRegistry.MAX_PERCENT_BPS))
	for stat_id: StringName in [StatRegistry.PHYSICAL_ATK, StatRegistry.MAGIC_ATK]:
		rows.append(TypedStatContribution.create(&"elite", stat_id,
			StatRegistry.PERCENT_BPS, ATK_BONUS_BPS))
	if affix_id == HASTED:
		rows.append(TypedStatContribution.create(source, StatRegistry.MOVE_SPEED,
			StatRegistry.FLAT, roundi(move_speed * HASTED_MOVE_BONUS_BPS / StatRegistry.BPS)))
	elif affix_id == ARMORED:
		for stat_id: StringName in [StatRegistry.PHYSICAL_DEF, StatRegistry.MAGIC_DEF]:
			rows.append(TypedStatContribution.create(source, stat_id,
				StatRegistry.FLAT, ARMORED_BASE_DEF + area_def_add))
	return rows


## Attack interval in ticks, rounded down.
static func interval_ticks(affix_id: StringName, base_ticks: int) -> int:
	if affix_id != HASTED:
		return base_ticks
	@warning_ignore("integer_division")
	return maxi(1, base_ticks * HASTED_INTERVAL_BPS / StatRegistry.BPS)
