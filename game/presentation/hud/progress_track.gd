extends Control
## Segmented wave track. Drawing only: the HUD pushes values in with `set_progress`; the control
## redraws when they change and never rebuilds children. The final segment is the Foundation Boss
## and reads as a dim crimson until it becomes the current wave.

const Style = preload("res://game/presentation/hud/hud_style.gd")
const GAP: float = 3.0
const COMPLETED := Color("a98a53")
const CURRENT := Color("ffdf97")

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
	# Round boundaries independently to keep a consistent gap on compact displays.
	var stride := (size.x + GAP) / _total
	var inset := 2.0
	for index: int in _total:
		var current := index + 1 == _wave and not _farm
		var color := Style.TRACK_EMPTY
		if _farm:
			color = VoidTokens.GOLD_DEEP
		elif current:
			color = CURRENT
		elif index + 1 < _wave:
			color = COMPLETED
		elif index + 1 == _total:
			color = Style.TRACK_BOSS
		var left := roundf(index * stride)
		var right := roundf((index + 1) * stride) - GAP
		var segment := Rect2(left, 0, right - left, size.y)
		if current:
			draw_rect(segment, color)
			# Distinguish the current wave by shape as well as colour.
			var tip := Vector2(segment.get_center().x, -2)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -5), tip + Vector2(5, -5)]), CURRENT)
		else:
			draw_rect(segment.grow_individual(0, -inset, 0, -inset), color)
