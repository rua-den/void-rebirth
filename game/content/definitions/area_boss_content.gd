class_name AreaBossContent
extends RefCounted
## Area 02+ bosses as composition records over shared primitives (WORLD_AND_LOOT 3, EXT-49).
## Data and detached spawn construction only; AreaBossDriver reads the records.
## The Hollow Warden keeps its stock route and has no record here.

## EXT-49 soft enrage: Base bosses start at 240 s, Rank I bosses at 300 s, then every 15 s.
const SOFT_ENRAGE_START_TICKS: int = 14400
const RANK_I_SOFT_ENRAGE_START_TICKS: int = 18000
const SOFT_ENRAGE_STEP_TICKS: int = 900
const SOFT_ENRAGE_ATK_BPS: int = 1000
const ADD_EDGE_COUNT: int = 4
## A short recovery keeps the authored cadence on the cooldown, not on a locked action.
const NORMAL_RECOVERY_TICKS: int = 10
const ABILITY_RECOVERY_TICKS: int = 15
const ABILITY_RANGE_UNITS: float = 1000.0
const _FIXTURE_LABEL: StringName = &"v101_loop_boss"
## "+-60 units": across the caster-to-target aim.
const _THREE: Array[Vector2] = [Vector2(0, 0), Vector2(0, 60), Vector2(0, -60)]
const _FIVE: Array[Vector2] = [Vector2(0, 0), Vector2(0, 60), Vector2(0, -60), Vector2(0, 120), Vector2(0, -120)]

