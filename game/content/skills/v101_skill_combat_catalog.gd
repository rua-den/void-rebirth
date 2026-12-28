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
## impacts move with the caster; false by default). A passive takes its rank magnitude from
## `values` and supplies either `stats` ([stat id, modifier kind] pairs) or a typed `condition`.
## A Haste status may add normal_gain_x100: extra resource per normal hit, the same at every
## rank and never raised by synergy.
## A `magnitude_bps` is one integer for every rank or an Array with one per rank.

const ACTION: StringName = &"action"
const PASSIVE: StringName = &"passive"
## V101-D62: not an ActionDef delivery until the self-cast slice adds it.
const SELF_DELIVERY: StringName = &"self"
## V101-D65: factor on a synergy value while the branch family is equipped.
const SYNERGY_BPS: int = 11500

## Active skill ID -> one live capstone and its changes to that active.
const UPGRADES: Dictionary = {
	&"warrior_rampage": {"id": &"warrior_endless_rampage", "haste_effect": StatusDef.ENDLESS},
	&"brawler_feral_frenzy": {"id": &"brawler_apex_frenzy", "haste_effect": StatusDef.APEX},
	&"assassin_mark_for_death": {"id": &"assassin_death_mark", "refund_group": &"assassin_shadowstep"},
	&"assassin_blade_dance": {"id": &"assassin_endless_dance", "additional_impacts": [46, 58], "end_tick": 70},
	&"archer_heavy_bolt": {"id": &"archer_explosive_bolt", "splash_radius": 60.0, "splash_limit": 5, "splash_bps": 5000},
	&"warrior_earthsplitter": {"id": &"warrior_fault_line", "after_zone": {
		"duration": 180, "interval": 30, "coefficient_bps": [2000, 2000, 2000, 2000, 2000],
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 4000, "duration_ticks": 45}]}},
	&"brawler_meteor_fist": {"id": &"brawler_iron_avalanche", "additional_impacts": [42],
		"echo_bps": 6000, "end_tick": 54},
	&"archer_trap": {"id": &"archer_barbed_trap", "pulse_statuses": [
		{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 1500, "duration_ticks": 120}]},
	&"wizard_glyph_of_binding": {"id": &"wizard_grand_grimoire", "radius": 100.0,
		"first_pulse_statuses": [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 18}]},
	&"wizard_arcane_barrage": {"id": &"wizard_overcharge",
		"additional_impacts": [40, 46, 52], "end_tick": 64},
	&"warrior_whirl": {"id": &"warrior_maelstrom", "additional_impacts": [40, 50],
		"radius": 110.0, "end_tick": 62},
	&"archer_rain_of_arrows": {"id": &"archer_storm_of_arrows",
		"additional_impacts": [136, 160, 184], "end_tick": 196},
	&"wizard_fireball": {"id": &"wizard_meteor", "radius": 100.0,
		"coefficient_multiplier_bps": 15000},
	&"brawler_hundred_fists": {"id": &"brawler_thousand_fists",
		"additional_impacts": [78, 84, 90, 96, 102, 108], "end_tick": 120, "final_stun_ticks": 18},
	&"assassin_death_lotus": {"id": &"assassin_lotus_bloom", "additional_impacts": [50, 60],
		"radius": 110.0, "end_tick": 72},
}

