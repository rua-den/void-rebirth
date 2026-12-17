extends PanelContainer
## Standalone read-only panel. No requests, timers, scene hooks or focus owner.

const Model = preload("res://game/presentation/mvp/rank_progression/v101_rank_progression_status_model.gd")

@onready var _character: Label = %CharacterLine
@onready var _status: Label = %StatusLine
@onready var _foundation: Label = %FoundationLine
@onready var _reserve: Label = %ReserveLine
@onready var _release: Label = %ReleaseLine

var _copy: Model.Copy = Model.Copy.new()


func _ready() -> void:
	_paint()


func show_snapshot(model: V101RankProgressionStatusModel) -> void:
	_copy = model.copy_vi() if model != null else Model.Copy.new()
	if is_node_ready():
		_paint()


func _paint() -> void:
	_character.text = _copy.character_line
	_status.text = _copy.status_line
	_foundation.text = _copy.foundation_line
	_reserve.text = _copy.reserve_line
	_release.text = _copy.release_line
