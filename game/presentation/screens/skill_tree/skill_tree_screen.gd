extends Control
## Rank I skill-tree preview overlay (read-only teaser, owner decision 2026-12-19). Opened from the
## menu; it owns no navigation or save state and issues no command. The projection is taken once on
## open; the node graph is laid out on open and on resize only, never per frame.

const Diagram = preload("res://game/presentation/screens/skill_tree/skill_diagram.gd")
const Glyphs = preload("res://game/presentation/ui/icons/skill_glyphs.gd")
const Model = preload("res://game/presentation/screens/skill_tree/skill_tree_model.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const Theme_ = preload("res://assets/ui/theme/void_theme.tres")
const LAYER_NAME: String = "SkillTreeLayer"
const NODE_MIN: float = 64.0
const NODE_MAX: float = 128.0

# Lane layout in canvas fractions: actives, passives, weapon mastery. Row 0 is the lower node.
const _LANES: Dictionary = {&"active": 0.17, &"passive": 0.5, &"mastery": 0.83}
const _ROW_Y: Array[float] = [0.55, 0.205]
const _ROOT_Y: float = 0.88
const ROOT_CAPTION: float = 34.0
const _LANE_TITLES: Dictionary = {&"active": "CLASS ACTIVES", &"passive": "CLASS PASSIVES", &"mastery": "WEAPON MASTERY"}
const ARSENAL_ICON: float = 72.0


class TreeCanvas extends Control:
	## Draws connecting lines; the node buttons and captions are its children.
	var edges: Array[Array] = []
	var anchors: Dictionary = {}
	var lit: Dictionary = {}
	var selected: StringName
	var extent: float
	var _plate: StyleBoxFlat

	func _draw() -> void:
		# Same plate language as the menu columns: dark panel, warm top light, soft glow behind the tree.
		if _plate == null:
			_plate = StyleBoxFlat.new()
			_plate.bg_color = VoidTokens.PANEL
			_plate.border_color = VoidTokens.PANEL_EDGE
			_plate.set_border_width_all(1)
			_plate.set_corner_radius_all(VoidTokens.RADIUS_PANEL)
		draw_style_box(_plate, Rect2(Vector2.ZERO, size))
		draw_texture_rect(UiStyle.sheen_texture(), Rect2(Vector2(1.0, 1.0), Vector2(size.x - 2.0, minf(110.0, size.y * 0.4))), false)
		var middle := size * 0.5
		draw_texture_rect(UiStyle.Glow.radial(UiStyle.TITLE_GLOW, 256, 0.0), Rect2(middle - Vector2(260.0, 260.0), Vector2(520.0, 520.0)), false)
		# Lift the selected path from the root, ending each wire below its caption.
		var path := [selected]
		for i in range(edges.size() - 1, -1, -1):
			if edges[i][1] in path:
				path.append(edges[i][0])
		for edge: Array in edges:
			if not anchors.has(edge[0]) or not anchors.has(edge[1]):
				continue
			var a: Vector2 = anchors[edge[0]]
			var b: Vector2 = anchors[edge[1]]
			var illuminated: bool = edge[1] in path or (lit[edge[0]] and lit[edge[1]])
			var color := VoidTokens.GOLD_BRIGHT if illuminated else VoidTokens.INK_DISABLED
			# The fan from the weapon turns at a right angle into each lane.
			var tip := b + Vector2.DOWN * (extent * 0.5 + 34.0)
			var points := PackedVector2Array([a])
			if not is_equal_approx(a.x, b.x):
				points.append(Vector2(b.x, a.y))
			points.append(tip)
			draw_polyline(points, Color(color, 0.16), 7.0, true)
			draw_polyline(points, color, 2.0, true)
			var jewel := tip + Vector2.DOWN * 6
			draw_colored_polygon(PackedVector2Array([jewel + Vector2.UP * 6, jewel + Vector2.RIGHT * 5,
				jewel + Vector2.DOWN * 6, jewel + Vector2.LEFT * 5]), color)
		if anchors.has(selected):
			var radius := extent * 0.7
			draw_texture_rect(UiStyle.Glow.radial(UiStyle.TITLE_GLOW, 256, 0.0),
				Rect2(anchors[selected] - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)


var _widgets: Widgets
var _opener: Control
var _projection: Dictionary
var _selected: StringName = &"warrior"
var _selected_node: StringName = &"root"
var _tabs: Dictionary = {}
var _canvas: TreeCanvas
var _buttons: Dictionary = {}
var _arsenal: HBoxContainer
var _arsenal_buttons: Dictionary = {}
var _captions: Dictionary = {}
var _lane_labels: Array[Label] = []
var _detail: VBoxContainer
var _ready_done: bool = false


## Opens the overlay in the opener's viewport and returns its layer. A second call returns the open one.
static func open(opener: Control, model: Dictionary, widgets: Widgets) -> CanvasLayer:
	var viewport: Viewport = opener.get_viewport()
	var existing: Node = viewport.get_node_or_null(LAYER_NAME)
	if existing != null:
		return existing as CanvasLayer
	var layer := CanvasLayer.new()
	layer.name = LAYER_NAME
	layer.layer = 40
	var screen: Control = load("res://game/presentation/screens/skill_tree/skill_tree_screen.gd").new()
	screen.name = "SkillTreeScreen"
	screen._opener = opener
	screen._widgets = widgets
	screen._projection = Model.project(model.duplicate(true))
	screen._selected = screen._projection["selected"]
	layer.add_child(screen)
	viewport.add_child(layer)
	return layer


func _ready() -> void:
	theme = Theme_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_ready_done = true
	_canvas.resized.connect(_layout_nodes)
	_select_profession(_selected)
	_focus_default.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	var opener := _opener
	var layer := get_parent()
	if layer != null:
		layer.queue_free()
	if is_instance_valid(opener) and opener.is_inside_tree() and opener.focus_mode != Control.FOCUS_NONE:
		opener.grab_focus.call_deferred()


func selected_profession() -> StringName:
	return _selected


func _focus_default() -> void:
	var tab: Button = _tabs.get(_selected)
	if tab != null and tab.is_inside_tree():
		tab.grab_focus()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = VoidTokens.STONE_DEEP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	root.add_child(_header())
	var rule := TextureRect.new()
	rule.name = "HeaderRule"
	rule.texture = UiStyle.hairline_texture()
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)
	body.add_child(_tab_column())
	_canvas = TreeCanvas.new()
	_canvas.name = "TreeCanvas"
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(420.0, 300.0)
	_canvas.clip_contents = true
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 8)
	body.add_child(middle)
	middle.add_child(_canvas)
	middle.add_child(_widgets.styled_label("RANK I ARSENAL  ·  LOCKED, COMING IN RANK I", &"EyebrowLabel"))
	_arsenal = HBoxContainer.new()
	_arsenal.name = "Arsenal"
	_arsenal.add_theme_constant_override("separation", 10)
	middle.add_child(_arsenal)
	var detail_panel := _widgets._panel()
	detail_panel.custom_minimum_size.x = 340.0
	detail_panel.size_flags_vertical = Control.SIZE_FILL
	detail_panel.name = "DetailPane"
	_detail = detail_panel
	var detail_frame := MarginContainer.new()
	detail_frame.add_theme_constant_override("margin_left", int(Widgets.PANEL_BLEED.x))
	detail_frame.add_theme_constant_override("margin_right", int(Widgets.PANEL_BLEED.x))
	detail_frame.add_theme_constant_override("margin_top", int(Widgets.PANEL_BLEED.y))
	detail_frame.add_theme_constant_override("margin_bottom", int(Widgets.PANEL_BLEED.y))
	detail_frame.add_child(detail_panel)
	body.add_child(detail_frame)


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(_widgets.icon_rect("skill_tree", 36.0))
	row.add_child(_widgets.styled_label("SKILL TREE", &"HeadingLabel"))
	var preview := _widgets.chip("RANK I PREVIEW", &"ChipGold")
	preview.tooltip_text = "Preview the equipped branch before choosing Rank I."
	preview.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(preview)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var gate: Dictionary = _projection["gate"]
	var gate_chip := _widgets.icon_chip("lock" if not gate["met"] else "boss", _gate_caption(gate),
		&"ChipGold" if gate["met"] else &"Chip", Model.GATE_TEXT)
	gate_chip.name = "GateChip"
	row.add_child(gate_chip)
	var close_button := _widgets._button("CLOSE  Esc", close)
	close_button.name = "CloseSkillTree"
	close_button.icon = Widgets.icon("leave")
	close_button.add_theme_constant_override("icon_max_width", 24)
	row.add_child(close_button)
	return row


