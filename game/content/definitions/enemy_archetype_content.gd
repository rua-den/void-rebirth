class_name EnemyArchetypeContent
extends RefCounted
## P1-WP04 (EXT-42/43): Area 02+ enemy rows composed from shared primitives.
## Data and detached spawn construction only; no movement, action or damage authority.
## Area 01 keeps its stock rows (V101W1BattleContent) and is not served here.

const AREA_IDS: Array[StringName] = [&"area_02", &"area_03", &"area_04", &"area_05", &"area_06", &"area_07", &"area_08"]
const MAX_ORDINARY_WAVE: int = 20
const FIXTURE_LABEL: StringName = &"v101_loop_archetype"

## Level-1 normalized rows of the archetypes that have no stock fixture row. Grunt,
## Swarmer and Brute reuse FixtureStatTables/FixtureCombatTables. Ticks are 60 Hz.
const _NEW_ROWS: Dictionary = {
	&"phaser": {"group": &"large", "xp_x100": 180, "max_hp": 70, "patk": 16, "matk": 0,
		"pdef": 1, "mdef": 1, "move_speed": 70.0, "radius": 12.0, "range": 24.0,
		"interval_ticks": 50, "windup_ticks": 12, "channel": DamageRequest.PHYSICAL},
	&"rift_keeper": {"group": &"large", "xp_x100": 150, "max_hp": 180, "patk": 17, "matk": 0,
		"pdef": 3, "mdef": 2, "move_speed": 50.0, "radius": 25.0, "range": 24.0,
		"interval_ticks": 60, "windup_ticks": 12, "channel": DamageRequest.PHYSICAL},
	&"encounter_rift": {"max_hp": 3000, "patk": 0, "matk": 0, "pdef": 0, "mdef": 0,
		"move_speed": 0.0, "radius": 18.0, "range": 0.0, "interval_ticks": 360,
		"passive": true, "absolute": true},
	&"lesson_rift": {"max_hp": 1500, "patk": 0, "matk": 0, "pdef": 0, "mdef": 0,
		"move_speed": 0.0, "radius": 18.0, "range": 0.0, "interval_ticks": 360,
		"passive": true, "absolute": true},
	&"caster": {"group": &"large", "xp_x100": 180, "max_hp": 60, "patk": 0, "matk": 18,
		"pdef": 0, "mdef": 3, "move_speed": 50.0, "radius": 12.0, "range": 240.0,
		"interval_ticks": 120, "windup_ticks": 40, "channel": DamageRequest.MAGIC,
		"hold_range": {"preferred_min": 200.0, "preferred_max": 240.0, "retreat_below": 200.0,
			"retreat_limit_ticks": 40, "engage_radius": 220.0}},
	&"briar_hart": {"group": &"large", "xp_x100": 150, "max_hp": 170, "patk": 0, "matk": 16,
		"pdef": 2, "mdef": 3, "move_speed": 45.0, "radius": 24.0, "range": 200.0,
		"interval_ticks": 180, "windup_ticks": 40, "channel": DamageRequest.MAGIC},
	&"spitter": {"group": &"small", "xp_x100": 120, "max_hp": 30, "patk": 0, "matk": 9,
		"pdef": 0, "mdef": 1, "move_speed": 55.0, "radius": 11.0, "range": 200.0,
		"interval_ticks": 90, "windup_ticks": 30, "channel": DamageRequest.MAGIC,
		"projectile": {"speed": 240.0, "radius": 6.0, "travel": 260.0, "expiry_ticks": 65},
		"hold_range": {"preferred_min": 160.0, "preferred_max": 200.0, "retreat_below": 120.0,
			"retreat_limit_ticks": 60, "engage_radius": 240.0}},
	&"shieldbearer": {"group": &"large", "xp_x100": 150, "max_hp": 110, "patk": 10, "matk": 0,
		"pdef": 4, "mdef": 1, "move_speed": 45.0, "radius": 16.0, "range": 26.0,
		"interval_ticks": 75, "windup_ticks": 20, "channel": DamageRequest.PHYSICAL,
		"turn_rate_degrees_per_second": 120.0,
		"frontal": {"reduction_bps": 6000, "arc_degrees": 120.0}},
	&"splitter": {"group": &"large", "xp_x100": 120, "max_hp": 70, "patk": 9, "matk": 0,
		"pdef": 1, "mdef": 0, "move_speed": 65.0, "radius": 14.0, "range": 24.0,
		"interval_ticks": 60, "windup_ticks": 15, "channel": DamageRequest.PHYSICAL},
	&"cinder_bomber": {"group": &"large", "xp_x100": 150, "max_hp": 100, "patk": 0, "matk": 21,
		"pdef": 2, "mdef": 2, "move_speed": 52.0, "radius": 16.0, "range": 42.0,
		"interval_ticks": 150, "windup_ticks": 45, "channel": DamageRequest.MAGIC,
		"blast_radius": 72.0},
	&"ash_caller": {"group": &"large", "xp_x100": 150, "max_hp": 80, "patk": 0, "matk": 13,
		"pdef": 1, "mdef": 4, "move_speed": 48.0, "radius": 15.0, "range": 172.0,
		"interval_ticks": 120, "windup_ticks": 30, "channel": DamageRequest.MAGIC,
		"projectile": {"speed": 220.0, "radius": 7.0, "travel": 220.0, "expiry_ticks": 65},
		"hold_range": {"preferred_min": 128.0, "preferred_max": 166.0, "retreat_below": 100.0,
			"retreat_limit_ticks": 40, "engage_radius": 175.0}},
	&"coal_warden": {"group": &"large", "xp_x100": 150, "max_hp": 160, "patk": 22, "matk": 18,
		"pdef": 4, "mdef": 4, "move_speed": 43.0, "radius": 28.0, "range": 39.0,
		"interval_ticks": 105, "windup_ticks": 24, "channel": DamageRequest.PHYSICAL},
	&"totem": {"group": &"large", "xp_x100": 150, "max_hp": 80, "patk": 0, "matk": 0,
		"pdef": 3, "mdef": 3, "move_speed": 0.0, "radius": 16.0, "range": 0.0,
		"interval_ticks": 120, "windup_ticks": 0, "channel": DamageRequest.MAGIC, "passive": true},
	&"bell_ringer": {"group": &"large", "xp_x100": 150, "max_hp": 110, "patk": 0, "matk": 18,
		"pdef": 2, "mdef": 3, "move_speed": 46.0, "radius": 18.0, "range": 42.0,
		"interval_ticks": 140, "windup_ticks": 45, "channel": DamageRequest.MAGIC,
		"coefficient_bps": 14000, "blast_radius": 76.0},
	&"undertow": {"group": &"large", "xp_x100": 150, "max_hp": 85, "patk": 0, "matk": 14,
		"pdef": 1, "mdef": 3, "move_speed": 52.0, "radius": 14.0, "range": 170.0,
		"interval_ticks": 120, "windup_ticks": 40, "channel": DamageRequest.MAGIC,
		"coefficient_bps": 12000, "line": Vector2(200.0, 48.0), "slow_bps": 2000, "slow_ticks": 90,
		"hold_range": {"preferred_min": 125.0, "preferred_max": 165.0, "retreat_below": 95.0,
			"retreat_limit_ticks": 40, "engage_radius": 190.0}},
	&"drowned_prior": {"group": &"large", "xp_x100": 150, "max_hp": 180, "patk": 16, "matk": 18,
		"pdef": 4, "mdef": 5, "move_speed": 43.0, "radius": 28.0, "range": 40.0,
		"interval_ticks": 105, "windup_ticks": 24, "channel": DamageRequest.PHYSICAL},
	&"charger": {"group": &"large", "xp_x100": 200, "max_hp": 120, "patk": 22, "matk": 0,
		"pdef": 2, "mdef": 0, "move_speed": 50.0, "radius": 17.0, "range": 28.0,
		"interval_ticks": 80, "windup_ticks": 20, "channel": DamageRequest.PHYSICAL},
	&"riveter": {"group": &"large", "xp_x100": 150, "max_hp": 85, "patk": 24, "matk": 0,
		"pdef": 3, "mdef": 1, "move_speed": 48.0, "radius": 15.0, "range": 180.0,
		"interval_ticks": 140, "windup_ticks": 24, "channel": DamageRequest.PHYSICAL,
		"coefficient_bps": 8500, "burst_offsets": [24, 36, 48],
		"projectile": {"speed": 300.0, "radius": 6.0, "travel": 240.0, "expiry_ticks": 65, "ends_with_source": true},
		"hold_range": {"preferred_min": 135.0, "preferred_max": 175.0, "retreat_below": 100.0,
			"retreat_limit_ticks": 40, "engage_radius": 240.0}},
	&"vent_keeper": {"group": &"large", "xp_x100": 150, "max_hp": 100, "patk": 18, "matk": 0,
		"pdef": 3, "mdef": 2, "move_speed": 45.0, "radius": 16.0, "range": 155.0,
		"interval_ticks": 130, "windup_ticks": 45, "channel": DamageRequest.PHYSICAL,
		"coefficient_bps": 14000, "mark_radius": 60.0,
		"hold_range": {"preferred_min": 115.0, "preferred_max": 150.0, "retreat_below": 85.0,
			"retreat_limit_ticks": 40, "engage_radius": 240.0}},
	&"turret": {"group": &"large", "xp_x100": 150, "max_hp": 30, "patk": 9, "matk": 0,
		"pdef": 1, "mdef": 1, "move_speed": 0.0, "radius": 12.0, "range": 220.0,
		"interval_ticks": 90, "windup_ticks": 30, "channel": DamageRequest.PHYSICAL,
		"stationary_active": true, "placement": Vector2(200.0, 210.0),
		"projectile": {"speed": 240.0, "radius": 6.0, "travel": 260.0, "expiry_ticks": 65, "ends_with_source": true}},
	&"iron_bailiff": {"group": &"large", "xp_x100": 150, "max_hp": 200, "patk": 24, "matk": 0,
		"pdef": 5, "mdef": 3, "move_speed": 46.0, "radius": 28.0, "range": 44.0,
		"interval_ticks": 105, "windup_ticks": 24, "channel": DamageRequest.PHYSICAL},
}
const _STOCK_GROUPS: Dictionary = {&"grunt": [&"small", 100], &"swarmer": [&"small", 100],
	&"brute": [&"large", 150]}


