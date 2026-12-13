extends SceneTree
## Regenerates assets/ui/theme/void_theme.tres from VoidTokens (V00-T03).
## Run: godot --headless --path . -s res://tools/visual/build_theme.gd

const OUT := "res://assets/ui/theme/void_theme.tres"


func _init() -> void:
	var theme := Theme.new()
	theme.default_font_size = VoidTokens.FONT_BODY
	theme.set_color("font_color", "Label", VoidTokens.INK)

	for control: String in ["Button", "CheckButton", "OptionButton"]:
		theme.set_stylebox("normal", control, _box(VoidTokens.PANEL_RAISED, VoidTokens.RADIUS_CONTROL))
		theme.set_stylebox("hover", control, _box(VoidTokens.PANEL_HOVER, VoidTokens.RADIUS_CONTROL))
		theme.set_stylebox("pressed", control, _box(VoidTokens.PANEL_PRESSED, VoidTokens.RADIUS_CONTROL))
		theme.set_stylebox("disabled", control, _box(VoidTokens.PANEL_DISABLED, VoidTokens.RADIUS_CONTROL))
		theme.set_stylebox("focus", control, _outline(Color.WHITE, VoidTokens.RADIUS_CONTROL))
		theme.set_color("font_color", control, VoidTokens.INK)
		theme.set_color("font_hover_color", control, Color.WHITE)
		theme.set_color("font_disabled_color", control, VoidTokens.INK_DISABLED)
		theme.set_font_size("font_size", control, VoidTokens.FONT_BODY)

	theme.set_stylebox("panel", "PanelContainer", _box(VoidTokens.PANEL, VoidTokens.RADIUS_PANEL))
	theme.set_stylebox("background", "ProgressBar", _box(Color("070a0e"), 6))
	theme.set_stylebox("fill", "ProgressBar", _box(VoidTokens.GOLD, 6))

	var line := StyleBoxLine.new()
	line.color = Color(1.0, 1.0, 1.0, 0.08)
	theme.set_stylebox("separator", "HSeparator", line)

	var error: int = ResourceSaver.save(theme, OUT)
	if error != OK:
		push_error("Theme save failed: %d" % error)
		quit(1)
		return
	print("THEME_WRITTEN ", OUT)
	quit(0)


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = VoidTokens.PANEL_EDGE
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
