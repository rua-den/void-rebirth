class_name LevelingTable
extends RefCounted
## Data-defined thresholds and enemy EXP values (D10/D08). Immutable by convention: build once,
## validate(), share read-only. Authored values come from game/content/progression.

const CODE_UNKNOWN_ENEMY: StringName = &"unknown_enemy"
const CODE_BAD_THRESHOLD: StringName = &"bad_threshold"

var label: StringName = &""
var max_level: int = 1
var threshold_constant: int = 0
var threshold_linear: int = 0
var threshold_quadratic: int = 0
var exp_scale_pct_per_wave: int = 0
var base_exp: Dictionary = {}  # StringName -> int
var boss_exp: Dictionary = {}  # StringName -> int


static func create(
	p_label: StringName,
	p_max_level: int,
	p_constant: int,
	p_linear: int,
	p_quadratic: int,
	p_scale_per_wave: int,
	p_base_exp: Dictionary,
	p_boss_exp: Dictionary
) -> LevelingTable:
	var table := LevelingTable.new()
	table.label = p_label
	table.max_level = p_max_level
	table.threshold_constant = p_constant
	table.threshold_linear = p_linear
	table.threshold_quadratic = p_quadratic
	table.exp_scale_pct_per_wave = p_scale_per_wave
	table.base_exp = p_base_exp.duplicate(true)
	table.boss_exp = p_boss_exp.duplicate(true)
	return table


## EXP needed to leave `level`. Returns -1 when the level is outside 1..max_level-1 (the cap
## level has no threshold: exp is held at 0 there). V101-D90: flat above the curve's last level.
func exp_to_next(level: int) -> int:
	if level < 1 or level >= max_level:
		return -1
	var step := mini(level, RankRules.XP_CURVE_FLAT_LEVEL)
	return threshold_constant + threshold_linear * step + threshold_quadratic * step * step


func is_boss(enemy_id: StringName) -> bool:
	return boss_exp.has(enemy_id)


func has_enemy(enemy_id: StringName) -> bool:
	return base_exp.has(enemy_id) or boss_exp.has(enemy_id)


func validate() -> ValidationResult:
	var result := ValidationResult.new()
	var source: String = String(label)
	if max_level < 1:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "max_level", "max_level must be >= 1.")
	if threshold_constant < 0 or threshold_linear < 0 or threshold_quadratic < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source, "thresholds", "Coefficients must be >= 0.")
	if exp_scale_pct_per_wave < 0:
		result.add(ValidationResult.CODE_NEGATIVE, source, "exp_scale_pct_per_wave", "Must be >= 0.")
	if max_level >= 1 and max_level <= 1000 and threshold_constant >= 0 and threshold_linear >= 0 \
			and threshold_quadratic >= 0:
		var previous: int = 0
		for level: int in range(1, max_level):
			var need: int = exp_to_next(level)
			if need <= 0:
				result.add(CODE_BAD_THRESHOLD, source, "thresholds[%d]" % level, "Threshold must be > 0.")
			elif need <= previous and level <= RankRules.XP_CURVE_FLAT_LEVEL:
				result.add(
					CODE_BAD_THRESHOLD, source, "thresholds[%d]" % level, "Thresholds must strictly increase."
				)
			previous = need
	elif max_level > 1000:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, source, "max_level", "max_level must be <= 1000.")
	for enemy_id: StringName in base_exp.keys():
		if boss_exp.has(enemy_id):
			result.add(ValidationResult.CODE_DUPLICATE_ID, source, "enemies.%s" % enemy_id, "Both base and boss.")
		if typeof(base_exp[enemy_id]) != TYPE_INT or int(base_exp[enemy_id]) < 0:
			result.add(ValidationResult.CODE_NEGATIVE, source, "base_exp.%s" % enemy_id, "Must be an int >= 0.")
	for enemy_id: StringName in boss_exp.keys():
		if typeof(boss_exp[enemy_id]) != TYPE_INT or int(boss_exp[enemy_id]) < 0:
			result.add(ValidationResult.CODE_NEGATIVE, source, "boss_exp.%s" % enemy_id, "Must be an int >= 0.")
	return result