const DEFINITIONS: Dictionary = {
	&"warrior_tremor": {
		"type": PASSIVE, "values": [6, 6, 5, 5, 4], "stun_ticks": [15, 18, 15, 18, 18],
	},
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
	&"warrior_bloodlust": {
		"type": PASSIVE,
		"values": [100, 125, 150, 175, 200],
		"condition": {"kind": ConditionalSkillEffect.Kind.MISSING_HP_ATTACK_SPEED,
			"threshold_bps": 1000},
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
	&"brawler_momentum": {
		"type": PASSIVE, "values": [150, 200, 250, 300, 350],
		"condition": {"kind": ConditionalSkillEffect.Kind.NORMAL_CHAIN_SPEED},
	},
	&"brawler_second_wind": {
		"type": PASSIVE, "values": [1500, 1800, 2100, 2400, 2800],
		"condition": {"kind": ConditionalSkillEffect.Kind.LOW_HP_RECOVERY, "threshold_bps": 3500},
	},
	&"brawler_iron_rush": {
		"type": ACTION, "delivery": ActionDef.MELEE, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL, "coefficient_bps": [18000, 19600, 21200, 22800, 24400],
		"cast_range": 100.0, "lunge_ticks": 10, "contact_range": 28.0,
		"impacts": [14], "end_tick": 32,
		"statuses": [{"id": StatusDef.STUN, "magnitude_bps": 0, "duration_ticks": 18}],
	},
	&"brawler_meteor_fist": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL, "coefficient_bps": [30000, 32500, 35000, 37500, 40000],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 80.0},
		"center_source": false, "cast_range": 60.0, "max_targets": 8,
		"impacts": [22], "end_tick": 46,
		"statuses": [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 2000, "duration_ticks": 240}],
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
	&"brawler_predator": {
		"type": PASSIVE,
		"values": [500, 600, 700, 800, 1000],
		"condition": {"kind": ConditionalSkillEffect.Kind.TARGET_MAX_HP,
			"threshold_bps": 5000},
	},
	&"brawler_feral_frenzy": {
		"type": ACTION, "delivery": SELF_DELIVERY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"impacts": [6], "end_tick": 18,
		"statuses": [{"id": StatusDef.HASTE, "magnitude_bps": [3000, 3500, 4000, 4500, 5000],
			"duration_ticks": 300, "normal_gain_x100": 400}],
	},
	&"wizard_arcane_barrage": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [6000, 6600, 7200, 7800, 8400],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 300.0},
		"center_source": true, "follow_caster": true, "max_targets": 1,
		"impacts": [10, 16, 22, 28, 34], "end_tick": 46,
		"statuses": [],
	},
	&"wizard_fireball": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [18000, 19800, 21600, 23400, 25200],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 60.0},
		"center_source": false, "cast_range": 320.0, "max_targets": 6,
		"impacts": [18], "end_tick": 38,
		"statuses": [{"id": StatusDef.BURN, "magnitude_bps": 1500, "duration_ticks": 180}],
	},
	&"wizard_mana_flow": {
		"type": PASSIVE, "timed_regen": &"mana", "values": [1000, 1200, 1400, 1600, 2000],
	},
	&"wizard_attunement": {
		"type": PASSIVE,
		"values": [600, 700, 800, 900, 1000],
		"condition": {"kind": ConditionalSkillEffect.Kind.TARGET_ANY_STATUS,
			"status_ids": [StatusDef.SLOW, StatusDef.BURN]},
	},
	&"wizard_glyph_of_binding": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [2500, 2750, 3000, 3250, 3500],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 70.0},
		"center_source": false, "cast_range": 300.0, "max_targets": 8,
		"impacts": [16], "end_tick": 34,
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 3000, "duration_ticks": 45}],
		"zone": {"duration": 240, "interval": 30, "coefficient_bps": [2500, 2750, 3000, 3250, 3500],
			"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 3000, "duration_ticks": 45}]},
	},
	&"wizard_studious": {
		"type": PASSIVE,
		"stats": [[StatRegistry.CAST_SPEED, StatRegistry.FLAT]],
		"values": [400, 500, 600, 700, 800],
	},
	&"wizard_arcane_nova": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [24000, 26000, 28000, 30000, 32000],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 100.0},
		"center_source": true, "max_targets": 10,
		"impacts": [24], "end_tick": 44,
		"statuses": [],
	},
	&"wizard_frost_nova": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [14000, 15400, 16800, 18200, 19600],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 120.0},
		"center_source": true, "max_targets": 10,
		"impacts": [20], "end_tick": 40,
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 4000, "duration_ticks": 180}],
	},
	&"wizard_tome_storm": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.CAST_SPEED,
		"channel": DamageRequest.MAGIC,
		"coefficient_bps": [5000, 5500, 6000, 6500, 7000],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 300.0},
		"center_source": true, "follow_caster": true, "max_targets": 1,
		"impacts": [12, 18, 24, 30, 36, 42, 48, 54], "end_tick": 66,
		"statuses": [],
	},
	&"archer_volley": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [7000, 7600, 8200, 9400, 11000],
		"shape": {"kind": ImpactShape.Kind.LINE, "range_units": 330.0, "width": 66.0},
		"center_source": true, "follow_caster": true, "max_targets": 1,
		"impacts": [10, 16, 22, 28, 34], "end_tick": 46,
		"statuses": [],
	},
	&"archer_piercing_shot": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [20000, 22000, 24000, 26000, 28000],
		"shape": {"kind": ImpactShape.Kind.LINE, "range_units": 400.0, "width": 84.0},
		"center_source": true, "max_targets": 3,
		"impacts": [20], "end_tick": 44,
		"statuses": [],
	},
	&"archer_eagle_eye": {
		"type": PASSIVE,
		"values": [600, 700, 800, 900, 1000],
		"condition": {"kind": ConditionalSkillEffect.Kind.TARGET_MIN_DISTANCE,
			"distance_units": 150.0},
	},
	&"archer_heavy_bolt": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [28000, 30500, 33000, 35500, 38000],
		"shape": {"kind": ImpactShape.Kind.LINE, "range_units": 360.0, "width": 96.0},
		"center_source": true, "max_targets": 1,
		"impacts": [28], "end_tick": 52,
		"statuses": [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": 2000, "duration_ticks": 300}],
	},
	&"archer_scatter_bolts": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [8000, 8800, 9600, 10400, 11200],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 220.0, "angle_degrees": 60.0},
		"center_source": true, "max_targets": 7,
		"impacts": [16], "end_tick": 40,
		"statuses": [],
	},
	&"archer_quick_draw": {
		"type": PASSIVE,
		"stats": [[StatRegistry.ATTACK_SPEED, StatRegistry.FLAT]],
		"values": [400, 500, 600, 700, 800],
	},
	&"archer_reload_drills": {
		"type": PASSIVE,
		"stats": [[StatRegistry.COOLDOWN_REDUCTION, StatRegistry.FLAT]],
		"values": [400, 500, 600, 700, 800],
	},
	&"archer_trap": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [2500, 3000, 3500, 4000, 4500],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 96.0},
		"center_source": false, "cast_range": 280.0, "max_targets": 8,
		"impacts": [12], "end_tick": 28,
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": [3500, 4000, 4500, 5000, 5500], "duration_ticks": 75}],
		"zone": {"duration": 300, "interval": 60, "coefficient_bps": [2500, 3000, 3500, 4000, 4500],
			"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": [3500, 4000, 4500, 5000, 5500], "duration_ticks": 75}]},
	},
	&"archer_rain_of_arrows": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [6000, 6600, 7200, 7800, 8400],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 108.0},
		"center_source": false, "cast_range": 360.0, "max_targets": 8,
		"impacts": [16, 40, 64, 88, 112], "end_tick": 124,
		"statuses": [],
	},
	&"assassin_shadowstep": {
		"type": ACTION, "delivery": ActionDef.UTILITY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"cast_range": 160.0, "impacts": [8], "end_tick": 14,
		"charge_bps": [6000, 7000, 8000, 9000, 10000], "charge_ticks": 120, "statuses": [],
	},
	&"assassin_mark_for_death": {
		"type": ACTION, "delivery": ActionDef.UTILITY, "speed_channel": StatRegistry.ATTACK_SPEED,
		"cast_range": 200.0, "impacts": [6], "end_tick": 16,
		"statuses": [{"id": StatusDef.ARMOR_BREAK, "magnitude_bps": [2000, 2400, 2800, 3200, 3600], "duration_ticks": 360}],
	},
	&"assassin_blade_dance": {
		"type": ACTION, "delivery": ActionDef.MELEE, "speed_channel": StatRegistry.ATTACK_SPEED,
		"cast_range": 100.0, "traverse_targets": true, "impacts": [10, 22, 34], "end_tick": 46,
		"channel": DamageRequest.PHYSICAL, "coefficient_bps": [16000, 17500, 19000, 20500, 22000],
	},
	&"assassin_crescent_flurry": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [10000, 10900, 11800, 19600, 24000],
		"shape": {"kind": ImpactShape.Kind.CONE, "range_units": 55.0, "angle_degrees": 120.0},
		"center_source": true, "follow_caster": true, "max_targets": 5,
		"impacts": [12, 24], "end_tick": 36,
		"statuses": [],
	},
	&"assassin_fan_of_knives": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [7000, 7700, 8400, 9100, 9800],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 200.0},
		"center_source": true, "max_targets": 8,
		"impacts": [10], "end_tick": 26,
		"statuses": [],
	},
	&"assassin_duelists_pace": {
		"type": PASSIVE,
		"stats": [[StatRegistry.ATTACK_SPEED, StatRegistry.FLAT],
			[StatRegistry.MOVE_SPEED, StatRegistry.FLAT, 5]],
		"values": [300, 400, 500, 600, 700],
	},
	&"assassin_backstab": {
		"type": PASSIVE, "values": [1000, 1200, 1400, 1600, 2000],
		"condition": {"kind": ConditionalSkillEffect.Kind.TARGET_REAR},
	},
	&"assassin_reapers_edge": {
		"type": PASSIVE,
		"values": [600, 700, 800, 900, 1000],
		"condition": {"kind": ConditionalSkillEffect.Kind.TARGET_MAX_HP,
			"threshold_bps": 3000},
	},
	&"assassin_death_lotus": {
		"type": ACTION, "delivery": ActionDef.INSTANT, "speed_channel": StatRegistry.ATTACK_SPEED,
		"channel": DamageRequest.PHYSICAL,
		"coefficient_bps": [8000, 8800, 9600, 10400, 11200],
		"shape": {"kind": ImpactShape.Kind.CIRCLE, "radius": 90.0},
		"center_source": true, "follow_caster": true, "max_targets": 8,
		"impacts": [10, 20, 30, 40], "end_tick": 52,
		"statuses": [{"id": StatusDef.SLOW, "magnitude_bps": 3000, "duration_ticks": 120}],
	},
}