const _RECORDS: Dictionary = {
	&"mire_matron": {
		"max_hp": 4600, "patk": 40, "matk": 55, "pdef": 6, "mdef": 4, "move_speed": 45.0,
		"radius": 36.0, "range": 45.0, "interval_ticks": 75,
		"actions": {
			&"v101_mire_matron_lob": {"channel": DamageRequest.MAGIC, "coefficient_bps": 14000,
				"windup_ticks": 45, "radius": 40.0, "offsets": _THREE, "center_source": false,
				"zone": {"duration_ticks": 180, "pulse_ticks": 30, "coefficient_bps": 1500}},
			&"v101_mire_matron_lob_five": {"channel": DamageRequest.MAGIC, "coefficient_bps": 14000,
				"windup_ticks": 45, "radius": 40.0, "offsets": _FIVE, "center_source": false,
				"zone": {"duration_ticks": 180, "pulse_ticks": 30, "coefficient_bps": 1500}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_mire_matron_lob", "every_ticks": 300},
			{"enter_hp_bps": 6000, "ability": &"v101_mire_matron_lob", "every_ticks": 240,
				"adds": {"archetype_id": &"spitter", "count": 4, "scale_wave": 15}},
			{"enter_hp_bps": 2500, "ability": &"v101_mire_matron_lob_five", "every_ticks": 240,
				"interval_ticks": 55},
		],
	},
	&"quarry_colossus": {
		"max_hp": 9500, "patk": 90, "matk": 0, "pdef": 12, "mdef": 6, "move_speed": 35.0,
		"radius": 48.0, "range": 60.0, "interval_ticks": 90,
		"turn_rate_degrees_per_second": 60.0,
		"frontal": {"reduction_bps": 4000, "arc_degrees": 120.0},
		"actions": {
			&"v101_quarry_colossus_slam": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 20000,
				"windup_ticks": 60, "radius": 110.0, "offsets": [], "center_source": true,
				"exposed": {"ticks": 120, "damage_taken_bps": 12500}},
			&"v101_quarry_colossus_slam_wide": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 20000,
				"windup_ticks": 60, "radius": 140.0, "offsets": [], "center_source": true,
				"exposed": {"ticks": 90, "damage_taken_bps": 12500}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_quarry_colossus_slam", "every_ticks": 360},
			{"enter_hp_bps": 5000, "ability": &"v101_quarry_colossus_slam", "every_ticks": 300,
				"adds": {"archetype_id": &"shieldbearer", "count": 2, "scale_wave": 20},
				# Shield Wall: this reduction while any of this phase's adds lives.
				"guard_reduction_bps": 7000},
			{"enter_hp_bps": 2000, "ability": &"v101_quarry_colossus_slam_wide", "every_ticks": 300},
		],
	},
	&"ember_khan": {
		"soft_enrage_start_ticks": RANK_I_SOFT_ENRAGE_START_TICKS,
		"max_hp": 72000, "patk": 90, "matk": 0, "pdef": 14, "mdef": 10, "move_speed": 60.0,
		"radius": 40.0, "range": 50.0, "interval_ticks": 70,
		"actions": {
			&"v101_ember_khan_charge": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 18000,
				"windup_ticks": 45, "line": Vector2(320.0, 64.0), "center_source": true,
				"dash_speed": 420.0, "zone": {"duration_ticks": 150, "pulse_ticks": 30, "coefficient_bps": 1000}},
			&"v101_ember_khan_storm": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 12000,
				"windup_ticks": 45, "radius": 50.0, "center_source": false,
				"offsets": [Vector2.ZERO, Vector2(96, 0), Vector2(-48, 83), Vector2(-48, -83)]},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_ember_khan_charge", "every_ticks": 300,
				"first_ticks": 1},
			{"enter_hp_bps": 6000, "ability": &"v101_ember_khan_charge", "every_ticks": 240,
				"secondary": {"ability": &"v101_ember_khan_storm", "every_ticks": 180},
				"adds": {"archetype_id": &"splitter", "count": 3, "scale_wave": 20, "rewardless": true}},
		],
	},
	&"abbess_of_tides": {
		"soft_enrage_start_ticks": RANK_I_SOFT_ENRAGE_START_TICKS,
		"max_hp": 88000, "patk": 90, "matk": 40, "pdef": 16, "mdef": 20, "move_speed": 40.0,
		"radius": 38.0, "range": 220.0, "interval_ticks": 90,
		"support_guard_radius": 90.0,
		"normal_projectile": {"channel": DamageRequest.MAGIC, "coefficient_bps": 12000,
			"windup_ticks": 30, "speed": 240.0, "radius": 10.0, "expiry_ticks": 75, "guidance_ticks": 30},
		"hold_range": {"preferred_min": 170.0, "preferred_max": 210.0, "retreat_below": 130.0,
			"retreat_limit_ticks": 40, "engage_radius": 210.0},
		"actions": {
			&"v101_abbess_of_tides_bell_toll": {"channel": DamageRequest.MAGIC, "windup_ticks": 45,
				"radius": 64.0, "center_source": true, "summon": {"archetype_id": &"totem", "count": 2, "live_limit": 2, "scale_wave": 20}},
			&"v101_abbess_of_tides_tidal_wave": {"channel": DamageRequest.MAGIC, "coefficient_bps": 20000,
				"windup_ticks": 50, "line": Vector2(1200.0, 80.0), "center_source": false, "world_horizontal": true},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_abbess_of_tides_bell_toll", "every_ticks": 900, "first_ticks": 360},
			{"enter_hp_bps": 5500, "ability": &"v101_abbess_of_tides_bell_toll", "every_ticks": 900,
				"interval_ticks": 70, "secondary": {"ability": &"v101_abbess_of_tides_tidal_wave", "every_ticks": 300}},
		],
	},
	&"gearwright": {
		"soft_enrage_start_ticks": RANK_I_SOFT_ENRAGE_START_TICKS,
		"max_hp": 250000, "patk": 160, "matk": 0, "pdef": 24, "mdef": 18, "move_speed": 40.0,
		"radius": 44.0, "range": 55.0, "interval_ticks": 80,
		"hold_range": {"preferred_min": 0.0, "preferred_max": 55.0, "retreat_below": 0.0,
			"retreat_limit_ticks": 1, "engage_radius": 240.0},
		"actions": {
			&"v101_gearwright_deploy": {"channel": DamageRequest.PHYSICAL, "windup_ticks": 45,
				"radius": 66.0, "center_source": true, "summon": {"archetype_id": &"turret", "count": 2,
					"live_limit": 4, "scale_wave": 20, "banks_exposure_bonus": true}},
			&"v101_gearwright_overheat": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 18000,
				"windup_ticks": 60, "radius": 90.0, "center_source": true, "locks_movement": true,
				"exposed": {"ticks": 150, "bonus_ticks": 60, "damage_taken_bps": 13000, "locks_attacks": true}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_gearwright_deploy", "every_ticks": 420, "first_ticks": 1},
			{"enter_hp_bps": 6000, "ability": &"v101_gearwright_deploy", "every_ticks": 420,
				"secondary": {"ability": &"v101_gearwright_overheat", "every_ticks": 480},
				"adds": {"archetype_id": &"charger", "count": 2, "scale_wave": 20, "rewardless": true}},
		],
	},
}
const _ENCOUNTERS: Dictionary = {
	&"charger": {
		"interval_ticks": 80, "allow_rewardless_actions": true,
		"actions": {
			&"v101_charger_charge": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 15000,
				"windup_ticks": 45, "line": Vector2(260.0, 30.0), "center_source": true,
				"dash_speed": 360.0, "dash_contact": {"minimum_range": 120.0, "extra_range": 40.0,
					"hit_recovery": 15, "miss_recovery": 40, "knockback": 30.0}},
		},
		"phases": [{"enter_hp_bps": 10000, "ability": &"v101_charger_charge", "every_ticks": 240, "first_ticks": 1}],
	},
	&"iron_bailiff": {
		"interval_ticks": 105,
		"actions": {
			&"v101_iron_bailiff_vent": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 15000,
				"windup_ticks": 45, "radius": 68.0, "center_source": false, "locks_movement": true},
			&"v101_iron_bailiff_charge": {"channel": DamageRequest.PHYSICAL, "coefficient_bps": 15000,
				"windup_ticks": 45, "line": Vector2(260.0, 30.0), "center_source": true,
				"dash_speed": 360.0, "dash_contact": {"minimum_range": 0.0, "extra_range": 40.0,
					"hit_recovery": 15, "miss_recovery": 40, "knockback": 30.0}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": [&"v101_iron_bailiff_vent", &"v101_iron_bailiff_charge"],
				"every_ticks": 150, "first_ticks": 45},
		],
	},
	&"totem": {"interval_ticks": 120, "support_pulse": {"action_id": &"v101_totem_heal",
		"every_ticks": 120, "radius": 120.0, "ally_bps": 400, "boss_bps": 200,
		"spawn_min_distance": 200.0, "spawn_radius": 210.0}},
	&"drowned_prior": {
		"interval_ticks": 105, "support_guard_radius": 90.0,
		"actions": {
			&"v101_drowned_prior_bell": {"channel": DamageRequest.MAGIC, "coefficient_bps": 15000,
				"windup_ticks": 45, "radius": 76.0, "center_source": true, "locks_movement": true},
			&"v101_drowned_prior_guard": {"channel": DamageRequest.MAGIC, "windup_ticks": 40,
				"radius": 64.0, "center_source": true,
				"summon": {"archetype_id": &"totem", "count": 1, "live_limit": 1}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": [&"v101_drowned_prior_guard", &"v101_drowned_prior_bell"],
				"every_ticks": 150, "first_ticks": 45},
		],
	},
	&"ash_caller": {
		"interval_ticks": 120,
		"actions": {
			&"v101_ash_caller_call": {"channel": DamageRequest.MAGIC, "windup_ticks": 36,
				"radius": 52.0, "center_source": true,
				"summon": {"archetype_id": &"swarmer", "count": 2, "limit": 2}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": &"v101_ash_caller_call", "every_ticks": 240, "first_ticks": 75},
		],
	},
	&"coal_warden": {
		"interval_ticks": 105,
		"actions": {
			&"v101_coal_warden_ash_strike": {"channel": DamageRequest.MAGIC, "coefficient_bps": 17000,
				"windup_ticks": 45, "radius": 64.0, "center_source": false},
			&"v101_coal_warden_call": {"channel": DamageRequest.MAGIC, "windup_ticks": 40,
				"radius": 62.0, "center_source": true,
				"summon": {"archetype_id": &"swarmer", "count": 2, "limit": 4}},
		},
		"phases": [
			{"enter_hp_bps": 10000, "ability": [&"v101_coal_warden_ash_strike", &"v101_coal_warden_call"],
				"every_ticks": 150, "first_ticks": 45},
		],
	},
}


