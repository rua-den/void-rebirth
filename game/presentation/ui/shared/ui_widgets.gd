extends RefCounted
## Shared visual widget factory; owns only local control styling and button naming.
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const Motion = preload("res://game/presentation/ui/shared/ui_motion.gd")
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
const PACK_ICON_EXTENT: int = 30
# Display metadata only. Pack and HUD read the same authoritative values.
const STAT_TITLES := {
	"max_hp": "Maximum health", "physical_atk": "Physical attack", "magic_atk": "Magic attack",
	"physical_def": "Physical defence", "magic_def": "Magic defence",
}
const STAT_MARKS := {
	"max_hp": ["HP", "hp"],
	"physical_atk": ["P ATK", "stat_physical_atk"],
	"magic_atk": ["M ATK", "stat_magic_atk"],
	"physical_def": ["P DEF", "shield_physical"],
	"magic_def": ["M DEF", "shield_magic"],
}
## Distance the panel surface extends past its layout rectangle on each side. The layout rectangle is
## the content box, so children are inset from the visible edge by this amount.
const PANEL_BLEED := Vector2(22.0, 16.0)

class SurfaceStack extends VBoxContainer:
	var surface: StyleBoxFlat
	func _draw() -> void:
		if surface == null:
			return
		var area := Rect2(-PANEL_BLEED, size + PANEL_BLEED * 2.0)
		draw_style_box(surface, area)
		# Warm top light separates plates from the backdrop without extra nodes.
		draw_texture_rect(UiStyle.sheen_texture(), Rect2(area.position + Vector2(1.0, 1.0), Vector2(area.size.x - 2.0, minf(110.0, area.size.y * 0.4))), false)
		# Gold corner brackets give every plate the same quiet identity as the arena frame.
		var edge: Color = VoidTokens.GOLD_DEEP
		var span: float = 16.0
		var inset: float = 6.0
		var a: Vector2 = area.position + Vector2(inset, inset)
		var b: Vector2 = area.end - Vector2(inset, inset)
		draw_polyline(PackedVector2Array([Vector2(a.x, a.y + span), a, Vector2(a.x + span, a.y)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(b.x - span, a.y), Vector2(b.x, a.y), Vector2(b.x, a.y + span)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(a.x, b.y - span), Vector2(a.x, b.y), Vector2(a.x + span, b.y)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(b.x - span, b.y), b, Vector2(b.x, b.y - span)]), edge, 2.0)

## The menu follows the player preference, separate from the live HUD's cheap tint mode.
var reduced_skill_effects: bool = false
var _button_serial: int = 0


## Format exact integer numerators; do not use floating-point division for text.
@warning_ignore("integer_division")
static func progression_points(amount: int, scale: int = 1) -> String:
	if scale != ProgressionRecord.POINTS_X100_SCALE:
		return str(amount)
	var magnitude := absi(amount)
	var digits := magnitude % scale
	var whole := "%s%d" % ["-" if amount < 0 else "", magnitude / scale]
	if digits == 0:
		return whole
	return whole + "." + ("%02d" % digits).trim_suffix("0")


static func progression_fraction_text(model: Dictionary) -> String:
	var scale := int(model.get("exp_scale", 1))
	var goal := int(model.get("exp_to_next", 24))
	if scale == ProgressionRecord.POINTS_X100_SCALE and goal < 0:
		return "MAX"
	return "%s / %s" % [progression_points(int(model.get("exp", 0)), scale), progression_points(goal, scale)]


func reset() -> void:
	_button_serial = 0


func _panel() -> VBoxContainer:
	var panel := SurfaceStack.new()
	var surface := _stylebox(_PANEL, 14)
	surface.shadow_color = UiStyle.SHADOW
	surface.shadow_size = 14
	panel.surface = surface
	panel.add_theme_constant_override("separation", 12)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return panel


