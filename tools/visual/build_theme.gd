extends SceneTree
## Regenerates assets/ui/theme/void_theme.tres from VoidTokens (V00-T03, extended by V06/V08/V11).
## Run: godot --headless --path . -s res://tools/visual/build_theme.gd
## Type variations (PrimaryButton, CardButton, HudButton, HeadingLabel, HpBar ...) keep every screen
## token-driven: widgets name a variation instead of carrying local colours.

const OUT := "res://assets/ui/theme/void_theme.tres"
## Pressed gold: darker than GOLD yet still 4.5:1 under INK_ON_GOLD/black text (GOLD_DEEP is not).
const PRIMARY_PRESSED := Color("b38c47")


func _init() -> void:
	var theme := Theme.new()
	theme.default_font_size = VoidTokens.FONT_BODY
	theme.set_color("font_color", "Label", VoidTokens.INK)

	_buttons(theme)
	_labels(theme)
	_decision_roles(theme)
	_panels(theme)
	_bars(theme)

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


func _buttons(theme: Theme) -> void:
	for control: String in ["Button", "CheckButton", "OptionButton"]:
		_button_states(theme, control, VoidTokens.PANEL_RAISED, VoidTokens.PANEL_HOVER, VoidTokens.PANEL_PRESSED, VoidTokens.PANEL_DISABLED, VoidTokens.PANEL_EDGE, 1, VoidTokens.INK, Color.WHITE, VoidTokens.INK_DISABLED, VoidTokens.RADIUS_CONTROL, Vector2(14, 8))
		theme.set_font_size("font_size", control, VoidTokens.FONT_BODY)
	theme.set_constant("h_separation", "Button", 10)
	theme.set_color("icon_normal_color", "Button", VoidTokens.INK)
	theme.set_color("icon_hover_color", "Button", Color.WHITE)
	theme.set_color("icon_disabled_color", "Button", VoidTokens.INK_DISABLED)

	# Primary call to action: one per screen.
	theme.set_type_variation("PrimaryButton", "Button")
	_button_states(theme, "PrimaryButton", VoidTokens.GOLD, VoidTokens.GOLD_BRIGHT, PRIMARY_PRESSED, Color("2a2a26"), VoidTokens.GOLD_DEEP, 1, VoidTokens.INK_ON_GOLD, Color.BLACK, Color("8a826c"), VoidTokens.RADIUS_CONTROL, Vector2(24, 10))
	theme.set_color("icon_normal_color", "PrimaryButton", VoidTokens.INK_ON_GOLD)
	theme.set_color("icon_hover_color", "PrimaryButton", Color.BLACK)
	theme.set_font_size("font_size", "PrimaryButton", 24)

	# Current choice among peers; the gold border plus a check mark in its caption, never colour alone.
	theme.set_type_variation("SelectedButton", "Button")
	_button_states(theme, "SelectedButton", Color("2b3646"), VoidTokens.PANEL_HOVER, VoidTokens.PANEL_PRESSED, VoidTokens.PANEL_DISABLED, VoidTokens.GOLD, 2, Color.WHITE, Color.WHITE, VoidTokens.INK_DISABLED, VoidTokens.RADIUS_CONTROL, Vector2(14, 8))

	# Large selectable cards. Content lives in child nodes; the Button caption sits in the margin gap.
	_card_family(theme, "CardButton", Vector4(24, 134, 18, 14))
	_card_family(theme, "ClassCardButton", Vector4(172, 10, 16, 10))

	# Compact run controls in the combat HUD.
	theme.set_type_variation("HudButton", "Button")
	_button_states(theme, "HudButton", VoidTokens.PANEL_RAISED, VoidTokens.PANEL_HOVER, VoidTokens.PANEL_PRESSED, VoidTokens.PANEL_DISABLED, VoidTokens.PANEL_EDGE, 1, VoidTokens.INK, Color.WHITE, VoidTokens.INK_DISABLED, VoidTokens.RADIUS_CONTROL, Vector2(14, 6))
	theme.set_font_size("font_size", "HudButton", 17)


