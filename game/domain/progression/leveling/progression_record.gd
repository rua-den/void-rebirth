class_name ProgressionRecord
extends RefCounted
## Per-character level and EXP: plain data owned by F12 and persisted by F13 (D07 `level`,
## `exp`). `exp` is progress inside the current level; it is 0 at max level.

## V2's explicit fixed-point denomination; stock V1 still uses whole points.
const POINTS_X100_SCALE: int = 100

var level: int = 1
var exp_points: int = 0


static func create(p_level: int, p_exp_points: int) -> ProgressionRecord:
	var record := ProgressionRecord.new()
	record.level = p_level
	record.exp_points = p_exp_points
	return record


static func new_character() -> ProgressionRecord:
	return ProgressionRecord.create(1, 0)


func duplicate_record() -> ProgressionRecord:
	return ProgressionRecord.create(level, exp_points)


func to_dict() -> Dictionary:
	return {"level": level, "exp": exp_points}


## Rejects missing/non-int fields and values invalid for the table; returns null on failure.
static func from_dict(data: Dictionary, table: LevelingTable, diagnostics: ValidationResult) -> ProgressionRecord:
	for field: String in ["level", "exp"]:
		if not data.has(field) or typeof(data[field]) not in [TYPE_INT, TYPE_FLOAT]:
			diagnostics.add(ValidationResult.CODE_NULL_VALUE, "progression", field, "Missing or non-numeric.")
			return null
		if typeof(data[field]) == TYPE_FLOAT and not is_equal_approx(data[field], roundf(data[field])):
			diagnostics.add(ValidationResult.CODE_NOT_FINITE, "progression", field, "Must be a whole number.")
			return null
	var record: ProgressionRecord = ProgressionRecord.create(int(data["level"]), int(data["exp"]))
	var issues: ValidationResult = record.validate(table)
	if not issues.is_valid():
		diagnostics.merge(issues)
		return null
	return record


func validate(table: LevelingTable) -> ValidationResult:
	var result := ValidationResult.new()
	if level < 1 or level > table.max_level:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "progression", "level", "Level outside 1..max_level.")
		return result
	if exp_points < 0:
		result.add(ValidationResult.CODE_NEGATIVE, "progression", "exp", "EXP must be >= 0.")
	elif level == table.max_level and exp_points != 0:
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "progression", "exp", "EXP must be 0 at max level.")
	elif level < table.max_level and exp_points >= table.exp_to_next(level):
		result.add(ValidationResult.CODE_OUT_OF_RANGE, "progression", "exp", "EXP must be below exp_to_next.")
	return result