## `primary` marks the single main action of a screen. Look comes from the Theme variations.
func _button(caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	_button_serial += 1
	button.name = "ActionButton_%03d" % _button_serial
	button.text = caption
	button.custom_minimum_size.y = VoidTokens.BUTTON_HEIGHT
	button.theme_type_variation = &"PrimaryButton" if primary else &"Button"
	button.pressed.connect(action)
	Motion.attach(button)
	return button


## Compact icon + caption control for the combat HUD.
func hud_button(caption: String, icon_name: String, action: Callable) -> Button:
	var button := _button(caption, action)
	button.theme_type_variation = &"HudButton"
	button.custom_minimum_size.y = 44
	if not icon_name.is_empty():
		button.icon = icon(icon_name)
	return button


## Per-card content margins (left/top, -1 keeps the theme value) on a private copy of each state box.
static func card_margins(button: Button, left: float = -1.0, top: float = -1.0, bottom: float = -1.0) -> void:
	# Theme variations only resolve once the card is in the tree.
	if not button.is_inside_tree():
		button.ready.connect(card_margins.bind(button, left, top, bottom), CONNECT_ONE_SHOT)
		return
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var source := button.get_theme_stylebox(state)
		if source == null:
			continue
		var box := source.duplicate() as StyleBox
		if left >= 0.0:
			box.content_margin_left = left
		if top >= 0.0:
			box.content_margin_top = top
		if bottom >= 0.0:
			box.content_margin_bottom = bottom
		button.add_theme_stylebox_override(state, box)


## Disabled commands are skipped by keyboard focus as well as ignoring clicks.
static func set_disabled(button: Button, disabled: bool) -> void:
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL


## Marks a choice button as the current selection without changing its behavior.
func mark_selected(button: Button) -> void:
	var variation: String = String(button.theme_type_variation)
	button.theme_type_variation = StringName("Selected" + (variation if variation != "" and variation != "Button" else "Button"))


static func pack_capacity(model: Dictionary) -> int:
	return V101ProfileItems.PACK_CAPACITY if bool(model.get("v101", false)) else Inventory.DEFAULT_CAPACITY


## Only the existing typed Pack action gets the chest glyph; its hit target is unchanged.
static func apply_pack_icon(button: Button, model: Dictionary) -> void:
	if bool(model.get("v101", false)):
		button.icon = icon("chest")
		button.add_theme_constant_override("icon_max_width", PACK_ICON_EXTENT)


## Resolves a semantic icon id through the registry (real art, then placeholder, then generic).
static func icon(icon_name: String) -> Texture2D:
	return Registry.texture(icon_name)


func icon_rect(icon_name: String, extent: float, tint: Color = Color.WHITE) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = icon(icon_name)
	rect.custom_minimum_size = Vector2(extent, extent)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.modulate = tint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Icon-only command button. The tooltip is the only caption, so keep it short.
func icon_button(icon_id: String, tooltip: String, action: Callable, extent: float = 28.0, variation: StringName = &"HudButton") -> Button:
	var button := _button("", action)
	button.theme_type_variation = variation
	button.icon = icon(icon_id)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", int(extent))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = tooltip
	button.custom_minimum_size = Vector2(maxf(52.0, extent + 24.0), maxf(44.0, extent + 16.0))
	return button


## Small pill with an icon and a short value. `label` is stored in the chip's `label` meta.
func icon_chip(icon_id: String, caption: String, kind: StringName = &"Chip", tooltip: String = "") -> PanelContainer:
	var pill := PanelContainer.new()
	pill.theme_type_variation = kind
	pill.mouse_filter = Control.MOUSE_FILTER_PASS if not tooltip.is_empty() else Control.MOUSE_FILTER_IGNORE
	pill.tooltip_text = tooltip
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	row.add_child(icon_rect(icon_id, 20.0))
	var label := styled_label(caption, &"ChipLabel")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	pill.set_meta("label", label)
	return pill


## Themed label for the typography ladder: HeadingLabel, EyebrowLabel, MutedLabel, BodyLabel, ValueLabel.
func styled_label(caption: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


## Small status pill. `kind` is one of Chip, ChipGold, ChipDanger. Returns the PanelContainer; the
## caption label is its first child.
func chip(caption: String, kind: StringName = &"Chip") -> PanelContainer:
	var pill := PanelContainer.new()
	pill.theme_type_variation = kind
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := styled_label(caption, &"ChipLabel")
	pill.add_child(label)
	return pill


## Stack icons by default. The live Pack uses one line to preserve the height
## available to the scrollable item actions.
func build_stat_chips(row: Container, stats: Dictionary, include_max_hp: bool,
		compact: bool = false, icons_only: bool = false) -> Dictionary:
	row.add_theme_constant_override("separation", 3 if compact else 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var compact_style: StyleBoxFlat
	if compact:
		compact_style = _stylebox(VoidTokens.PANEL_RAISED, VoidTokens.RADIUS_CONTROL)
		compact_style.content_margin_left = 2
		compact_style.content_margin_right = 2
		compact_style.content_margin_top = 3
		compact_style.content_margin_bottom = 3
	var labels := {}
	for stat_id: String in STAT_MARKS:
		if stat_id == "max_hp" and not include_max_hp:
			continue
		var mark: Array = STAT_MARKS[stat_id]
		var pill := PanelContainer.new()
		pill.name = "Stat_" + stat_id
		pill.theme_type_variation = &"Chip"
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.mouse_filter = Control.MOUSE_FILTER_PASS if icons_only else Control.MOUSE_FILTER_IGNORE
		if icons_only:
			pill.tooltip_text = String(mark[0])
		if compact:
			pill.add_theme_stylebox_override("panel", compact_style)
		var contents: BoxContainer = HBoxContainer.new() if compact else VBoxContainer.new()
		contents.alignment = BoxContainer.ALIGNMENT_CENTER
		contents.add_theme_constant_override("separation", 3 if compact else 2)
		contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(contents)
		var glyph := icon_rect(mark[1], 19.0 if compact else 22.0)
		glyph.name = "Icon"
		contents.add_child(glyph)
		var label := styled_label("", &"ChipLabel")
		label.name = "Value"
		label.add_theme_font_size_override("font_size", VoidTokens.FONT_SMALL if compact else 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if icons_only:
			label.set_meta("icons_only", true)
		contents.add_child(label)
		row.add_child(pill)
		labels[stat_id] = label
	update_stat_chips(labels, stats, compact)
	return labels


static func update_stat_chips(labels: Dictionary, stats: Dictionary, compact: bool = false) -> void:
	for stat_id: String in labels:
		var label: Label = labels[stat_id]
		var amount := int(stats.get(stat_id, 0))
		if label.has_meta("stat_value") and int(label.get_meta("stat_value")) == amount:
			continue
		if bool(label.get_meta("icons_only", false)):
			label.text = str(amount)
			var pill := label.get_parent().get_parent() as Control
			if pill != null:
				pill.tooltip_text = "%s  ·  %d" % [STAT_TITLES.get(stat_id, stat_id), amount]
				pill.accessibility_name = pill.tooltip_text
		else:
			label.text = ("%s %d" if compact else "%s  %d") % [STAT_MARKS[stat_id][0], amount]
		label.set_meta("stat_value", amount)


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


## Eyebrow caption with a fading gold rule beneath it. Adds two siblings to `panel`; the label stays
## the first of them so callers and tests that read the caption are unaffected.
func section_header(panel: Control, caption: String) -> Label:
	var label := styled_label(caption, &"EyebrowLabel")
	panel.add_child(label)
	var rule := TextureRect.new()
	rule.name = "SectionRule"
	rule.texture = UiStyle.hairline_texture()
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rule)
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
	set_bar_fill(bar, color)
	return bar


## Each bar owns its fill box, so recolouring one bar never affects another.
static func set_bar_fill(bar: ProgressBar, color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)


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
