extends GutTest
## Token-driven styling: the Theme exposes the shared variations and every text/surface pair passes 4.5:1.

const THEME_PATH := "res://assets/ui/theme/void_theme.tres"
const MIN_CONTRAST: float = 4.5


static func _luminance(color: Color) -> float:
	var channels: Array[float] = []
	for value: float in [color.r, color.g, color.b]:
		channels.append(value / 12.92 if value <= 0.03928 else pow((value + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


static func contrast(foreground: Color, background: Color) -> float:
	var over: Color = Color(background.r, background.g, background.b, 1.0).lerp(VoidTokens.STONE_DEEP, 1.0 - background.a) if background.a < 1.0 else background
	var hi: float = maxf(_luminance(foreground), _luminance(over))
	var lo: float = minf(_luminance(foreground), _luminance(over))
	return (hi + 0.05) / (lo + 0.05)


func _theme() -> Theme:
	return load(THEME_PATH) as Theme


func test_contrast_helper_is_calibrated() -> void:
	assert_almost_eq(contrast(Color.WHITE, Color.BLACK), 21.0, 0.01)
	assert_almost_eq(contrast(Color.WHITE, Color.WHITE), 1.0, 0.001)


func test_base_text_tokens_pass_on_the_panel() -> void:
	for pair: Array in [["INK", VoidTokens.INK], ["INK_MUTED", VoidTokens.INK_MUTED], ["GOLD", VoidTokens.GOLD], ["DANGER", VoidTokens.DANGER], ["EXP_BLUE", VoidTokens.EXP_BLUE]]:
		assert_gte(contrast(pair[1], VoidTokens.PANEL), MIN_CONTRAST, "%s on PANEL" % pair[0])
	assert_gte(contrast(VoidTokens.INK_ON_GOLD, VoidTokens.GOLD), MIN_CONTRAST, "primary button label")
	assert_gte(contrast(VoidTokens.INK_ON_GOLD, VoidTokens.GOLD_BRIGHT), MIN_CONTRAST, "primary hover label")


func test_every_label_variation_passes_on_panel_and_screen_backgrounds() -> void:
	var theme: Theme = _theme()
	for variation: String in ["HeadingLabel", "EyebrowLabel", "BodyLabel", "MutedLabel", "ValueLabel", "BossLabel", "ChipLabel", "TitleLabel"]:
		assert_eq(theme.get_type_variation_base(variation), &"Label", variation)
		var color: Color = theme.get_color("font_color", variation)
		assert_gte(contrast(color, VoidTokens.PANEL), MIN_CONTRAST, "%s on PANEL" % variation)
		assert_gte(contrast(color, VoidTokens.STONE_DEEP), MIN_CONTRAST, "%s on the screen background" % variation)


func test_every_button_variation_passes_in_each_interactive_state() -> void:
	var theme: Theme = _theme()
	var checked: int = 0
	for variation: String in ["Button", "PrimaryButton", "SelectedButton", "CardButton", "SelectedCardButton", "ClassCardButton", "SelectedClassCardButton", "HudButton"]:
		if variation != "Button":
			assert_eq(theme.get_type_variation_base(variation), &"Button", variation)
		for state: Array in [["normal", "font_color"], ["hover", "font_hover_color"], ["pressed", "font_pressed_color"]]:
			var box := theme.get_stylebox(state[0], variation) as StyleBoxFlat
			assert_not_null(box, "%s/%s" % [variation, state[0]])
			var ratio: float = contrast(theme.get_color(state[1], variation), box.bg_color)
			assert_gte(ratio, MIN_CONTRAST, "%s %s text on its surface" % [variation, state[0]])
			checked += 1
	assert_eq(checked, 24)


func test_chip_and_toast_text_passes() -> void:
	var theme: Theme = _theme()
	for kind: String in ["Chip", "ChipGold", "ChipDanger"]:
		assert_eq(theme.get_type_variation_base(kind), &"PanelContainer")
		var surface := theme.get_stylebox("panel", kind) as StyleBoxFlat
		assert_gte(contrast(theme.get_color("font_color", "ChipLabel"), surface.bg_color), MIN_CONTRAST, kind)
	var toast := theme.get_stylebox("panel", "Toast") as StyleBoxFlat
	assert_gte(contrast(VoidTokens.INK, toast.bg_color), MIN_CONTRAST)
	assert_gte(contrast(VoidTokens.DANGER, toast.bg_color), MIN_CONTRAST, "alarm messages in the footer")


func test_theme_matches_the_token_palette_and_scale() -> void:
	var theme: Theme = _theme()
	assert_eq(theme.get_stylebox("normal", "PrimaryButton").bg_color, VoidTokens.GOLD)
	assert_eq(theme.get_color("font_color", "EyebrowLabel"), VoidTokens.GOLD)
	assert_eq(theme.get_stylebox("fill", "HpBar").bg_color, VoidTokens.HP_GOOD)
	assert_eq(theme.get_stylebox("fill", "ExpBar").bg_color, VoidTokens.EXP_BLUE)
	assert_eq(theme.get_stylebox("fill", "EnrageBar").bg_color, VoidTokens.ENEMY_ENRAGED)
	assert_eq(theme.get_stylebox("normal", "HudButton").corner_radius_top_left, VoidTokens.RADIUS_CONTROL)
	assert_eq(theme.get_stylebox("panel", "PanelContainer").corner_radius_top_left, VoidTokens.RADIUS_PANEL)
	for state: String in ["normal", "hover", "pressed"]:
		assert_gte(theme.get_stylebox(state, "Button").get_minimum_size().y, 16.0)
	var focus := theme.get_stylebox("focus", "PrimaryButton") as StyleBoxFlat
	assert_eq(focus.border_color, Color.WHITE)
	assert_gte(contrast(Color.WHITE, VoidTokens.GOLD), 1.5, "ring is drawn outside, against the dark screen")
	assert_gte(contrast(Color.WHITE, VoidTokens.STONE_DEEP), 3.0, "focus ring is a 3:1 non-text indicator on the screen")
	for size: int in [VoidTokens.FONT_BODY, VoidTokens.FONT_SMALL, VoidTokens.FONT_MIN]:
		assert_gte(size, VoidTokens.FONT_MIN)


func test_scoped_decision_roles_match_design() -> void:
	var theme := _theme()
	var token_script: Script = load("res://assets/ui/theme/void_tokens.gd")
	var constants := token_script.get_script_constant_map()
	var roles := {
		"FONT_UI_HEADING": 28, "FONT_UI_BODY": 20, "FONT_UI_CAPTION": 18,
		"FONT_ITEM_NAME": 32, "FONT_ITEM_SCORE": 44, "FONT_STAT_VALUE": 28,
		"FONT_STAT_DELTA": 26, "FONT_UI_ACTION": 22,
		"UI_ACTION_HEIGHT": 56, "UI_ACTION_MIN_HEIGHT": 48,
	}
	for token: String in roles:
		assert_eq(constants.get(token, -1), roles[token], token)
	var labels := {
		"DecisionHeading": [28, VoidTokens.INK], "DecisionBody": [20, VoidTokens.INK],
		"DecisionCaption": [18, VoidTokens.INK_MUTED], "ItemName": [32, VoidTokens.INK],
		"ItemScore": [44, VoidTokens.INK], "StatValue": [28, VoidTokens.INK],
		"StatDeltaGain": [26, VoidTokens.HP_GOOD], "StatDeltaLoss": [26, VoidTokens.DANGER],
		"StatDeltaNeutral": [26, VoidTokens.INK_MUTED],
	}
	for role: String in labels:
		assert_eq(theme.get_type_variation_base(role), &"Label", role)
		assert_eq(theme.get_font_size("font_size", role), labels[role][0], role)
		var ink := theme.get_color("font_color", role)
		assert_eq(ink, labels[role][1], role)
		for surface: Color in [VoidTokens.PANEL, VoidTokens.PANEL_RAISED]:
			assert_gte(contrast(ink, surface), MIN_CONTRAST, role)
	assert_eq(theme.get_type_variation_base("DecisionAction"), &"Button")
	assert_eq(theme.get_font_size("font_size", "DecisionAction"), 22)
	var focus := theme.get_stylebox("focus", "Button") as StyleBoxFlat
	assert_eq(focus.border_color, Color.WHITE)
	assert_gt(focus.expand_margin_left, 0.0)
	assert_gte(contrast(focus.border_color, VoidTokens.STONE_DEEP), 3.0)
	assert_eq(theme.default_font_size, 18)
	for legacy: String in ["BodyLabel", "HeadingLabel", "ChipLabel", "HudButton"]:
		var expected := {"BodyLabel": 18, "HeadingLabel": 24, "ChipLabel": 14, "HudButton": 17}
		assert_eq(theme.get_font_size("font_size", legacy), expected[legacy], legacy)
