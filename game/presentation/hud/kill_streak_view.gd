extends Label
const Model := preload("res://game/presentation/hud/kill_streak_model.gd")

var _pulse: Tween


func _ready() -> void:
	name = "KillStreak"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 23)
	add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.10))
	add_theme_constant_override("outline_size", 5)


func show_count(count: int, milestone: bool = false, reduced: bool = false) -> void:
	visible = count >= Model.SHOW_FROM
	if not visible:
		if _pulse != null:
			_pulse.kill()
		self_modulate = Color.WHITE
		return
	text = ("%d KILL STREAK!" if milestone else "%d KILL STREAK") % count
	if milestone and not reduced:
		if _pulse != null:
			_pulse.kill()
		self_modulate = Color(1.30, 1.28, 1.17)
		_pulse = create_tween()
		_pulse.tween_property(self, "self_modulate", Color.WHITE, 0.32)
