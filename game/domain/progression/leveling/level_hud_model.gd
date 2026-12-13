class_name LevelHudModel
extends RefCounted
## Read model for the HUD (D10): level and EXP progress. At max level exp_to_next is 0 and
## progress_pct is 100.

var level: int = 1
var exp_points: int = 0
var exp_to_next: int = 0
var progress_pct: int = 0
var at_max_level: bool = false


@warning_ignore("integer_division")
static func from_record(record: ProgressionRecord, table: LevelingTable) -> LevelHudModel:
	var model := LevelHudModel.new()
	model.level = record.level
	model.exp_points = record.exp_points
	if record.level >= table.max_level:
		model.at_max_level = true
		model.progress_pct = 100
		return model
	model.exp_to_next = table.exp_to_next(record.level)
	model.progress_pct = record.exp_points * 100 / model.exp_to_next
	return model
