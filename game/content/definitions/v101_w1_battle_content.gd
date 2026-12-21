class_name V101W1BattleContent
extends RefCounted
## W1_PACKET pilot bindings only: Base Sword/Wand and existing enemy profiles.
## Detached data and spawn construction; no action, damage, ownership or save authority.
## These values do not establish production balance or expand the Base trial roster.

const FAMILIES: Array[StringName] = [&"sword", &"wand"]
const ENEMIES: Array[StringName] = [&"grunt", &"swarmer", &"brute", &"hollow_warden"]
const BASE_HP_REGEN_PER_60_WAVE_TICKS: int = 2
const _STARTER_ATTACK := 20
const _STARTER_HP := 4
const _STARTER_AFFIX := &"starter_hp"
const _PILOT_TAG := &"w1_battle_core"
# Per-actor category lanes preserve accepted cooldowns across weapon families.
const _BASE_NORMAL_LANE := &"w1_base_normal"
const _BASE_ACTIVE_LANE := &"w1_base_weapon_active"


static func item_catalog() -> Dictionary:
	var catalog: Dictionary = {}
	for family: StringName in FAMILIES:
		var template := V101ItemTemplate.new()
		template.template_id = starter_id(family)
		template.slot_id = &"weapon"
		template.weapon_family_id = family
		template.class_eligibility = [&"base", V101ItemTemplate.FAMILY_CLASSES[family]]
		template.allowed_quality_ids = [&"bronze"]
		template.affix_pool_id = &"w1_starter"
		template.main_roll_rules = [ItemRollRule.create(&"bronze", &"", _attack_stat(family),
			StatRegistry.FLAT, _STARTER_ATTACK, _STARTER_ATTACK)]
		template.affix_rules = [ItemRollRule.create(&"bronze", _STARTER_AFFIX, StatRegistry.MAX_HP,
			StatRegistry.FLAT, _STARTER_HP, _STARTER_HP)]
		catalog[template.template_id] = template
	return catalog


## The temporary W1 sample changes only the items behind the four logical
## tables. Reuse the existing approved odds and wave/Farm bands. Warden's
## Tier 1 pilot pool is a W1 exception, not a change to stock D06 Tier 3.
static func representative_loot() -> LootContent:
	var content := LootContent.fixture()
	for table_id: StringName in [LootContent.TABLE_TIER1, LootContent.TABLE_TIER2,
			LootContent.TABLE_TIER3, LootContent.TABLE_BOSS]:
		content.tables[table_id] = {"ids": [starter_id(&"sword"), starter_id(&"wand")], "weights": [1, 1]}
	return content


static func starter_id(family: StringName) -> StringName:
	return StringName("w1_starter_" + String(family)) if FAMILIES.has(family) else &""


static func starter_main_rolls(family: StringName) -> Array[ItemRolledValue]:
	var rows: Array[ItemRolledValue] = []
	if FAMILIES.has(family):
		rows.append(ItemRolledValue.create(&"", _attack_stat(family), StatRegistry.FLAT, _STARTER_ATTACK))
	return rows


static func starter_affix_rolls() -> Array[ItemRolledValue]:
	return [ItemRolledValue.create(_STARTER_AFFIX, StatRegistry.MAX_HP, StatRegistry.FLAT, _STARTER_HP)]


static func family_passives() -> Dictionary:
	var passives: Dictionary = {}
	for family: StringName in FAMILIES:
		passives[family] = [TypedStatContribution.create(
			StringName("w1_%s_passive" % family), _attack_stat(family), StatRegistry.FLAT, 5)]
	return passives


static func base_profile() -> ClassStatProfile:
	var base := StatBlock.create(220, 100, 2)
	base.magic_atk = 80
	base.magic_def = 1
	base.move_speed = 120.0
	_neutral_speeds(base)
	return ClassStatProfile.create(&"base", _PILOT_TAG, base, StatBlock.new())


## P0-WP01 (EXT-06): W2/Base-path profile = the W1 baseline plus Base per-level growth.
## Level 1 is identical to base_profile(); the W1/stock path keeps zero growth.
static func w2_base_profile() -> ClassStatProfile:
	return base_profile().with_growth(V1Roster.base_growth())


static func player_spawn(character_id: StringName, family: StringName, level: int, position: Vector2,
		contributions: Array[TypedStatContribution]) -> ActorSpawn:
	if not FAMILIES.has(family) or not V101ItemTemplate.valid_id(character_id):
		return null
	var spawn := ActorSpawn.new()
	spawn.team = Combatant.Team.PLAYER
	spawn.definition_id = &"base"
	spawn.character_id = character_id
	spawn.profile = base_profile()
	spawn.level = level
	spawn.position = position
	spawn.radius = FixtureCombatTables.radius(&"warrior")
	for row: TypedStatContribution in contributions:
		if row == null:
			return null
		spawn.typed_contributions.append(row.duplicate_contribution())
	var normal := _normal_weapon_action(family)
	var active := normal.duplicate_def()
	active.action_id = StringName("w1_%s_active" % family)
	active.cooldown_group = _BASE_ACTIVE_LANE
	active.category = ActionDef.WEAPON_ACTIVE
	# Same-channel terms combine before one rounding and defense check.
	active.coefficient_bps = 18500 if family == &"wand" else 18000
	active.cooldown_ticks = 150 if family == &"wand" else 180
	active.cancel_windows.clear()
	active.cancel_successors.clear()
	spawn.normal_action_id = normal.action_id
	spawn.action_definitions = [normal, active]
	return spawn