## V101-D61: whether the skill has a live combat definition.
static func has_definition(skill_id: StringName) -> bool:
	return DEFINITIONS.has(skill_id)


## A detached copy of the row; empty for a skill without a combat definition.
static func definition(skill_id: StringName) -> Dictionary:
	return (DEFINITIONS[skill_id] as Dictionary).duplicate(true) if DEFINITIONS.has(skill_id) else {}


static func is_live_capstone(node: SkillNodeDef) -> bool:
	return node.kind == SkillNodeDef.CAPSTONE and UPGRADES.has(node.capstone_target_skill_id) \
		and UPGRADES[node.capstone_target_skill_id]["id"] == node.skill_id


## Detached authored effect facts for a target active, usable with any eligible weapon.
static func upgrade_for_skill(skill_id: StringName) -> Dictionary:
	if not UPGRADES.has(skill_id):
		return {}
	var base: Dictionary = DEFINITIONS[skill_id]
	var upgrade: Dictionary = UPGRADES[skill_id].duplicate(true)
	upgrade["impacts"] = base["impacts"] + upgrade.get("additional_impacts", [])
	upgrade.erase("additional_impacts")
	upgrade["end_tick"] = upgrade.get("end_tick", base["end_tick"])
	if base.has("shape") and base["shape"]["kind"] == ImpactShape.Kind.CIRCLE:
		upgrade["radius"] = upgrade.get("radius", base["shape"]["radius"])
	return upgrade


## Learned ranks carry the active upgrade. Durable knowledge remains a menu/save concern.
static func learned_upgrade(skill_id: StringName, learned: Dictionary) -> Dictionary:
	if learned.is_empty():
		return {}
	var upgrade := upgrade_for_skill(skill_id)
	if upgrade.is_empty() or learned.get(String(upgrade["id"])) != 1:
		return {}
	upgrade["cooldown_delta_ticks"] = V101SkillCatalog.find(upgrade["id"]).cooldown_delta_ticks
	return upgrade