func _gate_caption(gate: Dictionary) -> String:
	var level_text := "Lv %d / %d" % [int(gate["level"]), int(gate["required_level"])]
	match gate["foundation"]:
		&"cleared": return level_text + " · Boss cleared"
		&"pending": return level_text + " · Boss cleared · saving"
		&"not_cleared": return level_text + " · Boss not cleared"
	return level_text


func _tab_column() -> Control:
	var column := VBoxContainer.new()
	column.name = "ProfessionTabs"
	column.custom_minimum_size.x = 250.0
	column.add_theme_constant_override("separation", 8)
	_widgets.section_header(column, "PROFESSION")
	for row: Dictionary in _projection["professions"]:
		var id: StringName = row["id"]
		var tab := _widgets._button("", _select_profession.bind(id))
		tab.name = "Tab_%s" % id
		tab.custom_minimum_size.y = 74.0
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.theme_type_variation = &"ClassCardButton"
		var inner := HBoxContainer.new()
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 12.0
		inner.offset_right = -10.0
		inner.add_theme_constant_override("separation", 12)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(_widgets.icon_rect("weapon_%s" % row["family"], 40.0))
		var names := VBoxContainer.new()
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := _widgets.styled_label(String(row["name"]).to_upper(), &"HeadingLabel")
		title.add_theme_font_size_override("font_size", 20)
		names.add_child(title)
		var sub := _widgets.styled_label(String(row["family_name"]), &"MutedLabel")
		if row["equipped"]:
			sub.text = "%s  ·  EQUIPPED" % row["family_name"]
			sub.add_theme_color_override("font_color", VoidTokens.GOLD)
		names.add_child(sub)
		inner.add_child(names)
		tab.add_child(inner)
		tab.tooltip_text = "%s · %s" % [row["name"], row["direction"]]
		tab.focus_entered.connect(_select_profession.bind(id))
		_tabs[id] = tab
		column.add_child(tab)
	return column


