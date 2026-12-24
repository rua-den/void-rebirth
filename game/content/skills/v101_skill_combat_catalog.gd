class_name V101SkillCombatCatalog
extends RefCounted
## W3-09: combat values of class skills (SKILLS_AND_WEAPONS 5.2 and 5.5, V101-D65, V101-D71,
## V101-D73).
## TEMPORARY BALANCE.
## Data only, keyed by the frozen skill ids of V101SkillCatalog. Structure, resource cost
## and cooldown stay in that catalog and are never repeated here. A skill has a live
## combat definition exactly when it has a row in DEFINITIONS.
##
## Action row: delivery, speed_channel, impacts (authored ticks), end_tick, statuses as
## {id, magnitude_bps, duration_ticks}; an area action adds channel, coefficient_bps (one per
## rank), shape, center_source and max_targets, and optionally follow_caster (V101-D79: later
## impacts move with the caster; false by default). Passive row: stats as [stat id, modifier
## kind] pairs that all take the rank's value in `values`.
## A Haste status may add normal_gain_x100: extra resource per normal hit, the same at every
## rank and never raised by synergy.
## A `magnitude_bps` is one integer for every rank or an Array with one per rank.

const ACTION: StringName = &"action"
const PASSIVE: StringName = &"passive"
## V101-D62: not an ActionDef delivery until the self-cast slice adds it.
const SELF_DELIVERY: StringName = &"self"
## V101-D65: factor on a synergy value while the branch family is equipped.
const SYNERGY_BPS: int = 11500

const DEFINITIONS: Dictionary = {
	&"warrior_war_cry": {
		"type": ACTION, "delivery": SELF_DELIVERY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"impacts": [4], "end_tick": 16,
		"statuses": [{"id": StatusDef.HASTE, "magnitude_bps": [1200, 1400, 1600, 1800, 2000],
			"duration_ticks": 480}],
	},
	&"warrior_iron_skin": {
		"type": PASSIVE,
		"stats": [[StatRegistry.PHYSICAL_DEF, StatRegistry.PERCENT_BPS],
			[StatRegistry.MAGIC_DEF, StatRegistry.PERCENT_BPS]],
		"values": [400, 500, 600, 700, 800],
	},
	&"warrior_whirl": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [7000, 7700, 8400, 9100, 9800],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 90.0},
		"center_source": true, "follow_caster": true, "max_targets": 8,
		"impacts": [10, 20, 30], "end_tick": 42,
		"statuses": [],
	},
	&"warrior_rending_slash": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [16000, 17500, 19000, 20500, 22000],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 70.0, "angle_degrees": 90.0},
		"center_source": true, "max_targets": 6,
		"impacts": [14], "end_tick": 34,
		"statuses": [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 1500, "duration_ticks": 300}],
	},
	&"warrior_rampage": {
		"type": ACTION, "delivery": SELF_DELIVERY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"impacts": [6], "end_tick": 18,
		"statuses": [{"id": StatusDef.HASTE, "magnitude_bps": [2500, 3000, 3500, 4000, 4500],
			"duration_ticks": 360, "normal_gain_x100": 300}],
	},
	&"warrior_earthsplitter": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [18000, 19500, 21000, 22500, 24000],
		"shape": {"kind": ImpactShape.Kind.LINE, "range_units": 160.0, "width": 30.0},
		"center_source": true, "max_targets": 6,
		"impacts": [18], "end_tick": 40,
		"statuses": [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 30}],
	},
	&"warrior_seismic_ring": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [22000, 24000, 26000, 28000, 30000],
		"shape": {"kind": ImpactShape.Kind.RING, "inner_radius": 40.0, "radius": 110.0},
		"center_source": true, "max_targets": 10,
		"impacts": [24], "end_tick": 48,
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 3000, "duration_ticks": 120}],
	},
	&"brawler_rising_dragon": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [11000, 12000, 13000, 14000, 15000],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 40.0, "angle_degrees": 90.0},
		"center_source": true, "follow_caster": true, "max_targets": 1,
		"impacts": [10, 20], "end_tick": 34,
		"statuses": [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 18}],
	},
	&"brawler_hundred_fists": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [2600, 2860, 3120, 3380, 3640],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 35.0, "angle_degrees": 90.0},
		"center_source": true, "follow_caster": true, "max_targets": 1,
		"impacts": [6, 12, 18, 24, 30, 36, 42, 48, 54, 60, 66, 72], "end_tick": 84,
		"statuses": [],
	},
	&"brawler_rend": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [7000, 7666, 8333, 9000, 9666],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 50.0, "angle_degrees": 90.0},
		"center_source": true, "follow_caster": true, "max_targets": 4,
		"impacts": [8, 14, 20], "end_tick": 32,
		"statuses": [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 1500, "duration_ticks": 240}],
	},
	&"brawler_feral_frenzy": {
		"type": ACTION, "delivery": SELF_DELIVERY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"impacts": [6], "end_tick": 18,
		"statuses": [{"id": StatusDef.HASTE, "magnitude_bps": [3000, 3500, 4000, 4500, 5000],
			"duration_ticks": 300, "normal_gain_x100": 400}],
	},
}


## V101-D61: whether the skill has a live combat definition.
static func has_definition(skill_id: StringName) -> bool:
	return DEFINITIONS.has(skill_id)


## A detached copy of the row; empty for a skill without a combat definition.
static func definition(skill_id: StringName) -> Dictionary:
	return (DEFINITIONS[skill_id] as Dictionary).duplicate(true) if DEFINITIONS.has(skill_id) else {}