static func encounter_record(archetype_id: StringName) -> Dictionary:
	var row: Dictionary = _ENCOUNTERS.get(archetype_id, FrontierCombatContent.ENCOUNTERS.get(archetype_id, {}))
	return row.duplicate(true)


static func uses_attack_pattern(archetype_id: StringName) -> bool:
	return (FrontierCombatContent.ENCOUNTERS.get(archetype_id, {}).has("rotation")
		or FrontierCombatContent.BOSSES.get(archetype_id, {}).has("rotation"))


## Shared radius for real support geometry, targeting and its detached view.
static func heal_radius(archetype_id: StringName) -> float:
	return float(_ENCOUNTERS.get(archetype_id, {}).get("support_pulse", {}).get("radius", 0.0))


## Only authored formation leaders adjust movement around a friendly healer.
static func support_guard_radius(archetype_id: StringName) -> float:
	var row: Dictionary = _RECORDS.get(archetype_id, _ENCOUNTERS.get(archetype_id, {}))
	return float(row.get("support_guard_radius", 0.0))


static func support_placement(archetype_id: StringName) -> Vector2:
	var pulse: Dictionary = _ENCOUNTERS.get(archetype_id, {}).get("support_pulse", {})
	return Vector2(pulse.get("spawn_min_distance", 0.0), pulse.get("spawn_radius", 0.0))


