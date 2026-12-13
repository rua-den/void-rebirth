extends Control
## Segmented wave track. Drawing only: the HUD pushes values in with `set_progress`; the control
## redraws when they change and never rebuilds children.

var _total: int = 30
var _wave: int = 1
var _farm: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0.0, 14.0)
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
	var gap: float = 3.0
	var width: float = (size.x - gap * float(_total - 1)) / float(_total)
	for index: int in range(_total):
		var color: Color = Color("1b2230")
		var wave_number: int = index + 1
		if _farm:
			color = VoidTokens.GOLD_DEEP
		elif wave_number < _wave:
			color = VoidTokens.GOLD
		elif wave_number == _wave:
			color = VoidTokens.GOLD_BRIGHT
		var rect := Rect2(float(index) * (width + gap), 0.0, width, size.y)
		draw_rect(rect, color)
		if not _farm and wave_number == _wave:
			draw_rect(Rect2(rect.position + Vector2(0.0, -3.0), Vector2(rect.size.x, 3.0)), Color(VoidTokens.GOLD_BRIGHT, 0.6))