## True for every ordinary archetype that has a data row (stock or new).
static func has_archetype(archetype_id: StringName) -> bool:
	return archetype_id == &"splitter_child" or _NEW_ROWS.has(archetype_id) or _STOCK_GROUPS.has(archetype_id)


## Match the authored ordinary group even if an elite promotion changes its loot.
static func is_large(archetype_id: StringName) -> bool:
	if _STOCK_GROUPS.has(archetype_id):
		return _STOCK_GROUPS[archetype_id][0] == &"large"
	return _NEW_ROWS.get(archetype_id, {}).get("group", &"") == &"large"


## Passive support identity is authored, not inferred from zero ATK (minimum damage is one).
static func is_passive(archetype_id: StringName) -> bool:
	return bool(_NEW_ROWS.get(archetype_id, {}).get("passive", false))


## An immobile attacker is not a passive support: it retains its normal action.
static func is_rift(archetype_id: StringName) -> bool:
	return bool(_NEW_ROWS.get(archetype_id, {}).get("absolute", false))


static func is_stationary_active(archetype_id: StringName) -> bool:
	return bool(_NEW_ROWS.get(archetype_id, {}).get("stationary_active", false))


static func stationary_placement(archetype_id: StringName) -> Vector2:
	return _NEW_ROWS.get(archetype_id, {}).get("placement", Vector2.ZERO)


