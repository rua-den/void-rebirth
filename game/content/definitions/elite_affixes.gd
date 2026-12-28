class_name EliteAffixes
extends RefCounted
## P1-WP08 (EXT-52): elite numbers and affix data. Every affix is a set of shared stat
## contributions and action data; there is no per-affix combat code.

const HASTED: StringName = &"hasted"
const ARMORED: StringName = &"armored"
const VAMPIRIC: StringName = &"vampiric"
const VOLATILE: StringName = &"volatile"
const RUST_SKIRMISHER: StringName = &"rust_skirmisher"
const FORGE_BREAKER: StringName = &"forge_breaker"

## Affixes the uniform draw picks from, in draw order.
const AFFIX_IDS: Array[StringName] = [HASTED, ARMORED, VAMPIRIC, VOLATILE]
## Mobile Rust enemies replace two slots. Keeping four slots preserves seeded RNG
## use, including when an otherwise successful promotion is suppressed by the cap.
const RUST_MOBILE_AFFIX_IDS: Array[StringName] = [RUST_SKIRMISHER, FORGE_BREAKER, VAMPIRIC, VOLATILE]

## Explicit: an archetype added later (Totems, Splitter children) is not promoted until listed.
const ELIGIBLE_ARCHETYPES: Array[StringName] = [&"grunt", &"swarmer", &"brute", &"spitter",
	&"shieldbearer", &"splitter", &"cinder_bomber", &"ash_caller", &"bell_ringer", &"undertow",
	&"charger", &"riveter", &"vent_keeper", &"turret", &"caster", &"phaser"]

const CHANCE_BPS: int = 100
const MAX_ALIVE: int = 2
const HP_BONUS_BPS: int = 20000  # x3 HP
const ATK_BONUS_BPS: int = 3000  # x1.3 ATK
const XP_MULT: int = 3
const GOLD_MULT: int = 3
const HASTED_MOVE_BONUS_BPS: int = 4000
const HASTED_INTERVAL_BPS: int = 7000
const ARMORED_BASE_DEF: int = 8
const VAMPIRIC_LIFESTEAL_BPS: int = 3000
const VOLATILE_WARNING_TICKS: int = 45
const VOLATILE_RADIUS: float = 60.0
const VOLATILE_COEFFICIENT_BPS: int = 15000

const RUST_SKIRMISHER_MOVE_BPS: int = 3500
const RUST_SKIRMISHER_DEF_FLAT: int = -10
const FORGE_BREAKER_MOVE_BPS: int = -2500
const FORGE_BREAKER_ATTACK_BPS: int = 2000
const FORGE_BREAKER_INTERVAL_BPS: int = 12000

const _NAMES: Dictionary = {HASTED: "Hasted", ARMORED: "Armored",
	VAMPIRIC: "Vampiric", VOLATILE: "Volatile", RUST_SKIRMISHER: "Rust Skirmisher",
	FORGE_BREAKER: "Forge Breaker"}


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
	var movement: int = {HASTED: HASTED_MOVE_BONUS_BPS,
		RUST_SKIRMISHER: RUST_SKIRMISHER_MOVE_BPS, FORGE_BREAKER: FORGE_BREAKER_MOVE_BPS}.get(affix_id, 0)
	if movement != 0:
		rows.append(TypedStatContribution.create(source, StatRegistry.MOVE_SPEED,
			StatRegistry.FLAT, roundi(move_speed * movement / StatRegistry.BPS)))
	var defense: int = {ARMORED: ARMORED_BASE_DEF + area_def_add,
		RUST_SKIRMISHER: RUST_SKIRMISHER_DEF_FLAT}.get(affix_id, 0)
	if defense != 0:
		for stat_id: StringName in [StatRegistry.PHYSICAL_DEF, StatRegistry.MAGIC_DEF]:
			rows.append(TypedStatContribution.create(source, stat_id, StatRegistry.FLAT, defense))
	if affix_id == FORGE_BREAKER:
		for stat_id: StringName in [StatRegistry.PHYSICAL_ATK, StatRegistry.MAGIC_ATK]:
			rows.append(TypedStatContribution.create(source, stat_id, StatRegistry.PERCENT_BPS, FORGE_BREAKER_ATTACK_BPS))
	return rows


static func lifesteal_bps(affix_id: StringName) -> int:
	return VAMPIRIC_LIFESTEAL_BPS if affix_id == VAMPIRIC else 0


## The area action left behind on death, on the channel of the elite's `normal` attack.
static func death_action(affix_id: StringName, normal: ActionDef) -> ActionDef:
	if affix_id != VOLATILE or normal == null:
		return null
	var action := ActionDef.new()
	action.action_id = &"elite_volatile"
	action.cooldown_group = action.action_id
	action.origin_family_id = normal.origin_family_id
	action.delivery_kind = ActionDef.INSTANT
	action.damage_channel = normal.damage_channel
	action.coefficient_bps = VOLATILE_COEFFICIENT_BPS
	action.windup_ticks = VOLATILE_WARNING_TICKS
	action.area_shape = ImpactShape.circle(Vector2.ZERO, VOLATILE_RADIUS)
	action.area_center_source = true
	action.area_max_targets = 1
	return action


## Attack interval in ticks, rounded down.
static func interval_ticks(affix_id: StringName, base_ticks: int) -> int:
	var interval_bps: int = {HASTED: HASTED_INTERVAL_BPS,
		FORGE_BREAKER: FORGE_BREAKER_INTERVAL_BPS}.get(affix_id, StatRegistry.BPS)
	@warning_ignore("integer_division")
	return maxi(1, base_ticks * interval_bps / StatRegistry.BPS)
