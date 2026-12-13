extends RefCounted
## Shared visual widget factory; owns only local control styling and button naming.
const _ACCENT := Color("c29a58")
const _INK := Color("e8e4dc")
const _MUTED := Color("9da6b3")
const _PANEL := Color("131a23")

class SurfaceStack extends VBoxContainer:
	var surface: StyleBoxFlat
	func _draw() -> void:
		if surface != null: draw_style_box(surface, Rect2(Vector2.ZERO, size))

var _button_serial: int = 0


func reset() -> void:
	_button_serial = 0


func _panel() -> VBoxContainer:
	var panel := SurfaceStack.new()
	panel.surface = _stylebox(_PANEL, 12)
	panel.add_theme_constant_override("separation", 12)
	panel.add_theme_constant_override("margin_left", 18)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return panel


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	_button_serial += 1
	button.name = "ActionButton_%03d" % _button_serial
	button.text = caption
	button.custom_minimum_size.y = 38
	button.add_theme_color_override("font_color", _INK)
	button.add_theme_color_override("font_hover_color", Color("ffffff"))
	button.add_theme_stylebox_override("normal", _stylebox(Color("202a36"), 6))
	button.add_theme_stylebox_override("hover", _stylebox(Color("34404d"), 6))
	button.add_theme_stylebox_override("pressed", _stylebox(Color("45505d"), 6))
	button.add_theme_stylebox_override("disabled", _stylebox(Color("161c24"), 6))
	button.pressed.connect(action)
	return button


func _label(caption: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _bar(fraction: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 16
	bar.max_value = 1.0
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _stylebox(Color("080c10"), 5))
	bar.add_theme_stylebox_override("fill", _stylebox(color, 5))
	return bar


func _stylebox(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color("394451")
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box