## Detached level-1 row before area multipliers; empty for an unknown archetype.
static func base_row(archetype_id: StringName) -> Dictionary:
	if archetype_id == &"splitter_child":
		archetype_id = &"swarmer"
	if _NEW_ROWS.has(archetype_id):
		return (_NEW_ROWS[archetype_id] as Dictionary).duplicate(true)
	if not _STOCK_GROUPS.has(archetype_id):
		return {}
	var stats := FixtureStatTables.profile(archetype_id).base
	return {"group": _STOCK_GROUPS[archetype_id][0], "xp_x100": _STOCK_GROUPS[archetype_id][1],
		"max_hp": stats.max_hp, "patk": stats.attack, "matk": 0, "pdef": stats.defense, "mdef": 0,
		"move_speed": FixtureCombatTables.move_speed(archetype_id),
		"radius": FixtureCombatTables.radius(archetype_id),
		"range": FixtureCombatTables.attack_range(archetype_id),
		"interval_ticks": FixtureCombatTables.attack_interval_ticks(archetype_id),
		"windup_ticks": 0, "channel": DamageRequest.PHYSICAL}


## Wave-1 area row: multiply in bps, round half up once, then add area DEF to both
## channels. Children reuse the populated area Swarmer row.
static func area_row(area_id: StringName, archetype_id: StringName) -> Dictionary:
	if not AREA_IDS.has(area_id):
		return {}
	var area := AreaCatalog.shared().find(area_id)
	if area == null or not area.populated:
		return {}
	if area_id == &"area_08" and is_rift(archetype_id):
		return base_row(archetype_id)
	var roster_id := &"splitter" if archetype_id == &"splitter_child" else archetype_id
	if not area.roster.has(roster_id) and archetype_id != area.miniboss_id:
		return {}
	var row := base_row(archetype_id)
	if row.is_empty():
		return {}
	row["max_hp"] = _scaled(row["max_hp"], area.hp_mult_bps)
	row["patk"] = _scaled(row["patk"], area.atk_mult_bps)
	row["matk"] = _scaled(row["matk"], area.atk_mult_bps)
	row["pdef"] = int(row["pdef"]) + area.def_add
	row["mdef"] = int(row["mdef"]) + area.def_add
	return row