func _profession_row(id: StringName) -> Dictionary:
	for row: Dictionary in _projection["professions"]:
		if row["id"] == id:
			return row
	return {}


func _select_profession(id: StringName) -> void:
	if not _ready_done or _profession_row(id).is_empty():
		return
	if id == _selected and not _buttons.is_empty():
		return
	_selected = id
	_selected_node = &"root"
	for tab_id: StringName in _tabs:
		var tab: Button = _tabs[tab_id]
		tab.theme_type_variation = &"ClassCardButton"
		if tab_id == id:
			_widgets.mark_selected(tab)
	_rebuild_nodes()
	_rebuild_arsenal()
	_refresh_detail()


func _rebuild_nodes() -> void:
	for child: Node in _canvas.get_children():
		child.queue_free()
		_canvas.remove_child(child)
	_buttons.clear()
	_captions.clear()
	_lane_labels.clear()
	var row := _profession_row(_selected)
	_canvas.edges = []
	_canvas.lit = {}
	for edge: Array in row["edges"]:
		_canvas.edges.append(edge)
	for lane: StringName in _LANE_TITLES:
		var label := _widgets.styled_label(_LANE_TITLES[lane], &"EyebrowLabel")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.set_meta("lane", lane)
		_canvas.add_child(label)
		_lane_labels.append(label)
	for node: Dictionary in row["nodes"]:
		_add_node(node)
	_layout_nodes()


