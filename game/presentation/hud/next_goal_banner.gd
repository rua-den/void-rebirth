extends PanelContainer
## The goal chip: an icon, a short heading with its estimate, one line of detail and a chest badge
## while a bounty waits in the menu. Built once and rewritten in place; hidden without a goal.

const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")

const WIDTH: float = 520.0
const ICON_EXTENT: float = 30.0
const TITLE_SIZE: int = VoidTokens.FONT_SMALL + 1
const DETAIL_SIZE: int = VoidTokens.FONT_BODY

var goal_id: String = ""
var _icon: TextureRect
var _title: Label
var _detail: Label
var _badge: TextureRect
var _menu_hint: Label


func _init() -> void:
	name = "NextGoal"
	visible = false
	custom_minimum_size.x = WIDTH
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	var box := StyleBoxFlat.new()
	box.bg_color = VoidTokens.PANEL
	box.border_color = VoidTokens.PANEL_EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(VoidTokens.RADIUS_CONTROL)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 3.0
	box.content_margin_bottom = 3.0
	add_theme_stylebox_override(&"panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_icon = _glyph("GoalIcon", ICON_EXTENT)
	row.add_child(_icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	_title = _line("GoalTitle", TITLE_SIZE, VoidTokens.GOLD_BRIGHT)
	# Share only the heading line. Long bounty descriptions need the entire second line.
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(heading)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_detail = _line("GoalDetail", DETAIL_SIZE, VoidTokens.INK)
	text.add_child(_detail)
	_badge = _glyph("GoalClaimBadge", 24.0)
	_badge.texture = Registry.texture("chest")
	_badge.self_modulate = VoidTokens.GOLD_BRIGHT
	_badge.visible = false
	row.add_child(_badge)
	_menu_hint = _line("GoalMenuHint", TITLE_SIZE, VoidTokens.GOLD_BRIGHT)
	_menu_hint.clip_text = false
	_menu_hint.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_menu_hint.text = "IN MENU"
	_menu_hint.visible = false
	heading.add_child(_menu_hint)


## `view` is NextGoalModel.view(); empty hides the chip.
func show_goal(view: Dictionary) -> void:
	visible = not view.is_empty()
	if view.is_empty():
		goal_id = ""
		return
	goal_id = view["id"]
	var heading := String(view["title"])
	if not String(view["eta_text"]).is_empty():
		heading += "  ·  " + String(view["eta_text"])
	if _title.text != heading:
		_title.text = heading
	if _detail.text != String(view["detail"]):
		_detail.text = view["detail"]
	_icon.texture = Registry.texture(String(view["icon"]))
	_badge.visible = view["badge"]
	_menu_hint.visible = _badge.visible
	tooltip_text = view["tooltip"]


func _glyph(node_name: String, extent: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.custom_minimum_size = Vector2(extent, extent)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Clipped, so a long bounty text never widens the chip.
func _line(node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