## Typed enemy spawn at wave-1 stats; per-wave growth is applied with phase_rows().
static func spawn(area_id: StringName, archetype_id: StringName, position: Vector2, level: int) -> ActorSpawn:
	var row := area_row(area_id, archetype_id)
	if row.is_empty():
		return null
	var base := StatBlock.create(row["max_hp"], row["patk"], row["pdef"])
	base.magic_atk = row["matk"]
	base.magic_def = row["mdef"]
	base.move_speed = row["move_speed"]
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
	var result := ActorSpawn.new()
	result.profile = ClassStatProfile.create(archetype_id, FIXTURE_LABEL, base, StatBlock.new())
	result.level = level
	result.team = Combatant.Team.ENEMY
	result.definition_id = archetype_id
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
	result.passive_enemy = row.get("passive", false)
	if result.passive_enemy:
		return result
	var action := _action(archetype_id, row)
	result.normal_action_id = action.action_id
	result.action_definitions = [action]
	var script := AreaBossContent.encounter_record(archetype_id)
	for action_id: StringName in script.get("actions", {}):
		result.action_definitions.append(AreaBossContent.ability(archetype_id, action_id,
			script["actions"][action_id], false))
	return result


## SpawnService builder for one area: (profile_id, position, level) -> ActorSpawn or null.
static func enemy_builder(area_id: StringName) -> Callable:
	var area := AreaCatalog.shared().find(area_id)
	var boss_id: StringName = &"" if area == null else area.boss_id
	return func(archetype_id: StringName, position: Vector2, level: int) -> ActorSpawn:
		if archetype_id == boss_id:
			return AreaBossContent.spawn(archetype_id, position, level)
		return spawn(area_id, archetype_id, position, level)