static func hold_ranges() -> Dictionary:
	var result: Dictionary = {}
	for id: StringName in _RECORDS:
		var row: Dictionary = _RECORDS[id]
		if row.has("hold_range"):
			result[id] = (row["hold_range"] as Dictionary).duplicate(true)
			result[id]["windup_ticks"] = row.get("normal_projectile", {}).get("windup_ticks", 0)
	return result


static func has_boss(boss_id: StringName) -> bool:
	return _RECORDS.has(boss_id) or FrontierCombatContent.BOSSES.has(boss_id)


## Detached record; empty for a boss without a data route.
static func record(boss_id: StringName) -> Dictionary:
	var row: Dictionary = _RECORDS.get(boss_id, FrontierCombatContent.BOSSES.get(boss_id, {}))
	return row.duplicate(true)


static func spawn(boss_id: StringName, position: Vector2, level: int) -> ActorSpawn:
	if not has_boss(boss_id):
		return null
	var row := record(boss_id)
	var base := StatBlock.create(row["max_hp"], row["patk"], row["pdef"])
	base.magic_atk = row["matk"]
	base.magic_def = row["mdef"]
	base.move_speed = row["move_speed"]
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	var result := ActorSpawn.new()
	result.profile = ClassStatProfile.create(boss_id, _FIXTURE_LABEL, base, StatBlock.new())
	result.level = level
	result.team = Combatant.Team.ENEMY
	result.definition_id = boss_id
	result.position = position
	result.radius = row["radius"]
	result.move_speed = row["move_speed"]
	result.attack_range = row["range"]
	result.attack_interval_ticks = row["interval_ticks"]
	result.turn_rate_degrees_per_second = row.get("turn_rate_degrees_per_second", 0.0)
	var frontal: Dictionary = row.get("frontal", {})
	if not frontal.is_empty():
		result.frontal_reduction_bps = frontal["reduction_bps"]
		result.frontal_arc_degrees = frontal["arc_degrees"]
	var normal := ActionDef.new()
	normal.action_id = StringName("v101_%s_attack" % boss_id)
	normal.origin_family_id = boss_id
	normal.cooldown_group = normal.action_id
	normal.range_units = row["range"]
	normal.recovery_ticks = NORMAL_RECOVERY_TICKS
	normal.cooldown_ticks = row["interval_ticks"]
	var orb: Dictionary = row.get("normal_projectile", {})
	if not orb.is_empty():
		normal.delivery_kind = ActionDef.PROJECTILE
		normal.damage_channel = orb["channel"]
		normal.coefficient_bps = orb["coefficient_bps"]
		normal.windup_ticks = orb["windup_ticks"]
		normal.projectile_speed_units_s = orb["speed"]
		normal.projectile_hit_radius = orb["radius"]
		normal.projectile_expiry_ticks = orb["expiry_ticks"]
		normal.projectile_collision = ActionDef.SWEPT_SELECTED_TARGET
		normal.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
		normal.projectile_guidance_ticks = orb["guidance_ticks"]
		normal.projectile_ends_with_source = true
	result.normal_action_id = normal.action_id
	result.action_definitions = [normal]
	for action_id: StringName in row["actions"]:
		result.action_definitions.append(ability(boss_id, action_id, row["actions"][action_id], true))
	return result