## Convert a stock authored enemy fixture to the typed contract. Shape, identity,
## movement, reach and cadence remain from the real scheduled profile.
static func enemy_spawn(profile_id: StringName, position: Vector2, level: int) -> ActorSpawn:
	if not ENEMIES.has(profile_id):
		return null
	var spawn := ActorSpawn.from_fixture(profile_id, Combatant.Team.ENEMY, position, level)
	if spawn == null:
		return null
	_neutral_speeds(spawn.profile.base)
	spawn.profile.base.move_speed = spawn.move_speed
	var action := ActionDef.new()
	action.action_id = StringName("w1_%s_contact" % profile_id)
	action.origin_family_id = profile_id
	action.cooldown_group = action.action_id
	action.range_units = spawn.attack_range
	# Stock enemies attack at contact; keep the existing interval without a new windup.
	action.recovery_ticks = spawn.attack_interval_ticks
	action.cooldown_ticks = spawn.attack_interval_ticks
	spawn.normal_action_id = action.action_id
	spawn.action_definitions = [action]
	return spawn


## Complete enemy phase inputs, derived from the same stock wave/phase data.
## The Warden itself is unscaled; its scheduled escorts supply their scale wave.
static func enemy_phase_rows(profile_id: StringName, wave: int, enraged: bool,
		diag: ValidationResult) -> Array[TypedStatContribution]:
	var rows: Array[TypedStatContribution] = []
	if not ENEMIES.has(profile_id) or wave < 1 or wave > WaveFixture.FINAL_WAVE \
			or (profile_id == WaveFixture.BOSS_PROFILE and wave != 1) \
			or (enraged and profile_id != WaveFixture.BOSS_PROFILE):
		diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w1_enemy", "phase", "Invalid scheduled enemy/wave/phase.")
		return rows
	var base := FixtureStatTables.profile(profile_id).base
	if wave > 1:
		var scaled := StatCalculator.scale_for_wave(base, wave, FixtureStatTables.ENEMY_HP_PCT_PER_WAVE,
			FixtureStatTables.ENEMY_ATTACK_PCT_PER_WAVE, diag)
		if scaled == null:
			return rows
		rows.append(TypedStatContribution.create(&"wave_scaling", StatRegistry.MAX_HP,
			StatRegistry.FLAT, scaled.max_hp - base.max_hp))
		rows.append(TypedStatContribution.create(&"wave_scaling", StatRegistry.PHYSICAL_ATK,
			StatRegistry.FLAT, scaled.physical_atk - base.physical_atk))
	if enraged:
		var speed_delta := FixtureCombatTables.enraged_move_speed(profile_id) - FixtureCombatTables.move_speed(profile_id)
		if not is_equal_approx(speed_delta, roundf(speed_delta)):
			diag.add(ValidationResult.CODE_OUT_OF_RANGE, "w1_enemy", "enraged_speed", "Expected a whole flat speed change.")
			return rows
		rows.append(TypedStatContribution.create(&"boss_enrage", StatRegistry.MOVE_SPEED,
			StatRegistry.FLAT, int(speed_delta)))
	return rows


static func _normal_weapon_action(family: StringName) -> ActionDef:
	var normal := ActionDef.new()
	normal.action_id = StringName("w1_%s_normal" % family)
	normal.origin_family_id = family
	normal.cooldown_group = _BASE_NORMAL_LANE
	normal.range_units = 30.0
	normal.windup_ticks = 12
	normal.recovery_ticks = 18
	normal.cooldown_ticks = 30
	if family == &"wand":
		normal.delivery_kind = ActionDef.PROJECTILE
		normal.damage_channel = DamageRequest.MAGIC
		normal.speed_channel = StatRegistry.CAST_SPEED
		normal.range_units = 300.0
		normal.projectile_speed_units_s = 300.0
		normal.projectile_hit_radius = 8.0
		normal.projectile_guidance = ActionDef.TRACK_LOCKED_TARGET
		# A range-tolerant shot just past 300 can ceil to 61 ticks.
		normal.projectile_expiry_ticks = 61
	else:
		normal.cancel_windows = [Vector2i(5, 6), Vector2i(15, 16)]
		normal.cancel_successors = [ActionDef.NO_SUCCESSOR]
	return normal


static func _attack_stat(family: StringName) -> StringName:
	return StatRegistry.MAGIC_ATK if family == &"wand" else StatRegistry.PHYSICAL_ATK


static func _neutral_speeds(base: StatBlock) -> void:
	base.attack_speed = StatRegistry.BPS
	base.cast_speed = StatRegistry.BPS
	base.projectile_speed = StatRegistry.BPS