func _labels(theme: Theme) -> void:
	_label_variation(theme, "HeadingLabel", VoidTokens.INK, VoidTokens.FONT_HEADING)
	_label_variation(theme, "EyebrowLabel", VoidTokens.GOLD, VoidTokens.FONT_SMALL)
	_label_variation(theme, "BodyLabel", VoidTokens.INK, VoidTokens.FONT_BODY)
	_label_variation(theme, "MutedLabel", VoidTokens.INK_MUTED, VoidTokens.FONT_SMALL)
	_label_variation(theme, "ValueLabel", VoidTokens.INK, VoidTokens.FONT_BODY)
	_label_variation(theme, "BossLabel", VoidTokens.DANGER, VoidTokens.FONT_BODY)
	_label_variation(theme, "ChipLabel", VoidTokens.INK, VoidTokens.FONT_MIN)
	_label_variation(theme, "TitleLabel", VoidTokens.GOLD_BRIGHT, VoidTokens.FONT_TITLE)
	theme.set_color("font_outline_color", "TitleLabel", VoidTokens.OUTLINE)
	theme.set_constant("outline_size", "TitleLabel", 8)
	theme.set_color("font_shadow_color", "TitleLabel", Color(0.0, 0.0, 0.0, 0.55))
	theme.set_constant("shadow_offset_y", "TitleLabel", 4)


## Opt-in decision roles. Existing widgets and fallback font sizes stay untouched.
func _decision_roles(theme: Theme) -> void:
	_label_variation(theme, "DecisionHeading", VoidTokens.INK, VoidTokens.FONT_UI_HEADING)
	_label_variation(theme, "DecisionBody", VoidTokens.INK, VoidTokens.FONT_UI_BODY)
	_label_variation(theme, "DecisionCaption", VoidTokens.INK_MUTED, VoidTokens.FONT_UI_CAPTION)
	_label_variation(theme, "ItemName", VoidTokens.INK, VoidTokens.FONT_ITEM_NAME)
	_label_variation(theme, "ItemScore", VoidTokens.INK, VoidTokens.FONT_ITEM_SCORE)
	_label_variation(theme, "StatValue", VoidTokens.INK, VoidTokens.FONT_STAT_VALUE)
	_label_variation(theme, "StatDeltaGain", VoidTokens.HP_GOOD, VoidTokens.FONT_STAT_DELTA)
	_label_variation(theme, "StatDeltaLoss", VoidTokens.DANGER, VoidTokens.FONT_STAT_DELTA)
	_label_variation(theme, "StatDeltaNeutral", VoidTokens.INK_MUTED, VoidTokens.FONT_STAT_DELTA)
	# Reuse the existing Button colours, state surfaces and external focus ring.
	# Apply the explicit UI_ACTION_HEIGHT minimum in the opting-in control.
	theme.set_type_variation("DecisionAction", "Button")
	theme.set_font_size("font_size", "DecisionAction", VoidTokens.FONT_UI_ACTION)


func _panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "PanelContainer", _box(VoidTokens.PANEL, VoidTokens.RADIUS_PANEL, VoidTokens.PANEL_EDGE, 1, Vector2(14, 8)))
	theme.set_type_variation("Chip", "PanelContainer")
	theme.set_stylebox("panel", "Chip", _box(VoidTokens.PANEL_RAISED, 12, VoidTokens.PANEL_EDGE, 1, Vector2(10, 3)))
	theme.set_type_variation("ChipGold", "PanelContainer")
	theme.set_stylebox("panel", "ChipGold", _box(Color("2a2414"), 12, VoidTokens.GOLD_DEEP, 1, Vector2(10, 3)))
	theme.set_type_variation("ChipDanger", "PanelContainer")
	theme.set_stylebox("panel", "ChipDanger", _box(Color("2e1c18"), 12, VoidTokens.DANGER, 1, Vector2(10, 3)))
	theme.set_type_variation("Toast", "PanelContainer")
	theme.set_stylebox("panel", "Toast", _box(Color(0.066, 0.09, 0.125, 0.86), 10, VoidTokens.PANEL_EDGE, 1, Vector2(16, 6)))


