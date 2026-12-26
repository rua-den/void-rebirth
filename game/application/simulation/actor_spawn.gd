class_name ActorSpawn
extends RefCounted
## Everything the host needs to register one actor. Numbers come from data (F02 stat tables and
## FixtureCombatTables, or later authored content); the host embeds none.

var profile: ClassStatProfile
var level: int = 1
var contributions: Array[StatContribution] = []
## Trusted typed-attempt composition only; intent payloads never contain definitions.
var typed_contributions: Array[TypedStatContribution] = []
## Ranked conditional passives from the committed skill loadout.
var conditional_effects: Array[ConditionalSkillEffect] = []
## Typed enemy rows that survive every later stat replacement (elite modifiers).
var persistent_contributions: Array[TypedStatContribution] = []
## Presentation tag of a promoted enemy; no combat rule reads it.
var lifesteal_bps: int = 0
var death_action: ActionDef
var elite_affix: StringName = &""
## Opt-in only from trusted typed player composition, paired with contributions.
var effective_primary: EffectivePrimarySnapshot
## Explicit trusted W2 typed-PvE opt-in, never a command or item payload.
var w2_mastery: W2MasteryCombatStamp
## Fixed typed PvE critical chance, supplied by trusted player composition.
var critical_chance_bps: int = 0
var action_definitions: Array[ActionDef] = []
var normal_action_id: StringName = &""
## A typed, stationary support enemy has no normal or active attack binding.
var passive_enemy: bool = false
var team: Combatant.Team = Combatant.Team.ENEMY
var definition_id: StringName = &""
var character_id: StringName = ActorSnapshot.NO_CHARACTER
var position: Vector2 = Vector2.ZERO
var radius: float = 0.0
var move_speed: float = 0.0
var attack_range: float = 0.0
var attack_interval_ticks: int = 1
var frontal_reduction_bps: int = 0
var frontal_arc_degrees: float = 0.0
var frontal_arc_inclusive: bool = true
## Facing turn limit; 0 keeps the immediate (unlimited) turn.
var turn_rate_degrees_per_second: float = 0.0


## Builds a spawn from the D08 fixture rows (stat table + body/attack row). Null for an
## unknown id.
static func from_fixture(
	profile_id: StringName, p_team: Combatant.Team, p_position: Vector2, p_level: int = 1
) -> ActorSpawn:
	if not FixtureStatTables.has_profile(profile_id) or not FixtureCombatTables.has_row(profile_id):
		return null
	var spawn := ActorSpawn.new()
	spawn.profile = FixtureStatTables.profile(profile_id)
	spawn.level = p_level
	spawn.team = p_team
	spawn.definition_id = profile_id
	spawn.position = p_position
	spawn.radius = FixtureCombatTables.radius(profile_id)
	spawn.move_speed = FixtureCombatTables.move_speed(profile_id)
	spawn.attack_range = FixtureCombatTables.attack_range(profile_id)
	spawn.attack_interval_ticks = FixtureCombatTables.attack_interval_ticks(profile_id)
	return spawn


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	if definition_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, "actor_spawn", "definition_id", "Definition id must be nonempty.")
	if not position.is_finite():
		result.add(ValidationResult.CODE_NOT_FINITE, "actor_spawn", "position", "Position must be finite.")
	for entry: Array in [["radius", radius], ["move_speed", move_speed], ["attack_range", attack_range],
			["turn_rate_degrees_per_second", turn_rate_degrees_per_second]]:
		var value: float = entry[1]
		if not is_finite(value):
			result.add(ValidationResult.CODE_NOT_FINITE, "actor_spawn", entry[0], "Must be finite.")
		elif value < 0.0:
			result.add(ValidationResult.CODE_NEGATIVE, "actor_spawn", entry[0], "Must be nonnegative.")
	if passive_enemy and (team != Combatant.Team.ENEMY or move_speed != 0.0 or attack_range != 0.0
			or not action_definitions.is_empty() or normal_action_id != &""):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "actor_spawn", "passive_enemy", "Passive enemies are stationary and have no actions.")
	if effective_primary != null:
		result.merge(effective_primary.validate())
	var seen_effects: Dictionary[StringName, bool] = {}
	for effect: ConditionalSkillEffect in conditional_effects:
		if effect == null:
			result.add(ValidationResult.CODE_NULL_VALUE, "actor_spawn", "conditional_effects", "Missing passive effect.")
			continue
		result.merge(effect.validate())
		if seen_effects.has(effect.source_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, "actor_spawn", "conditional_effects", "Repeated passive source.")
		seen_effects[effect.source_id] = true
	if w2_mastery != null and (team != Combatant.Team.PLAYER or not w2_mastery.valid_for(effective_primary, level)):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "actor_spawn", "w2_mastery",
			"Mastery requires a typed player and the exact capped effective-primary family.")
	if critical_chance_bps != 0 and (team != Combatant.Team.PLAYER or critical_chance_bps != 1000):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "actor_spawn", "critical_chance_bps",
			"Only the fixed player critical chance is supported.")
	if attack_interval_ticks < 1:
		result.add(ValidationResult.CODE_NOT_POSITIVE, "actor_spawn", "attack_interval_ticks", "Must be >= 1 tick.")
	result.merge(FrontalDamageReduction.validate(frontal_reduction_bps, frontal_arc_degrees, frontal_arc_inclusive))
	return result
