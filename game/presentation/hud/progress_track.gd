extends Control
## Segmented wave track. Drawing only: the HUD pushes values in with `set_progress`; the control
## redraws when they change and never rebuilds children. The final segment is the Foundation Boss
## and reads as a dim crimson until it becomes the current wave.

const Style = preload("res://game/presentation/hud/hud_style.gd")
const GAP: float = 3.0
const CURRENT_CAP: Color = Color(0.902, 0.761, 0.486, 0.6)

var _total: int = 30
var _wave: int = 1
var _farm: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0.0, 12.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_progress(total: int, wave: int, farm: bool) -> void:
	var clean_total: int = maxi(1, total)
	var clean_wave: int = clampi(wave, 1, clean_total)
	if clean_total == _total and clean_wave == _wave and farm == _farm:
		return
	_total = clean_total
	_wave = clean_wave
	_farm = farm
	queue_redraw()


func segment_state() -> Dictionary:
	return {"total": _total, "wave": _wave, "farm": _farm}


func _draw() -> void:
	var width: float = (size.x - GAP * float(_total - 1)) / float(_total)
	var stride: float = width + GAP
	for index: int in range(_total):
		var wave_number: int = index + 1
		var color: Color = Style.TRACK_EMPTY
		if _farm:
			color = VoidTokens.GOLD_DEEP
		elif wave_number < _wave:
			color = VoidTokens.GOLD
		elif wave_number == _wave:
			color = VoidTokens.GOLD_BRIGHT
		elif wave_number == _total:
			color = Style.TRACK_BOSS
		var x: float = float(index) * stride
		draw_rect(Rect2(x, 0.0, width, size.y), color)
		if not _farm and wave_number == _wave:
			draw_rect(Rect2(x, -3.0, width, 3.0), CURRENT_CAP)