static func ability(boss_id: StringName, action_id: StringName, data: Dictionary, boss_warning: bool) -> ActionDef:
	var action := ActionDef.new()
	action.action_id = action_id
	action.origin_family_id = boss_id
	action.category = ActionDef.WEAPON_ACTIVE
	action.cooldown_group = action_id
	action.delivery_kind = ActionDef.INSTANT
	action.damage_channel = data["channel"]
	action.coefficient_bps = data.get("coefficient_bps", StatRegistry.BPS)
	action.range_units = data.get("range", ABILITY_RANGE_UNITS)
	action.windup_ticks = data["windup_ticks"]
	action.recovery_ticks = data.get("recovery_ticks", ABILITY_RECOVERY_TICKS)
	if data.has("projectile"):
		return _projectile_ability(action, data, boss_warning)
	if data.get("melee", false):
		action.delivery_kind = ActionDef.MELEE
		action.melee_contact_override = data.get("contact_range", 0.0)
		return action
	var line: Vector2 = data.get("line", Vector2.ZERO)
	var shape: ImpactShape
	if data.has("cone"):
		var cone: Vector2 = data["cone"]
		shape = ImpactShape.cone(Vector2.ZERO, Vector2.RIGHT, cone.x, cone.y)
	elif line != Vector2.ZERO:
		shape = ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, line.x, line.y)
	elif data.get("collapse", false):
		shape = ImpactShape.outside_rect(ArenaDefinition.fixture().half_extents)
		action.area_collapse = true
	elif data.get("shelter", false):
		shape = ImpactShape.outside_circle(Vector2.ZERO, data["radius"])
	else:
		shape = ImpactShape.circle(Vector2.ZERO, data["radius"])
	action.area_shape = shape.repeated(PackedVector2Array(data.get("offsets", [])))
	action.area_center_source = data["center_source"]
	action.area_world_horizontal = data.get("world_horizontal", false)
	action.area_max_targets = 8
	action.area_boss = boss_warning
	action.area_signal_only = data.has("summon") or data.get("signal_only", false)
	action.area_blink_offset = data.get("blink_offset", 0.0)
	action.area_blink_behind = data.get("behind_target", false)
	action.area_idle_evade = data.get("idle_evade", false)
	action.area_reports_release = (data.get("reports_release", false)
		or bool(data.get("exposed", {}).get("locks_attacks", false)))
	action.area_dash_speed = data.get("dash_speed", 0.0)
	action.area_locks_movement = action.area_signal_only or action.area_dash_speed > 0.0 or data.get("locks_movement", false)
	if action.area_dash_speed > 0.0:
		action.range_units = line.x
		action.recovery_ticks += ceili(line.x * 60.0 / action.area_dash_speed)
	var contact: Dictionary = data.get("dash_contact", {})
	if not contact.is_empty():
		action.area_dash_first_contact = true
		action.area_max_targets = 1
		action.area_dash_min_range = contact["minimum_range"]
		action.area_dash_target_extra = contact["extra_range"]
		action.area_dash_hit_recovery = contact["hit_recovery"]
		action.area_dash_miss_recovery = contact["miss_recovery"]
		action.area_dash_knockback = contact["knockback"]
		action.recovery_ticks = ceili(line.x * 60.0 / action.area_dash_speed) + maxi(action.area_dash_hit_recovery,
			action.area_dash_miss_recovery) + 1
	var zone: Dictionary = data.get("zone", {})
	if not zone.is_empty():
		action.area_zone_duration_ticks = zone["duration_ticks"]
		action.area_zone_pulse_interval_ticks = zone["pulse_ticks"]
		action.area_zone_coefficient_bps = zone["coefficient_bps"]
		action.area_zone_ends_with_source = true
	return action


static func _projectile_ability(action: ActionDef, data: Dictionary, boss_warning: bool) -> ActionDef:
	var projectile: Dictionary = data["projectile"]
	action.delivery_kind = ActionDef.PROJECTILE
	action.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
	action.projectile_speed_units_s = projectile["speed"]
	action.projectile_hit_radius = projectile["radius"]
	action.projectile_travel_limit_units = projectile["travel"]
	action.projectile_expiry_ticks = projectile["expiry_ticks"]
	action.projectile_guidance_ticks = projectile.get("guide", 0)
	if action.projectile_guidance_ticks > 0:
		action.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
	action.projectile_ends_with_source = data.get("ends_with_source", true)
	action.projectile_fan_degrees.assign(data.get("fan", []))
	action.projectile_warning_radius = 24.0
	action.projectile_boss_warning = boss_warning
	return action
