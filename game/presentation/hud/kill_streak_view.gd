## V101-D119: a small line under the wallet that changes only at multiples of 25.
extends Label
const STEP: int = 25

var _pulse: Tween


func _ready() -> void:
	name = "KillStreak"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL)
	add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
	add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.10))
	add_theme_constant_override("outline_size", 5)


## `milestone` is the model's sound cue; the line pulses when a new multiple is reached.
func show_count(count: int, _milestone: bool = false, reduced: bool = false) -> void:
	visible = count >= STEP
	if not visible:
		if _pulse != null:
			_pulse.kill()
		self_modulate = Color.WHITE
		return
	var reached := count % STEP == 0
	@warning_ignore("integer_division")
	var step := count / STEP * STEP
	text = ("%d KILL STREAK!" if reached else "%d KILL STREAK") % step
	if reached and not reduced:
		if _pulse != null:
			_pulse.kill()
		self_modulate = Color(1.30, 1.28, 1.17)
		_pulse = create_tween()
		_pulse.tween_property(self, "self_modulate", Color.WHITE, 0.32)
