class_name ConditionalSkillEffect
extends RefCounted
## One conditional passive from a skill or equipped weapon. Input state belongs to the caller's
## current action start or contact. Evaluation has no clock, writes or side effects.

enum Kind { MISSING_HP_ATTACK_SPEED, TARGET_MIN_DISTANCE, TARGET_ANY_STATUS, TARGET_MAX_HP, TARGET_LARGE_OR_BOSS, TARGET_REAR, NORMAL_CHAIN_SPEED, LOW_HP_RECOVERY, NORMAL_STUN, FULL_HP_PHYSICAL_ATTACK, LIFE_STEAL }

var source_id: StringName = &""
var kind: Kind
var value_bps: int
var threshold_bps: int
var normal_count: int
var stun_ticks: int
var distance_units: float
var status_ids: Array[StringName] = []


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source := String(source_id)
	if source_id == &"":
		result.add(ValidationResult.CODE_EMPTY_ID, source, "source_id", "Skill source is required.")
	if kind != Kind.NORMAL_STUN and (normal_count != 0 or stun_ticks != 0 or value_bps <= 0 or value_bps > StatRegistry.MAX_PERCENT_BPS):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "value_bps", "Bonus outside basis-point bounds.")
	var valid_shape := false
	match kind:
		Kind.NORMAL_STUN:
			valid_shape = normal_count > 0 and normal_count <= 60 and stun_ticks > 0 and stun_ticks <= 60 \
				and value_bps == 0 and threshold_bps == 0 and distance_units == 0.0 and status_ids.is_empty()
		Kind.TARGET_LARGE_OR_BOSS, Kind.TARGET_REAR, Kind.NORMAL_CHAIN_SPEED, Kind.FULL_HP_PHYSICAL_ATTACK:
			valid_shape = threshold_bps == 0 and distance_units == 0.0 and status_ids.is_empty()
		Kind.LIFE_STEAL:
			valid_shape = value_bps <= StatRegistry.BPS and threshold_bps == 0 and distance_units == 0.0 and status_ids.is_empty()
		Kind.MISSING_HP_ATTACK_SPEED, Kind.TARGET_MAX_HP, Kind.LOW_HP_RECOVERY:
			valid_shape = threshold_bps > 0 and threshold_bps <= StatRegistry.BPS and distance_units == 0.0 and status_ids.is_empty()
		Kind.TARGET_MIN_DISTANCE:
			valid_shape = (is_finite(distance_units) and distance_units > 0.0
				and threshold_bps == 0 and status_ids.is_empty())
		Kind.TARGET_ANY_STATUS:
			var seen: Dictionary[StringName, bool] = {}
			for status: StringName in status_ids:
				if not StatusDef.IDS.has(status) or seen.has(status):
					result.add(ValidationResult.CODE_UNKNOWN_KIND, source, "status_ids", "Unknown or repeated status.")
				seen[status] = true
			valid_shape = not status_ids.is_empty() and distance_units == 0.0 and threshold_bps == 0
	if not valid_shape:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "condition", "Condition fields do not match the condition kind.")
	return result


func duplicate_effect() -> ConditionalSkillEffect:
	var copy := ConditionalSkillEffect.new()
	copy.source_id = source_id
	copy.normal_count = normal_count
	copy.stun_ticks = stun_ticks
	copy.kind = kind
	copy.value_bps = value_bps
	copy.threshold_bps = threshold_bps
	copy.distance_units = distance_units
	copy.status_ids = status_ids.duplicate()
	copy.status_ids.make_read_only()
	return copy


## Whole missing-HP steps and execute boundaries use the exact integer ratio.
@warning_ignore("integer_division")
func bonus_bps(source: ActorCombatState, target: ActorCombatState = null,
		distance_squared: float = 0.0, statuses: ActorStatuses = null, tick: int = 0,
		large_or_boss: bool = false, rear: bool = false) -> int:
	match kind:
		Kind.TARGET_REAR:
			return value_bps if rear else 0
		Kind.TARGET_LARGE_OR_BOSS:
			return value_bps if large_or_boss else 0
		Kind.MISSING_HP_ATTACK_SPEED:
			var max_hp := source.max_hp()
			var steps := (max_hp - source.hp()) * StatRegistry.BPS / (max_hp * threshold_bps)
			return mini(steps, 10) * value_bps
		Kind.TARGET_MIN_DISTANCE:
			if distance_squared >= distance_units * distance_units:
				return value_bps
		Kind.TARGET_ANY_STATUS:
			if statuses != null:
				for status: StringName in status_ids:
					if statuses.expires_tick(status) >= tick:
						return value_bps
		Kind.TARGET_MAX_HP:
			if target.hp() * StatRegistry.BPS <= target.max_hp() * threshold_bps:
				return value_bps
	return 0