## One card per weapon family; icons load here, for the selected profession only.
func _rebuild_arsenal() -> void:
	for child: Node in _arsenal.get_children():
		_arsenal.remove_child(child)
		child.queue_free()
	_arsenal_buttons.clear()
	for family: Dictionary in _profession_row(_selected)["arsenal"]:
		var card := PanelContainer.new()
		card.name = "Arsenal_%s" % family["family"]
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _node_style("normal", VoidTokens.PANEL_EDGE, true))
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 4)
		card.add_child(stack)
		var title := _widgets.styled_label(String(family["family_name"]), &"MutedLabel")
		title.add_theme_color_override("font_color", VoidTokens.INK)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(title)
		var pair := HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.add_theme_constant_override("separation", 8)
		stack.add_child(pair)
		for entry: Dictionary in family["tiers"]:
			pair.add_child(_arsenal_button(family["family"], entry))
		_arsenal.add_child(card)


func _arsenal_button(family: StringName, entry: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var button := Button.new()
	button.name = "Node_%s" % entry["id"]
	button.custom_minimum_size = Vector2(ARSENAL_ICON, ARSENAL_ICON)
	button.focus_mode = Control.FOCUS_ALL
	button.icon = TierArt.icon(TierArt.weapon(TierArt.weapon_id(family, entry["tier"])))
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = "%s\nLocked · %s" % [entry["title"], Model.LOCK_LABEL]
	for slot: String in ["normal", "hover", "pressed", "focus"]:
		var box := _node_style(slot, VoidTokens.PANEL_EDGE, true)
		box.set_content_margin_all(4)
		button.add_theme_stylebox_override(slot, box)
	button.pressed.connect(_select_node.bind(entry["id"]))
	button.focus_entered.connect(_select_node.bind(entry["id"]))
	var lock := _widgets.icon_rect("lock", 18.0, VoidTokens.INK_MUTED)
	lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	lock.offset_left = -20.0
	lock.offset_top = -20.0
	lock.offset_right = -2.0
	lock.offset_bottom = -2.0
	button.add_child(lock)
	column.add_child(button)
	var caption := _widgets.styled_label("Tier " + "I".repeat(entry["tier"]), &"MutedLabel")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	_arsenal_buttons[entry["id"]] = button
	return column


func _add_node(node: Dictionary) -> void:
	var id: StringName = node["id"]
	var locked: bool = node["state"] == Model.State.LOCKED
	var button := Button.new()
	button.name = "Node_%s" % id
	button.focus_mode = Control.FOCUS_ALL
	button.icon = Glyphs.texture(node.skill_id) if node.has("skill_id") else Widgets.icon(String(node["icon"]))
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.tooltip_text = "%s\n%s" % [node["title"], node["tip"]]
	button.self_modulate = Color(0.78, 0.8, 0.85) if locked else Color.WHITE
	var edge_color: Color = VoidTokens.GOLD if node["state"] == Model.State.REACHED else (
		VoidTokens.PANEL_EDGE if locked else VoidTokens.INK_MUTED)
	for slot: String in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(slot, _node_style(slot, edge_color, locked))
	button.pressed.connect(_select_node.bind(id))
	button.focus_entered.connect(_select_node.bind(id))
	button.mouse_entered.connect(_select_node.bind(id))
	_canvas.add_child(button)
	_buttons[id] = button
	if locked:
		var lock := _widgets.icon_rect("lock", 20.0, VoidTokens.INK_MUTED)
		lock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		lock.offset_left = -24.0
		lock.offset_top = -24.0
		lock.offset_right = -4.0
		lock.offset_bottom = -4.0
		button.add_child(lock)
	var caption := VBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.alignment = BoxContainer.ALIGNMENT_BEGIN
	var title := _widgets.styled_label(String(node["title"]), &"MutedLabel")
	title.add_theme_font_size_override("font_size", VoidTokens.FONT_BODY)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", VoidTokens.INK if not locked else VoidTokens.INK_MUTED)
	caption.add_child(title)
	_canvas.add_child(caption)
	_captions[id] = caption
	_canvas.lit[id] = node["state"] == Model.State.REACHED


func _node_style(slot: String, edge: Color, locked: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = VoidTokens.PANEL_DISABLED if locked else VoidTokens.PANEL_RAISED
	if slot == "hover":
		box.bg_color = VoidTokens.PANEL_HOVER
	elif slot == "pressed":
		box.bg_color = VoidTokens.PANEL_PRESSED
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	if slot == "focus":
		box.draw_center = false
		box.border_color = VoidTokens.GOLD_BRIGHT
		box.set_border_width_all(4)
	box.set_content_margin_all(10)
	return box


func _layout_nodes() -> void:
	if _canvas == null or _buttons.is_empty():
		return
	var area := _canvas.size
	var extent: float = clampf(area.y * 0.175, NODE_MIN, NODE_MAX)
	var row := _profession_row(_selected)
	var anchors: Dictionary = {}
	for node: Dictionary in row["nodes"]:
		var id: StringName = node["id"]
		var centre := _node_centre(node, area)
		anchors[id] = centre
		var button: Button = _buttons[id]
		button.size = Vector2(extent, extent)
		button.position = centre - button.size * 0.5
		var caption: Control = _captions[id]
		caption.size = Vector2(area.x * 0.32, 24.0)
		caption.position = Vector2(centre.x - caption.size.x * 0.5, centre.y + extent * 0.5 + 6.0)
	_canvas.anchors = anchors
	_canvas.extent = extent
	for label: Label in _lane_labels:
		var lane: StringName = label.get_meta("lane")
		label.size = Vector2(area.x * 0.32, 24.0)
		label.position = Vector2(area.x * float(_LANES[lane]) - label.size.x * 0.5, 4.0)
	_canvas.queue_redraw()


func _node_centre(node: Dictionary, area: Vector2) -> Vector2:
	if node["lane"] == &"root":
		# The root keeps room for its caption when the arsenal strip shortens the canvas.
		var extent: float = clampf(area.y * 0.175, NODE_MIN, NODE_MAX)
		return Vector2(area.x * 0.5, minf(area.y * _ROOT_Y, area.y - extent * 0.5 - ROOT_CAPTION))
	var lane: StringName = node["lane"]
	var row_index: int = int(node["row"])
	return Vector2(area.x * float(_LANES[lane]), area.y * _ROW_Y[row_index])


func _select_node(id: StringName) -> void:
	if id == _selected_node:
		return
	_selected_node = id
	_refresh_detail()


func _node_row(id: StringName) -> Dictionary:
	for node: Dictionary in _profession_row(_selected)["nodes"]:
		if node["id"] == id:
			return node
	return {}


## Rebuilds only the small detail pane, on a selection change.
func _refresh_detail() -> void:
	_canvas.selected = _selected_node
	_canvas.queue_redraw()
	for id: StringName in _buttons:
		var button: Button = _buttons[id]
		var locked: bool = _node_row(id)["state"] == Model.State.LOCKED
		var edge := VoidTokens.GOLD_BRIGHT if id == _selected_node else (
			VoidTokens.GOLD if _canvas.lit[id] else VoidTokens.PANEL_EDGE)
		button.add_theme_stylebox_override("normal", _node_style("normal", edge, locked))
		(_captions[id].get_child(0) as Label).add_theme_color_override("font_color",
			VoidTokens.GOLD_BRIGHT if id == _selected_node else VoidTokens.INK_MUTED if locked else VoidTokens.INK)
	for child: Node in _detail.get_children():
		child.queue_free()
		_detail.remove_child(child)
	var row := _profession_row(_selected)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_widgets.icon_rect("weapon_%s" % row["family"], 48.0))
	var names := VBoxContainer.new()
	names.add_child(_widgets.styled_label(String(row["name"]).to_upper(), &"HeadingLabel"))
	names.add_child(_widgets.styled_label(String(row["direction"]), &"MutedLabel"))
	head.add_child(names)
	_detail.add_child(head)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	if row["equipped"]:
		chips.add_child(_widgets.chip("EQUIPPED WEAPON", &"ChipGold"))
	if row["own_class"] and _projection["gate"]["met"] == true:
		chips.add_child(_widgets.chip("YOUR PROFESSION", &"ChipGold"))
	if row["gate_met"]:
		chips.add_child(_widgets.chip("GATE MET", &"ChipGold"))
	else:
		chips.add_child(_widgets.chip("RANK I LOCKED", &"Chip"))
	_detail.add_child(chips)
	_detail.add_child(_widgets._divider())
	_detail.add_child(_mastery_block(row))
	_detail.add_child(_widgets._divider())
	_detail.add_child(_arsenal_block() if _arsenal_buttons.has(_selected_node) else _node_block(_node_row(_selected_node)))
	var node := _node_row(_selected_node)
	if node.has("skill_id"):
		var diagram := Diagram.new(_widgets)
		_detail.add_child(diagram)
		diagram.preview(node.skill_id)
	else:
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail.add_child(spacer)
	var gate: Dictionary = _projection["gate"]
	var gate_label := _widgets._wrapped_label("Unlocks at %s." % Model.GATE_TEXT, 15, VoidTokens.INK_MUTED, 300.0)
	gate_label.name = "GateText"
	_detail.add_child(gate_label)
	_detail.add_child(_widgets.icon_chip("lock", _gate_caption(gate), &"Chip", "Your progress toward the gate"))


func _mastery_block(row: Dictionary) -> Control:
	var block := VBoxContainer.new()
	block.name = "MasteryBlock"
	block.add_theme_constant_override("separation", 6)
	var mastery: Dictionary = row["mastery"]
	block.add_child(_widgets.styled_label("%s MASTERY" % String(row["family_name"]).to_upper(), &"EyebrowLabel"))
	if not mastery["known"]:
		block.add_child(_widgets.styled_label("Progress shows after your first mastery gain.", &"MutedLabel"))
		return block
	var caption := "Lv %d" % int(mastery["level"])
	if int(mastery["next_level"]) > 0:
		caption += "  ·  %d%% to Lv %d" % [int(mastery["progress_pct"]), int(mastery["next_level"])]
	block.add_child(_widgets.styled_label(caption, &"HeadingLabel"))
	if int(mastery["next_level"]) > 0:
		block.add_child(_widgets._bar(float(int(mastery["progress_pct"])) / 100.0, VoidTokens.EXP_BLUE, 10.0))
	return block


## Large view of the focused higher-tier weapon: its real icon, the lock and nothing numeric.
func _arsenal_block() -> Control:
	var block := VBoxContainer.new()
	block.name = "NodeBlock"
	block.add_theme_constant_override("separation", 6)
	var button: Button = _arsenal_buttons[_selected_node]
	var picture := TextureRect.new()
	picture.texture = button.icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(96.0, 96.0)
	block.add_child(picture)
	block.add_child(_widgets.styled_label(button.tooltip_text.get_slice("\n", 0), &"HeadingLabel"))
	block.add_child(_widgets.chip("LOCKED", &"Chip"))
	var text := _widgets._wrapped_label("%s. Not obtainable yet." % Model.LOCK_LABEL, 16, VoidTokens.INK, 300.0)
	text.name = "NodeText"
	block.add_child(text)
	return block


func _node_block(node: Dictionary) -> Control:
	var block := VBoxContainer.new()
	block.name = "NodeBlock"
	block.add_theme_constant_override("separation", 6)
	if node.is_empty():
		return block
	var locked: bool = node["state"] == Model.State.LOCKED
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var glyph := _widgets.icon_rect(String(node["icon"]), 46.0, Color.WHITE)
	glyph.texture = (_buttons[node["id"]] as Button).icon
	head.add_child(glyph)
	head.add_child(_widgets.styled_label(String(node["title"]), &"HeadingLabel"))
	block.add_child(head)
	var status := "LOCKED" if locked else ("REACHED" if node["state"] == Model.State.REACHED else (
		"NOT YET" if node["state"] == Model.State.IN_PROGRESS else "PROGRESS UNKNOWN"))
	if node["lane"] == &"root":
		status = ""
	if not status.is_empty():
		block.add_child(_widgets.chip(status, &"Chip"))
	var text := _widgets._wrapped_label(String(node["tip"]).get_slice("\nUnlocks: ", 0), 16, VoidTokens.INK, 300.0)
	text.name = "NodeText"
	block.add_child(text)
	return block