## Existing per-wave scaling (+4% HP, +3% ATK per wave above 1, floor) on the area row.
static func phase_rows(area_id: StringName, archetype_id: StringName, wave: int,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	var row := area_row(area_id, archetype_id)
	if row.is_empty() or wave < 1 or wave > MAX_ORDINARY_WAVE:
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "enemy_archetype", "phase", "Invalid area/archetype/wave.")
		return rows
	if wave == 1:
		return rows
	for entry: Array in [[StatRegistry.PHYSICAL_ATK, "patk"], [StatRegistry.MAGIC_ATK, "matk"]]:
		var base := StatBlock.create(row["max_hp"], row[entry[1]], 0)
		var scaled := StatCalculator.scale_for_wave(base, wave, FixtureStatTables.ENEMY_HP_PCT_PER_WAVE,
			FixtureStatTables.ENEMY_ATTACK_PCT_PER_WAVE, diag)
		if scaled == null:
			return []
		if rows.is_empty():
			rows.append(TypedStatContribution.create(&"wave_scaling", StatRegistry.MAX_HP,
				StatRegistry.FLAT, scaled.max_hp - base.max_hp))
		# The stock scaler floors attack at 1; an unused channel stays 0.
		rows.append(TypedStatContribution.create(&"wave_scaling", entry[0],
			StatRegistry.FLAT, scaled.attack - base.attack if base.attack > 0 else 0))
	return rows


## Controller data: definition id -> hold_range parameters plus the attack windup.
static func hold_ranges() -> Dictionary:
	var result: Dictionary = {}
	for archetype_id: StringName in _NEW_ROWS:
		var row: Dictionary = _NEW_ROWS[archetype_id]
		if row.has("hold_range"):
			result[archetype_id] = (row["hold_range"] as Dictionary).duplicate(true)
			result[archetype_id]["windup_ticks"] = row["windup_ticks"]
	result.merge(AreaBossContent.hold_ranges())
	return result


static func _action(archetype_id: StringName, row: Dictionary) -> ActionDef:
	var action := ActionDef.new()
	action.action_id = StringName("v101_%s_attack" % archetype_id)
	action.origin_family_id = archetype_id
	action.cooldown_group = action.action_id
	action.range_units = row["range"]
	action.damage_channel = row["channel"]
	action.coefficient_bps = row.get("coefficient_bps", StatRegistry.BPS)
	action.windup_ticks = row["windup_ticks"]
	action.recovery_ticks = int(row["interval_ticks"]) - action.windup_ticks
	action.cooldown_ticks = row["interval_ticks"]
	if row.has("blast_radius"):
		action.delivery_kind = ActionDef.INSTANT
		action.area_shape = ImpactShape.circle(Vector2.ZERO, row["blast_radius"])
		action.area_center_source = true
		action.area_max_targets = 8
		action.area_locks_movement = true
		action.recovery_ticks = 20
	if row.has("mark_radius"):
		action.delivery_kind = ActionDef.INSTANT
		action.area_shape = ImpactShape.circle(Vector2.ZERO, row["mark_radius"])
		action.area_center_source = false
		action.area_max_targets = 8
		action.area_locks_movement = true
		action.recovery_ticks = 20
	if row.has("line"):
		var line: Vector2 = row["line"]
		action.delivery_kind = ActionDef.INSTANT
		action.area_shape = ImpactShape.line(Vector2.ZERO, Vector2.RIGHT, line.x, line.y)
		action.area_center_source = true
		action.area_max_targets = 8
		action.area_locks_movement = true
		action.recovery_ticks = 20
	if row.has("slow_bps"):
		action.statuses.append(StatusDef.create(StatusDef.SLOW, row["slow_bps"], row["slow_ticks"]))
	var projectile: Dictionary = row.get("projectile", {})
	if not projectile.is_empty():
		action.delivery_kind = ActionDef.PROJECTILE
		action.projectile_collision = ActionDef.FIRST_ELIGIBLE_CONTACT
		action.projectile_speed_units_s = projectile["speed"]
		action.projectile_hit_radius = projectile["radius"]
		action.projectile_travel_limit_units = projectile["travel"]
		action.projectile_expiry_ticks = projectile["expiry_ticks"]
		action.projectile_ends_with_source = projectile.get("ends_with_source", false)
		if row.has("burst_offsets"):
			var offsets: Array[int] = []
			offsets.assign(row["burst_offsets"])
			action.impact_offsets = offsets
			action.freeze_projectile_heading = true
	return action


@warning_ignore("integer_division")
static func _scaled(value: int, mult_bps: int) -> int:
	return (value * mult_bps + StatRegistry.BPS / 2) / StatRegistry.BPS
