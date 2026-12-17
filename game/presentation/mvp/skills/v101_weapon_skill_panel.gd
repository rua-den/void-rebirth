class_name V101WeaponSkillPanel
extends PanelContainer
## Passive projection widget. It never reads a session or handles skill input.

const Model = preload("res://game/presentation/mvp/skills/v101_weapon_skill_panel_model.gd")
const _TEXT_COLOR := Color("#e6e1ef")
const _MUTED := Color("#b1a5c2")
const _VIOLET := Color("#dcc7ff")
const _READY := Color("#a7e3cb")

@onready var _entries: VBoxContainer = %Entries
@onready var _columns: HBoxContainer = %Columns
@onready var _empty: Label = %Empty

var _pending: Array[Model.Row] = []
var _shown_layout: Array = []
var _rows: Dictionary = {}
var _plain_style: StyleBoxFlat
var _worn_style: StyleBoxFlat


func _ready() -> void:
	_plain_style = _row_style(Color("#201b29"), Color("#31293b"))
	_worn_style = _row_style(Color("#312441"), Color("#9274bb"))
	_add_column_header()
	_sync()


## Safe before or after scene attachment. Static rows are not rebuilt for ticks.
func show_snapshot(snapshot: V101WeaponSkillPanelModel) -> void:
	_pending.clear()
	if snapshot != null:
		_pending.append_array(snapshot.rows())
	if is_node_ready():
		_sync()


func _sync() -> void:
	var layout: Array = []
	for item: Model.Row in _pending:
		layout.append([item.family_id, item.title, item.normal_text, item.active_text,
			item.passive_text, item.base_cooldown_ticks])
	if _shown_layout != layout:
		for node: Node in _entries.get_children():
			_entries.remove_child(node)
			node.queue_free()
		_rows.clear()
		for item: Model.Row in _pending:
			_rows[item.family_id] = _render_row(item)
		_shown_layout = layout
	_columns.visible = not _pending.is_empty()
	_empty.visible = _pending.is_empty()
	for item: Model.Row in _pending:
		var row: Dictionary = _rows[item.family_id]
		var box: PanelContainer = row.box
		var state: Label = row.clock_text
		var equipped := item.live_state != Model.State.REFERENCE_ONLY
		var style := _worn_style if equipped else _plain_style
		if box.get_theme_stylebox("panel") != style:
			box.add_theme_stylebox_override("panel", style)
		if bool(row.badge.visible) != equipped:
			row.badge.visible = equipped
		state.visible = equipped
		var label := ""
		var tint := _MUTED
		match item.live_state:
			Model.State.UNAVAILABLE:
				label = "Chưa có dữ liệu hồi chiêu"
			Model.State.NO_ACTIVE:
				label = "Chưa gắn kỹ năng chủ động"
			Model.State.READY:
				label = "Sẵn sàng"
				tint = _READY
			Model.State.COOLING_DOWN:
				label = "Đang hồi · " + Model.seconds_vi(item.remaining_ticks)
				tint = _VIOLET
		if state.text != label:
			state.text = label
		if state.get_theme_color("font_color") != tint:
			state.add_theme_color_override("font_color", tint)


func _add_column_header() -> void:
	var name_label := _label("VŨ KHÍ", 12, _MUTED)
	name_label.custom_minimum_size.x = Model.TITLE_WIDTH
	_columns.add_child(name_label)
	for caption: String in ["ĐÁNH THƯỜNG", "KỸ NĂNG CHỦ ĐỘNG", "NỘI TẠI"]:
		var heading := _label(caption, 12, _MUTED)
		heading.custom_minimum_size.x = Model.DESCRIPTION_WIDTH
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_columns.add_child(heading)


func _render_row(item: Model.Row) -> Dictionary:
	var row := PanelContainer.new()
	row.name = "Family_" + String(item.family_id)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margins := MarginContainer.new()
	margins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + edge, 12)
	for edge: String in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 3)
	row.add_child(margins)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 17)
	margins.add_child(line)
	var name_column := _column()
	name_column.custom_minimum_size.x = Model.TITLE_WIDTH
	line.add_child(name_column)
	var title := _label(item.title, Model.TITLE_FONT_SIZE, _TEXT_COLOR)
	title.name = "WeaponName"
	title.custom_minimum_size.x = Model.TITLE_WIDTH
	name_column.add_child(title)
	var badge := _label("ĐANG TRANG BỊ", 11, _VIOLET)
	badge.name = "EquippedMarker"
	name_column.add_child(badge)
	var clock := _label("", 13, _MUTED)
	clock.name = "LiveCooldown"
	name_column.add_child(clock)
	_add_description(line, "NormalText", item.normal_text)
	var active := _add_description(line, "ActiveText", item.active_text)
	var base_label := _label("Hồi chiêu gốc · " + Model.seconds_vi(item.base_cooldown_ticks), 12, _MUTED)
	base_label.name = "BaseCooldown"
	base_label.custom_minimum_size.x = Model.DESCRIPTION_WIDTH
	active.add_child(base_label)
	_add_description(line, "PassiveText", item.passive_text)
	_entries.add_child(row)
	return {"box": row, "badge": badge, "clock_text": clock}


func _add_description(line: HBoxContainer, id: String, value: String) -> VBoxContainer:
	var column := _column()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(column)
	var description := _label(value, Model.DESCRIPTION_FONT_SIZE, _TEXT_COLOR)
	# Prime the text width before initial layout; a near-zero first measure
	# would inflate the minimum height and leave the parent overgrown.
	description.custom_minimum_size.x = Model.DESCRIPTION_WIDTH
	description.name = id
	column.add_child(description)
	return column


func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	return column


func _label(value: String, size_pt: int, tint: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", Model.copy_font())
	label.add_theme_font_size_override("font_size", size_pt)
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_color", tint)
	return label


func _row_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	return style