func _bars(theme: Theme) -> void:
	theme.set_stylebox("background", "ProgressBar", _box(Color("070a0e"), 6, VoidTokens.PANEL_EDGE, 1, Vector2.ZERO))
	theme.set_stylebox("fill", "ProgressBar", _box(VoidTokens.GOLD, 6, VoidTokens.GOLD, 0, Vector2.ZERO))
	var fills: Dictionary = {
		"HpBar": VoidTokens.HP_GOOD, "ExpBar": VoidTokens.EXP_BLUE,
		"BossBar": VoidTokens.DANGER, "EnrageBar": VoidTokens.ENEMY_ENRAGED,
	}
	for variation: String in fills:
		theme.set_type_variation(variation, "ProgressBar")
		theme.set_stylebox("background", variation, _box(Color("070a0e"), 6, VoidTokens.PANEL_EDGE, 1, Vector2.ZERO))
		theme.set_stylebox("fill", variation, _box(fills[variation], 6, fills[variation], 0, Vector2.ZERO))


func _label_variation(theme: Theme, variation: String, color: Color, size: int) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_color("font_color", variation, color)
	theme.set_font_size("font_size", variation, size)


func _button_states(theme: Theme, type_name: String, normal: Color, hover: Color, pressed: Color, disabled: Color, edge: Color, edge_width: int, ink: Color, ink_hover: Color, ink_disabled: Color, radius: int, margin: Vector2) -> void:
	theme.set_stylebox("normal", type_name, _box(normal, radius, edge, edge_width, margin))
	theme.set_stylebox("hover", type_name, _box(hover, radius, edge if edge_width > 1 else VoidTokens.GOLD_DEEP, maxi(edge_width, 1), margin))
	theme.set_stylebox("pressed", type_name, _box(pressed, radius, edge, edge_width, margin))
	theme.set_stylebox("disabled", type_name, _box(disabled, radius, VoidTokens.PANEL_EDGE, 1, margin))
	theme.set_stylebox("focus", type_name, _outline(Color.WHITE, radius))
	theme.set_color("font_color", type_name, ink)
	theme.set_color("font_hover_color", type_name, ink_hover)
	theme.set_color("font_pressed_color", type_name, ink_hover)
	theme.set_color("font_focus_color", type_name, ink_hover)
	theme.set_color("font_disabled_color", type_name, ink_disabled)


func _box(color: Color, radius: int, edge: Color, edge_width: int, margin: Vector2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(edge_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	return box


## Focus ring drawn outside the control so it stays visible on gold and on dark surfaces alike.
func _outline(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	box.border_color = color
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius + 3)
	box.set_expand_margin_all(3)
	return box


func _card_family(theme: Theme, name: String, margin: Vector4) -> void:
	var selected: String = "Selected" + name
	for variation: String in [name, selected]:
		theme.set_type_variation(variation, "Button")
		var is_selected: bool = variation == selected
		var base: Color = Color("1b2431") if is_selected else VoidTokens.PANEL
		var edge: Color = VoidTokens.GOLD if is_selected else VoidTokens.PANEL_EDGE
		var ink: Color = VoidTokens.GOLD_BRIGHT if is_selected else VoidTokens.INK_MUTED
		_button_states(theme, variation, base, VoidTokens.PANEL_RAISED, VoidTokens.PANEL_PRESSED, Color(0.05, 0.065, 0.09, 0.92), edge, 2 if is_selected else 1, ink, VoidTokens.INK, VoidTokens.INK_MUTED, VoidTokens.RADIUS_PANEL, Vector2.ZERO)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var box: StyleBoxFlat = theme.get_stylebox(state, variation)
			box.content_margin_left = margin.x
			box.content_margin_top = margin.y
			box.content_margin_right = margin.z
			box.content_margin_bottom = margin.w
		theme.set_font_size("font_size", variation, VoidTokens.FONT_SMALL)
