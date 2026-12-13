extends RefCounted
## Shared visual widget factory; owns only local control styling and button naming.
const _ACCENT := VoidTokens.GOLD
const _ACCENT_DEEP := VoidTokens.GOLD_DEEP
const _INK := VoidTokens.INK
const _MUTED := VoidTokens.INK_MUTED
const _PANEL := VoidTokens.PANEL
const _EDGE := VoidTokens.PANEL_EDGE
const _DANGER := VoidTokens.DANGER
const _GOOD := VoidTokens.HP_GOOD

## The shell targets 1920x1080; authored label sizes are 1080p-relative design sizes scaled once here.
const FONT_SCALE: float = 1.3
const BUTTON_FONT_SIZE: int = 18
## Distance the panel surface extends past its layout rectangle on each side. The layout rectangle is
## the content box, so children are inset from the visible edge by this amount.
const PANEL_BLEED := Vector2(22.0, 16.0)

class SurfaceStack extends VBoxContainer:
	var surface: StyleBoxFlat
	func _draw() -> void:
		if surface != null:
			draw_style_box(surface, Rect2(-PANEL_BLEED, size + PANEL_BLEED * 2.0))

var _button_serial: int = 0


func reset() -> void:
	_button_serial = 0


func _panel() -> VBoxContainer:
	var panel := SurfaceStack.new()
	var surface := _stylebox(_PANEL, 14)
	surface.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	surface.shadow_size = 10
	panel.surface = surface
	panel.add_theme_constant_override("separation", 12)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return panel


## `primary` marks the single main action of a screen.
func _button(caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	_button_serial += 1
	button.name = "ActionButton_%03d" % _button_serial
	button.text = caption
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	if primary:
		button.add_theme_color_override("font_color", Color("1b1408"))
		button.add_theme_color_override("font_hover_color", Color("000000"))
		button.add_theme_color_override("font_pressed_color", Color("000000"))
		button.add_theme_color_override("font_disabled_color", Color("5b5545"))
		button.add_theme_stylebox_override("normal", _stylebox(_ACCENT, 8))
		button.add_theme_stylebox_override("hover", _stylebox(Color("e6c27c"), 8))
		button.add_theme_stylebox_override("pressed", _stylebox(_ACCENT_DEEP, 8))
		button.add_theme_stylebox_override("disabled", _stylebox(Color("2a2a26"), 8))
	else:
		button.add_theme_color_override("font_color", _INK)
		button.add_theme_color_override("font_hover_color", Color("ffffff"))
		button.add_theme_color_override("font_disabled_color", Color("69727f"))
		button.add_theme_stylebox_override("normal", _stylebox(Color("212b38"), 8))
		button.add_theme_stylebox_override("hover", _stylebox(Color("364353"), 8))
		button.add_theme_stylebox_override("pressed", _stylebox(Color("47556a"), 8))
		button.add_theme_stylebox_override("disabled", _stylebox(Color("151b23"), 8))
	button.add_theme_stylebox_override("focus", _outline(Color("ffffff"), 8))
	button.pressed.connect(action)
	return button


## Marks a choice button as the current selection without changing its behavior.
func mark_selected(button: Button) -> void:
	var chosen := _stylebox(Color("2b3646"), 8)
	chosen.border_color = _ACCENT
	chosen.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", chosen)
	button.add_theme_color_override("font_color", Color("ffffff"))


func _label(caption: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", roundi(size * FONT_SCALE))
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _wrapped_label(caption: String, size: int, color: Color, width: float) -> Label:
	var label := _label(caption, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	return label


func _divider() -> HSeparator:
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color(1.0, 1.0, 1.0, 0.08)
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	return line


func _bar(fraction: float, color: Color, height: float = 16.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = height
	bar.max_value = 1.0
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _stylebox(Color("070a0e"), 6))
	bar.add_theme_stylebox_override("fill", _stylebox(color, 6))
	return bar


func _stylebox(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = _EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box


func _outline(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	return box


## Turns an authored identifier such as `bone_charm` into display text `Bone Charm`.
static func humanize(identifier: String) -> String:
	var words: PackedStringArray = identifier.replace("-", "_").split("_", false)
	var shown: PackedStringArray = []
	for word: String in words:
		shown.append(word.capitalize())
	return " ".join(shown)


## Rewrites identifier-shaped tokens (lowercase words joined by underscores) inside a sentence.
static func humanize_message(message: String) -> String:
	var pattern := RegEx.new()
	pattern.compile("[A-Za-z0-9]+(?:_[A-Za-z0-9]+)+")
	var result: String = message
	var matches: Array[RegExMatch] = pattern.search_all(message)
	matches.reverse()
	for found: RegExMatch in matches:
		result = result.substr(0, found.get_start()) + humanize(found.get_string()) + result.substr(found.get_end())
	return result
