extends RefCounted
## Typed (V1.0.1 / W2) Pack and Shared Stash as one centred modal popup.
##
## Pack is a fixed 6 x 5 grid (exactly 30 cells, filled or empty) and the menu-only Shared
## Stash a fixed 6 x 4 grid (24 cells). The popup takes about 88% x 90% of the viewport and sizes
## its square cells from that space (target 80-96 px; smaller only when the viewport is small),
## so the item icons stay large. Each filled cell is one focusable button that draws its own
## frame; empty cells are bare placeholders and one backdrop draws all slot outlines at once.
## Selecting a cell shows the existing read-only same-slot comparison plus the actions for that
## exact item. The builder consumes committed data only; every command, confirmation and rule
## stays outside, in the `actions` the composition root passes in.
##
## Cost rules: widgets are built once; selection restyles two cells in place and rebuilds only the
## one or two action buttons; styleboxes, label settings and icon textures are shared; nothing
## runs per frame (layout reacts to the root's `resized` only).
const GearPreview = preload("res://game/presentation/screens/inventory/gear_preview.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")

const COLUMNS: int = 6
const PACK_ROWS: int = 5
const STASH_ROWS: int = 4
const PACK_CELLS: int = COLUMNS * PACK_ROWS
const STASH_CELLS: int = COLUMNS * STASH_ROWS
## Cell edge before the first layout and its bounds afterwards (logical px).
const CELL_DEFAULT: float = 88.0
const CELL_MIN: float = 48.0
const CELL_MAX: float = 96.0
## Share of the viewport the popup surface covers.
const PANEL_WIDTH_RATIO: float = 0.88
const PANEL_HEIGHT_RATIO: float = 0.90
## Distance the surface extends past the content box (same look as the shared panel).
const SURFACE_BLEED: Vector2 = Vector2(22.0, 16.0)
const COLUMN_GAP: float = 24.0
const HEADER_HEIGHT: float = 56.0
const MIDDLE_MIN_WIDTH: float = 300.0
const EQUIPMENT_MIN_WIDTH: float = 260.0
const EQUIPMENT_MAX_WIDTH: float = 520.0
const DETAIL_GAP: int = 14
const COPY_FRAME_GAP: float = 7.0
const UNEQUIP_FULL_HINT := "Pack is full. Free a slot to unequip."
## Compare marker (better/worse triangle), drawn in its own gutter between glyph and text.
const MARK_WIDTH: float = 10.0
## Stat names that plain capitalising gets wrong.
const STAT_NAMES: Dictionary = {"max_hp": "Max HP"}
## Above the UI margin layer (z 400) and the W2 skill reference (z 399/401).
const POPUP_Z_INDEX: int = 450
const QUALITY_TINTS: Dictionary = GearIcon.QUALITY_TINTS
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const STAT_ICONS: Dictionary = {
	"max_hp": "hp", "physical_atk": "stat_physical_atk", "magic_atk": "stat_magic_atk", "physical_def": "shield_physical",
	"magic_def": "shield_magic", "attack_speed": "speed", "cast_speed": "speed",
	"projectile_speed": "speed", "cooldown_reduction": "retry", "move_speed": "speed"}
const STAT_MARKS: Array = [["max_hp", "HP"], ["physical_atk", "P ATK"], ["magic_atk", "M ATK"],
	["physical_def", "P DEF"], ["magic_def", "M DEF"]]
const GOOD := Color("65b982")
const BAD := Color("e28d67")


## Pure geometry for a viewport: the popup surface, the cell edge and the column widths. No node
## access, so a test can prove the popup fits any viewport.
class Layout extends RefCounted:
	static func compute(viewport: Vector2, with_stash: bool) -> Dictionary:
		var surface := Vector2(viewport.x * PANEL_WIDTH_RATIO, viewport.y * PANEL_HEIGHT_RATIO)
		var inner := surface - SURFACE_BLEED * 2.0
		var rows := PACK_ROWS + (STASH_ROWS if with_stash else 0)
		var headings := 2 if with_stash else 1
		var chrome := HEADER_HEIGHT + 10.0 + headings * 34.0
		var cell := CELL_MIN
		var gap := 5
		var edge := int(CELL_MAX)
		while edge >= int(CELL_MIN):
			gap = 8 if edge >= 72 else 5
			var tall := chrome + rows * edge + (rows - headings) * gap
			var wide := COLUMNS * edge + (COLUMNS - 1) * gap + 2.0 * COLUMN_GAP + MIDDLE_MIN_WIDTH + EQUIPMENT_MIN_WIDTH
			if tall <= inner.y and wide <= inner.x:
				cell = float(edge)
				break
			edge -= 1
		gap = 8 if cell >= 72.0 else 5
		var grid_width := COLUMNS * cell + (COLUMNS - 1) * gap
		var rest := inner.x - grid_width - 2.0 * COLUMN_GAP
		var equipment := clampf(rest * 0.48, EQUIPMENT_MIN_WIDTH, EQUIPMENT_MAX_WIDTH)
		return {"surface": surface, "content": inner, "cell": cell, "gap": gap, "grid_width": grid_width,
			"equipment_width": equipment, "scale": clampf(viewport.y / 1080.0, 0.67, 1.0)}


## Shared, lazily built presentation resources. One instance per look, never one per cell.
class Look extends RefCounted:
	static var _icons: Dictionary = {}
	static var _settings: Dictionary = {}
	static var _empty: StyleBoxEmpty

	static func icon(icon_name: String) -> Texture2D:
		if not _icons.has(icon_name):
			_icons[icon_name] = Widgets.icon(icon_name)
		return _icons[icon_name]

	## Shared nine-patch frame (see GearIcon.frame_box); `filled` false leaves only the border.
	static func frame(fill: Color, edge: Color, width: int, radius: int = VoidTokens.RADIUS_CONTROL,
			filled: bool = true) -> StyleBoxTexture:
		return GearIcon.frame_box(fill if filled else Color(fill, 0.0), edge, radius, width)

	static func settings(key: String, font_size: int, color: Color) -> LabelSettings:
		var cached: LabelSettings = _settings.get(key)
		if cached == null:
			cached = LabelSettings.new()
			cached.font_size = font_size
			cached.font_color = color
			_settings[key] = cached
		return cached

	static func empty() -> StyleBoxEmpty:
		if _empty == null:
			_empty = StyleBoxEmpty.new()
		return _empty

	static func glyph(icon_name: String, extent: float, tint: Color = Color.WHITE) -> TextureRect:
		var rect := TextureRect.new()
		rect.texture = icon(icon_name)
		rect.custom_minimum_size = Vector2(extent, extent)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.modulate = tint
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rect


## Popup surface: the shared panel look without its large blurred shadow (a shadow over this much
## area costs fill rate and the scrim already separates the popup).
class Surface extends VBoxContainer:
	func _draw() -> void:
		var area := Rect2(-SURFACE_BLEED, size + SURFACE_BLEED * 2.0)
		draw_style_box(Chrome.box(Chrome.State.PANEL), area)
		draw_texture_rect(UiStyle.sheen_texture(), Rect2(area.position + Vector2(1.0, 1.0), Vector2(area.size.x - 2.0, 120.0)), false)
		# Same gold hairline as the menu section headers, in the gap under the header row.
		draw_texture_rect(UiStyle.hairline_texture(), Rect2(0.0, HEADER_HEIGHT + 4.0, size.x, 2.0), false)
		var edge: Color = VoidTokens.GOLD_DEEP
		var span := 16.0
		var inset := 6.0
		var a := area.position + Vector2(inset, inset)
		var b := area.end - Vector2(inset, inset)
		draw_polyline(PackedVector2Array([Vector2(a.x, a.y + span), a, Vector2(a.x + span, a.y)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(b.x - span, a.y), Vector2(b.x, a.y), Vector2(b.x, a.y + span)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(a.x, b.y - span), Vector2(a.x, b.y), Vector2(a.x + span, b.y)]), edge, 2.0)
		draw_polyline(PackedVector2Array([Vector2(b.x - span, b.y), b, Vector2(b.x, b.y - span)]), edge, 2.0)


## Stacks its children at full size (backdrop behind a grid) with the largest child's minimum.
class StackBox extends Container:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for child: Node in get_children():
				if child is Control:
					fit_child_in_rect(child as Control, Rect2(Vector2.ZERO, size))

	func _get_minimum_size() -> Vector2:
		var most := Vector2.ZERO
		for child: Node in get_children():
			if child is Control:
				most = most.max((child as Control).get_combined_minimum_size())
		return most


## Every frame of one grid in a single canvas item, behind the cells: empty outlines, filled-cell
## frames (quality tint, hover, selection) and the focus ring. Cells only report a state change;
## consecutive frames share one nine-patch texture, so a whole grid costs a handful of draw calls.
class SlotBackdrop extends Control:
	var slots: int = 0
	var extent: float = CELL_DEFAULT
	var gap: int = 8
	var frames: Dictionary = {}
	var states: Dictionary = {}
	var focus_index: int = -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func configure(count: int, cell: float, spacing: int) -> void:
		slots = count
		extent = cell
		gap = spacing
		queue_redraw()

	func set_frame(index: int, box: StyleBox, state: Chrome.State) -> void:
		if frames.get(index) != box or states.get(index) != state:
			frames[index] = box
			states[index] = state
			queue_redraw()

	func set_focus(index: int, focused: bool) -> void:
		var next := index if focused else (-1 if focus_index == index else focus_index)
		if next != focus_index:
			focus_index = next
			queue_redraw()

	func _draw() -> void:
		# Cells are disjoint. Paint all rarity underlays first, then keep the
		# shared chrome atlas contiguous instead of switching textures per cell.
		for index: int in slots:
			var frame: StyleBox = frames.get(index)
			if frame != null:
				draw_style_box(frame, _slot_rect(index))
		for index: int in slots:
			var state: Chrome.State = states.get(index, Chrome.State.EMPTY)
			draw_style_box(Chrome.box(state), _slot_rect(index))
		if focus_index >= 0:
			draw_style_box(Chrome.box(Chrome.State.FOCUS), _slot_rect(focus_index))

	@warning_ignore("integer_division")
	func _slot_rect(index: int) -> Rect2:
		return Rect2(Vector2((index % COLUMNS) * (extent + gap), (index / COLUMNS) * (extent + gap)),
			Vector2(extent, extent))


## Five stat glyphs with their numbers, drawn in one pass (HP, P/M ATK, P/M DEF).
class StatStrip extends Control:
	var values: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(0.0, 52.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func show_stats(stats: Dictionary) -> void:
		values = []
		var tip := PackedStringArray()
		for mark: Array in STAT_MARKS:
			values.append([mark[0], int(stats.get(mark[0], 0))])
			tip.append("%s %d" % [mark[1], int(stats.get(mark[0], 0))])
		tooltip_text = "  ·  ".join(tip)
		accessibility_name = tooltip_text
		queue_redraw()

	func _draw() -> void:
		if values.is_empty():
			return
		var font := get_theme_font(&"font", &"Label")
		var gap := 6.0
		var width := (size.x - gap * (values.size() - 1)) / values.size()
		var chip := Look.frame(VoidTokens.PANEL_RAISED, VoidTokens.PANEL_EDGE, 1)
		for index: int in values.size():
			var origin := Vector2(index * (width + gap), 0.0)
			draw_style_box(chip, Rect2(origin, Vector2(width, size.y)))
			var glyph := Look.icon(STAT_ICONS[values[index][0]])
			var extent := 30.0
			draw_texture_rect(glyph, Rect2(origin + Vector2(10.0, (size.y - extent) * 0.5), Vector2(extent, extent)), false)
			var text := str(values[index][1])
			var font_size := 24
			var room := width - extent - 26.0
			while font_size > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
				font_size -= 1
			var baseline := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
			draw_string(font, origin + Vector2(10.0 + extent + 8.0, baseline), text,
				HORIZONTAL_ALIGNMENT_LEFT, room, font_size, VoidTokens.INK)


## Small green arrow in a cell's top-left corner (see is_upgrade).
class UpgradeCue extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2(5.0, 5.0)
		size = Vector2(16.0, 16.0)

	func _draw() -> void:
		var arrow := PackedVector2Array([Vector2(8, 0), Vector2(16, 9), Vector2(11, 9), Vector2(11, 16),
			Vector2(5, 16), Vector2(5, 9), Vector2(0, 9)])
		draw_colored_polygon(arrow, GOOD)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color("07090d"), 1.5)


## One grid cell: a flat Button without own drawing. Its frame lives in the grid's SlotBackdrop;
## it hosts the item icon, the `#N` copy number and the optional NEW badge, and reports hover,
## focus, press and selection changes to the backdrop. Its focus ring is drawn there too, so the only
## theme override is one shared empty focus box.
class CellButton extends Button:
	var tint: Color = Color.WHITE
	var selected: bool = false
	var icon_node: Control
	var copy_label: Label
	var backdrop: SlotBackdrop
	var slot_index: int = -1

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_theme_stylebox_override(&"focus", Look.empty())
		mouse_entered.connect(sync_frame)
		mouse_exited.connect(sync_frame)
		button_down.connect(sync_frame)
		button_up.connect(sync_frame)
		focus_entered.connect(_on_focus.bind(true))
		focus_exited.connect(_on_focus.bind(false))

	func bind(grid_backdrop: SlotBackdrop, index: int) -> void:
		backdrop = grid_backdrop
		slot_index = index
		sync_frame()

	func set_selected(value: bool) -> void:
		if value != selected:
			selected = value
			sync_frame()

	func _on_focus(focused: bool) -> void:
		if backdrop != null:
			backdrop.set_focus(slot_index, focused)

	func sync_frame() -> void:
		if backdrop == null:
			return
		var hot := is_hovered() or is_pressed()
		var box: StyleBox
		if selected:
			box = Look.frame(Color("2a3342"), VoidTokens.GOLD_BRIGHT, 4)
		elif hot:
			box = Look.frame(Color("212b38"), tint, 2)
		else:
			box = Look.frame(Color("17202b"), tint.darkened(0.2), 2)
		var state := Chrome.State.SELECTED if selected else (Chrome.State.HOVERED if hot else Chrome.State.OCCUPIED)
		backdrop.set_frame(slot_index, box, state)

	## Square edge. The icon and the number are anchored fractions of the cell, so they follow any
	## size the layout gives it (no stale pixel sizes); `place` sets the minimum and the type size.
	func place(extent: float) -> void:
		custom_minimum_size = Vector2(extent, extent)
		_place_children(extent)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and size.x > 0.0:
			_place_children(size.x)

	func _place_children(extent: float) -> void:
		var small := extent < 64.0
		# Whole pixels, so the texture is not resampled at a fractional edge.
		var edge := roundf(extent * (0.58 if small else 0.64))
		var side := roundf((extent - edge) * 0.5)
		var top_px := roundf(extent * 0.05)
		var share := edge / extent
		var top := top_px / extent
		if icon_node != null:
			icon_node.custom_minimum_size = Vector2.ZERO
			icon_node.set_anchor(SIDE_LEFT, side / extent, false, true)
			icon_node.set_anchor(SIDE_RIGHT, (side + edge) / extent, false, true)
			icon_node.set_anchor(SIDE_TOP, top, false, true)
			icon_node.set_anchor(SIDE_BOTTOM, top + share, false, true)
		if copy_label != null:
			copy_label.label_settings = Look.settings("copy_small" if small else "copy", 14 if small else 18, VoidTokens.INK)
			copy_label.set_anchor(SIDE_LEFT, 0.0, false, true)
			copy_label.set_anchor(SIDE_RIGHT, 1.0, false, true)
			# Sits on a line clear of the 4 px selected frame; the text grows upwards from it.
			copy_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
			copy_label.set_anchor(SIDE_TOP, 1.0 - COPY_FRAME_GAP / extent, false, true)
			copy_label.set_anchor(SIDE_BOTTOM, 1.0 - COPY_FRAME_GAP / extent, false, true)


## A fixed item header or a scrollable side of the original roll list. The Label
## retains the full text for accessibility alongside the custom glyphs and wrapping.
class RollColumn extends Label:
	var caption: String = ""
	var title: String = ""
	var subtitle: String = ""
	var title_color: Color = VoidTokens.INK
	var rows: Array = []
	var header_only: bool = false
	var icon_node: Control
	var scale_factor: float = 1.0
	var icon_edge: float = 72.0
	var title_px: int = 26
	var sub_px: int = 18
	var row_px: int = 22
	var row_icon: float = 28.0
	const ROW_BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	## Slot of an empty comparison side: its glyph replaces the item icon.
	var empty_slot: String = ""
	var _skin: StyleBoxEmpty

	func _init() -> void:
		autowrap_mode = TextServer.AUTOWRAP_OFF
		add_theme_color_override(&"font_color", Color.TRANSPARENT)
		clip_text = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_skin = StyleBoxEmpty.new()
		add_theme_stylebox_override(&"normal", _skin)

	func header_height() -> float:
		if not header_only:
			return 0.0
		var font := get_theme_font(&"font", &"Label")
		var room := _header_room()
		var name_height := font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, room,
			title_px, -1, ROW_BREAKS).y
		var meta_height := font.get_multiline_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, room,
			sub_px, -1, ROW_BREAKS).y if not subtitle.is_empty() else 0.0
		return 22.0 + maxf(icon_edge, name_height + meta_height + 4.0) + 8.0

	func _header_room() -> float:
		return maxf(45.0, size.x - icon_edge - 10.0) if size.x > 60.0 else 150.0

	func configure(text_value: String, header_lines: int, new_caption: String, new_title: String,
			new_subtitle: String, color: Color, new_rows: Array) -> void:
		empty_slot = ""
		if icon_node != null:
			icon_node.visible = true
		text = text_value
		accessibility_name = text_value
		tooltip_text = text_value
		lines_skipped = header_lines
		caption = new_caption
		title = new_title
		subtitle = new_subtitle
		title_color = color
		rows = new_rows
		fit(scale_factor)

	## Sizes follow the viewport (`new_scale` 0.67..1), never per frame.
	func fit(new_scale: float) -> void:
		scale_factor = new_scale
		icon_edge = roundf(72.0 * new_scale)
		title_px = maxi(18, roundi(26.0 * new_scale))
		sub_px = maxi(14, roundi(18.0 * new_scale))
		row_px = maxi(16, roundi(22.0 * new_scale))
		row_icon = roundf(28.0 * new_scale)
		add_theme_font_size_override(&"font_size", row_px)
		add_theme_constant_override(&"line_spacing", roundi(12.0 * new_scale))
		_skin.content_margin_left = row_icon + MARK_WIDTH + 12.0
		_skin.content_margin_top = header_height()
		if icon_node != null:
			icon_node.custom_minimum_size = Vector2(icon_edge, icon_edge)
			icon_node.set_deferred("size", Vector2(icon_edge, icon_edge))  # The cached minimum updates lazily.
			icon_node.position = Vector2(0.0, 22.0)
		_fit_height()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_fit_height()

	func _fit_height() -> void:
		custom_minimum_size.y = header_height() if rows.is_empty() else row_rect(rows.size() - 1).end.y + 4.0
		queue_redraw()

	func _draw() -> void:
		var font := get_theme_font(&"font", &"Label")
		if header_only:
			_draw_header(font)
			return
		for index: int in rows.size():
			var block := row_rect(index)
			var y := block.position.y
			draw_multiline_string(font, Vector2(block.position.x, y + font.get_ascent(row_px)), row_line(index),
				HORIZONTAL_ALIGNMENT_LEFT, block.size.x, row_px, -1, VoidTokens.INK, ROW_BREAKS)
			var glyph := Look.icon(String(STAT_ICONS.get(String(rows[index]["stat"]), "generic")))
			draw_texture_rect(glyph, Rect2(Vector2(0.0, y + (get_line_height() - row_icon) * 0.5), Vector2(row_icon, row_icon)), false)

	func _draw_header(font: Font) -> void:
		draw_string(font, Vector2(0.0, 16.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, VoidTokens.INK_MUTED)
		var text_x := icon_edge + 10.0
		var room := _header_room()
		var name_height := font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, room,
			title_px, -1, ROW_BREAKS).y
		draw_multiline_string(font, Vector2(text_x, 22.0 + font.get_ascent(title_px)), title,
			HORIZONTAL_ALIGNMENT_LEFT, room, title_px, -1, title_color, ROW_BREAKS)
		if not subtitle.is_empty():
			draw_multiline_string(font, Vector2(text_x, 26.0 + name_height + font.get_ascent(sub_px)),
				subtitle, HORIZONTAL_ALIGNMENT_LEFT, room, sub_px, -1, VoidTokens.INK_MUTED, ROW_BREAKS)
		if not empty_slot.is_empty():
			var plate := Rect2(0.0, 22.0, icon_edge, icon_edge)
			draw_style_box(GearIcon.plate_box(GearIcon.PLATE_GHOST_EDGE), plate)
			draw_texture_rect(Look.icon("slot_" + empty_slot), plate.grow(-icon_edge * 0.22), false, Color(1.0, 1.0, 1.0, 0.28))
	## The text of roll row `index`, one logical line after the header lines.
	func row_line(index: int) -> String:
		var lines := text.split("\n")
		return lines[lines_skipped + index] if lines_skipped + index < lines.size() else ""

	## Where roll row `index` is painted: inside the text margins, wrapped as far as it needs and
	## stacked under the rows above it.
	func row_rect(index: int) -> Rect2:
		var font := get_theme_font(&"font", &"Label")
		var left := _skin.content_margin_left
		var room := maxf(40.0, size.x - left)
		var y := header_height()
		var tall := 0.0
		for row: int in index + 1:
			y += tall + (roundi(12.0 * scale_factor) if row > 0 else 0)
			tall = font.get_multiline_string_size(row_line(row), HORIZONTAL_ALIGNMENT_LEFT, room, row_px,
				-1, ROW_BREAKS).y
		return Rect2(left, y, room, tall)

	## The gutter cell that holds the compare marker of row `index`.
	func marker_rect(index: int) -> Rect2:
		return Rect2(row_icon + 6.0, row_rect(index).position.y + (get_line_height() - 12.0) * 0.5, MARK_WIDTH, 12.0)

## Empty equipment slot: the shared plate and one dim, slot-specific glyph.
class SlotGhost extends Control:
	var glyph: String = "generic"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_style_box(GearIcon.plate_box(GearIcon.PLATE_GHOST_EDGE), Rect2(Vector2.ZERO, size))
		var inset := size * 0.22
		draw_texture_rect(Look.icon(glyph), Rect2(inset, size - inset * 2.0), false, Color(1.0, 1.0, 1.0, 0.28))


## Mutable selection state. A RefCounted owner keeps a lambda-free, single source of truth for
## the selected item; the popup root holds it in node meta "pack_view" for its lifetime.
class View extends RefCounted:
	var widgets: Widgets
	var actions: Dictionary
	var inspect: Callable
	var can_act: bool = false
	var live: bool = false
	var queued_id: String = ""
	var show_stash: bool = false
	var stash_full: bool = false
	var pack_full: bool = false
	var lock_hint: String = ""
	var equipment: Dictionary = {}
	## id -> {selected, equipped} with roll rows (the inspect_item shape), read once per build.
	var compared: Dictionary = {}
	var packed: Dictionary = {}
	var stashed: Dictionary = {}
	var cells: Dictionary = {}
	var selected_id: String = ""
	var current_selection: Dictionary = {}
	var focus_fallback: Dictionary = {}
	var confirmation: Control
	var prompt: Control
	var columns: VBoxContainer
	var selected_header: RollColumn
	var equipped_header: RollColumn
	var selected_rolls: RollColumn
	var equipped_rolls: RollColumn
	var rolls: HBoxContainer
	var changes: VBoxContainer
	var comparison_modes: HBoxContainer
	var changes_button: Button
	var rolls_button: Button
	var compare_scroll: ScrollContainer
	var compare_caption: Label
	var family_hint: Label
	var passive_hint: Label
	var action_hint: Label
	var action_row: HBoxContainer
	var action_box: HBoxContainer
	var popup: Control
	var gear_row: HBoxContainer
	var gear_summary: Label
	var gear_quote: Dictionary
	var preview: Button
	var protect: Button
	var source_button: Button
	var salvage_button: Button
	var salvage_quote: Dictionary = {}
	var close_button: Button
	var slot_list: Control
	var panel: Control
	var equipment_column: Control
	var grids: Array = []
	var backdrops: Array = []
	var slot_icons: Array = []
	var geometry: Dictionary = {}

	## User gesture (click, Enter or focus). Same-item repeats are ignored, so the
	## focus + press of one pointer click asks the read-only inspection once.
	func select(id: String) -> void:
		if id.is_empty() or id == selected_id:
			return
		if inspect.is_valid():
			inspect.call(id)
		else:
			var entry: Dictionary = packed.get(id, stashed.get(id, {}))
			var detail: Dictionary = compared.get(id, {})
			if detail.is_empty() and not entry.is_empty():
				detail = {"selected": entry, "equipped": equipment.get(entry.get("slot_id", ""), {})}
			present(detail)

	## Detached read-only detail from the composition root; empty clears the selection.
	func present(detail: Dictionary) -> void:
		gear_quote = detail.get("gear_quote", {}).duplicate(true)
		if salvage_button != null:
			salvage_quote = detail.get("salvage_quote", {})
			if gear_quote.get("locked", false) or salvage_quote.get("locked", false):
				salvage_quote = {}
			var guarded := bool(salvage_quote.get("keep_weapon", false))
			salvage_button.visible = not salvage_quote.is_empty()
			salvage_button.text = "KEEP LAST WEAPON" if guarded else "SALVAGE"
			var offer := "Break this item down for Gold and Cogs."
			if salvage_quote.has("needs_confirmation"):
				offer = ("Break down for %d Gold and %d Cogs. Asks first." if salvage_quote["needs_confirmation"]
					else "Break down now for %d Gold and %d Cogs.") % [salvage_quote["gold"], salvage_quote["cogs"]]
			salvage_button.tooltip_text = "Keep a weapon that a Base character can equip." if guarded else offer
			Widgets.set_disabled(salvage_button, guarded)
		preview.visible = not gear_quote.is_empty() and actions.has("commit_gear") and can_act
		protect.visible = preview.visible
		source_button.visible = actions.has("open_codex") and detail.has("selected")
		gear_row.visible = preview.visible or source_button.visible
		gear_summary.visible = not gear_quote.is_empty()
		if gear_quote.is_empty() and detail.get("salvage_quote", {}).get("locked", false):
			gear_summary.visible = true
			gear_summary.text = "Locked · Protected from salvage"
			gear_summary.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
		if not gear_quote.is_empty():
			var delta := int(gear_quote["score"]) - int(gear_quote["equipped_score"])
			var state := "Locked" if gear_quote["locked"] else "Unlocked"
			gear_summary.text = "+%d / +%d   ·   %s   ·   Score %d (%+d)" % [
				gear_quote["level"], gear_quote["cap"], state, gear_quote["score"], delta]
			gear_summary.add_theme_color_override("font_color", GOOD if delta > 0 else (BAD if delta < 0 else VoidTokens.INK))
			protect.text = "UNLOCK" if gear_quote["locked"] else "LOCK"
			preview.tooltip_text = gear_quote["reason"]
			preview.text = "ENHANCE…" if preview.tooltip_text.is_empty() else "DETAILS…"
			if gear_row.visible and not preview.tooltip_text.is_empty():
				gear_summary.text += "\n" + preview.tooltip_text
		prompt.visible = detail.is_empty()
		columns.visible = not detail.is_empty()
		current_selection = {}
		action_hint.text = ""
		action_hint.hide()
		if detail.is_empty():
			_apply_selection("")
			_notify_selection()
			return
		var left: Dictionary = detail["selected"]
		var right: Dictionary = detail.get("equipped", {})
		# A comparison is only meaningful inside one slot.
		var mismatched: bool = not right.is_empty() and right.get("slot_id") != left.get("slot_id")
		if mismatched:
			right = {}
		var id := String(left["item_instance_id"])
		var slot := String(left.get("slot_id", ""))
		var same: bool = id == right.get("item_instance_id", "")
		var comparable := not same and not right.is_empty()
		View._show_column(selected_header, "SELECTED", left)
		View._show_column(selected_rolls, "SELECTED", left)
		if same:
			equipped_header.configure("ALREADY EQUIPPED", 1, "EQUIPPED", "ALREADY EQUIPPED",
				"", VoidTokens.GOLD_BRIGHT, [])
			View._show_icon(equipped_header, left)
			# Rolls still includes the exact equipped instance through the selected side.
			equipped_rolls.configure("ALREADY EQUIPPED", 1, "", "", "", VoidTokens.GOLD_BRIGHT, [])
		else:
			View._show_column(equipped_header, "EQUIPPED", right, slot, mismatched)
			View._show_column(equipped_rolls, "EQUIPPED", right, slot, mismatched)
		var next_rows := comparison_rows(left, right)
		_show_changes(next_rows)
		Widgets.set_disabled(changes_button, not comparable)
		comparison_modes.visible = comparable
		var incoming_family := StringName(left.get("weapon_family", ""))
		var worn_family := StringName(right.get("weapon_family", ""))
		family_hint.text = ""
		if comparable and slot == "weapon" and incoming_family != worn_family:
			family_hint.text = "%s → %s · Weapon skills change" % [
				SkillFacts.family_name(worn_family), SkillFacts.family_name(incoming_family)]
			var before := String(SkillFacts.for_family(worn_family)["normal"].get("channel", ""))
			var after := String(SkillFacts.for_family(incoming_family)["normal"].get("channel", ""))
			if before != after and not before.is_empty() and not after.is_empty():
				family_hint.text += "\nDamage · %s → %s" % [before.capitalize(), after.capitalize()]
		family_hint.visible = not family_hint.text.is_empty()
		_show_passive(incoming_family, worn_family if slot == "weapon" else &"")
		_set_changes(comparable)
		current_selection = {"selected": left, "equipped": right,
			"origin": "pack" if packed.has(id) else ("stash" if stashed.has(id) else "equipped"),
			"can_equip": false, "can_take": false, "lock_reason": ""}
		_apply_selection(id)
		_notify_selection()

	func _notify_selection() -> void:
		var callback: Callable = actions.get("pack_selection_changed", Callable())
		if callback.is_valid():
			callback.call(current_selection.duplicate(true))

	func _set_changes(show_changes: bool) -> void:
		if show_changes and changes_button.disabled:
			return
		changes.visible = show_changes
		rolls.visible = not show_changes
		compare_caption.visible = show_changes
		changes_button.set_pressed_no_signal(show_changes)
		rolls_button.set_pressed_no_signal(not show_changes)
		compare_scroll.scroll_vertical = 0

	func _show_changes(rows: Array[Dictionary]) -> void:
		for child: Node in changes.get_children():
			changes.remove_child(child)
			child.queue_free()
		for entry: Dictionary in rows:
			var row := VBoxContainer.new()
			row.add_theme_constant_override("separation", 2)
			var difference := _detail_label(entry["difference"])
			difference.add_theme_color_override(&"font_color", GOOD if entry["delta"] > 0 else (
				BAD if entry["delta"] < 0 else VoidTokens.INK_MUTED))
			row.add_child(difference)
			var values := _compare_pair()
			for key: String in ["selected", "equipped"]:
				var value := _detail_label(entry[key])
				value.accessibility_name = "%s %s %s" % [key.capitalize(), entry["name"], entry[key]]
				value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				values.add_child(value)
			row.add_child(values)
			changes.add_child(row)

	func _show_passive(incoming: StringName, worn: StringName) -> void:
		var lines := PackedStringArray()
		for family: StringName in [worn, incoming]:
			if family == &"" or (family == incoming and family == worn and not lines.is_empty()):
				continue
			var passive: Dictionary = SkillFacts.for_family(family)["passive"]
			if not String(passive["number"]).is_empty():
				var facts := String(passive["tip"]).get_slice(" · ", 1)
				var designation := "Equipped family · " if family == worn else ""
				lines.append("Passive · %s%s · %s" % [designation, SkillFacts.family_name(family), facts])
		passive_hint.text = "\n".join(lines)
		passive_hint.visible = not lines.is_empty()

	func _apply_selection(id: String) -> void:
		var previous: CellButton = cells.get(selected_id)
		if previous != null:
			previous.set_selected(false)
		selected_id = id
		var current: CellButton = cells.get(id)
		if current != null:
			current.set_selected(true)
		for child: Node in action_box.get_children():
			action_box.remove_child(child)
			child.queue_free()
		if packed.has(id):
			_add_pack_actions(id, packed[id])
		elif stashed.has(id) and show_stash:
			_add_withdraw(id)
		action_box.visible = action_box.get_child_count() > 0
		action_row.visible = action_box.visible or (salvage_button != null and salvage_button.visible)

	func _add_pack_actions(id: String, entry: Dictionary) -> void:
		var slot := String(entry.get("slot_id", ""))
		var replaces := equipment.has(slot)
		var is_live_weapon := live and replaces and slot == "weapon"
		var live_action := Callable()
		var capture: Callable = actions.get("capture_live_weapon_swap", Callable())
		# Built here, never at click time: the control owns the exact detached view it showed.
		if is_live_weapon and queued_id.is_empty() and capture.is_valid():
			live_action = capture.call(id)
		var equip: Callable = actions["equip"]
		var act := live_action if live_action.is_valid() else func(): equip.call(id)
		var queued := is_live_weapon and queued_id == id
		var button := widgets._button("QUEUED" if queued else ("SWAP" if replaces else "EQUIP"), act, true)
		button.name = "Equip_%s" % id
		var eligible := bool(current_selection.get("selected", {}).get("equip_eligible", true))
		var available := (can_act and eligible) or live_action.is_valid()
		var tip := "Replace equipped gear and return it to Pack." if replaces else "Equip in the empty slot."
		if not available:
			tip = lock_hint
			if is_live_weapon:
				tip = "This weapon is unavailable for a live swap." if queued_id.is_empty() else InventoryScreen.LIVE_SWAP_QUEUED
			if can_act and not eligible:
				tip = "This character cannot use that item."
			_block_action(tip)
		elif is_live_weapon:
			tip = "Swap after the current action."
		current_selection["can_equip"] = available
		button.tooltip_text = tip
		View._compact(button, "equip")
		Widgets.set_disabled(button, not available)
		_add_action(button)
		var transfer: Callable = actions.get("transfer_stash", Callable())
		if show_stash and transfer.is_valid():
			var store := View._stash_button(widgets, transfer, id, true, can_act and not stash_full)
			if store.disabled:
				store.tooltip_text = lock_hint if not can_act else "Shared Stash is full."
				_block_action(store.tooltip_text)
			_add_action(store)

	func _add_withdraw(id: String) -> void:
		var transfer: Callable = actions.get("transfer_stash", Callable())
		if not transfer.is_valid():
			return
		var take := View._stash_button(widgets, transfer, id, false, can_act and not pack_full)
		if take.disabled:
			take.tooltip_text = lock_hint if not can_act else "Pack is full."
			_block_action(take.tooltip_text)
		current_selection["can_take"] = not take.disabled
		_add_action(take)

	func _block_action(reason: String) -> void:
		if String(current_selection["lock_reason"]).is_empty():
			current_selection["lock_reason"] = reason
		if not action_hint.text.contains(reason):
			action_hint.text += ("\n" if not action_hint.text.is_empty() else "") + reason
		action_hint.show()

	func _add_action(button: Button) -> void:
		button.gui_input.connect(zone_input.bind(button))
		action_box.add_child(button)

	## Arrow keys walk every control of the popup: grid cells by row and column, then the item
	## actions, the equipment rows and Close. An edge with nothing beyond it keeps the focus.
	func nav_input(event: InputEvent, source: Control) -> bool:
		var step := Vector2i.ZERO
		if event.is_action_pressed(&"ui_left", true):
			step = Vector2i.LEFT
		elif event.is_action_pressed(&"ui_right", true):
			step = Vector2i.RIGHT
		elif event.is_action_pressed(&"ui_up", true):
			step = Vector2i.UP
		elif event.is_action_pressed(&"ui_down", true):
			step = Vector2i.DOWN
		if step == Vector2i.ZERO:
			return false
		source.accept_event()
		var target := _neighbor(source, step)
		if target != null and target.focus_mode != Control.FOCUS_NONE:
			target.grab_focus()
		return true

	func _neighbor(source: Control, step: Vector2i) -> Control:
		if source is CellButton:
			return _cell_neighbor(source as CellButton, step)
		var actions_now := _focusable_actions()
		var rows := _equipment_rows()
		if source == close_button:
			if step == Vector2i.DOWN and not rows.is_empty():
				return rows[0][0]
			return _grid_entry() if step == Vector2i.DOWN or step == Vector2i.LEFT else null
		var at := actions_now.find(source)
		if at >= 0:
			if step == Vector2i.LEFT:
				return actions_now[at - 1] if at > 0 else _grid_entry()
			if step == Vector2i.RIGHT:
				if at + 1 < actions_now.size():
					return actions_now[at + 1]
				return rows[0][0] if not rows.is_empty() else close_button
			return _grid_entry() if step == Vector2i.UP else null
		for row: int in rows.size():
			var column: int = rows[row].find(source)
			if column < 0:
				continue
			if step == Vector2i.LEFT:
				return rows[row][column - 1] if column > 0 else _grid_entry()
			if step == Vector2i.RIGHT:
				return rows[row][column + 1] if column + 1 < rows[row].size() else null
			if step == Vector2i.UP and row == 0:
				return close_button
			var next := row + step.y
			return rows[next][mini(column, rows[next].size() - 1)] if next < rows.size() else null
		return null

	@warning_ignore("integer_division")
	func _cell_neighbor(cell: CellButton, step: Vector2i) -> Control:
		var grid := cell.get_parent()
		var count := grid.get_child_count()
		var index := cell.get_index()
		var column := index % COLUMNS
		var row := index / COLUMNS
		var in_stash: bool = grids.size() > 1 and grid == grids[1]
		if step == Vector2i.LEFT:
			return grid.get_child(index - 1) if column > 0 else null
		if step == Vector2i.RIGHT:
			if column + 1 < COLUMNS and index + 1 < count:
				return grid.get_child(index + 1)
			return _side_entry()
		if step == Vector2i.UP:
			if row > 0:
				return grid.get_child(index - COLUMNS)
			if not in_stash or grids[0].get_child_count() == 0:
				return close_button
			var last: int = grids[0].get_child_count() - 1
			return grids[0].get_child(mini(last - last % COLUMNS + column, last))
		if index + COLUMNS < count:
			return grid.get_child(index + COLUMNS)
		if (count - 1) / COLUMNS > row:
			return grid.get_child(count - 1)
		if not in_stash and grids.size() > 1 and grids[1].get_child_count() > 0:
			return grids[1].get_child(mini(column, grids[1].get_child_count() - 1))
		return _side_entry()

	## Where the Right and Down edges of a grid lead.
	func _side_entry() -> Control:
		var actions_now := _focusable_actions()
		if not actions_now.is_empty():
			return actions_now[0]
		var rows := _equipment_rows()
		return rows[0][0] if not rows.is_empty() else close_button

	## The selected cell, else the first filled cell.
	func _grid_entry() -> Control:
		if cells.has(selected_id):
			return cells[selected_id]
		for grid: Node in grids:
			if grid.get_child_count() > 0:
				return grid.get_child(0)
		return null

	func _focusable_actions() -> Array:
		var found: Array = []
		var candidates := action_box.get_children()
		if salvage_button != null:
			candidates.append(salvage_button)
		candidates.append_array([preview, protect, source_button])
		for child: Node in candidates:
			var button := child as Button
			if button.is_visible_in_tree() and button.focus_mode != Control.FOCUS_NONE:
				found.append(button)
		return found

	func _equipment_rows() -> Array:
		var rows: Array = []
		for plate: Node in slot_list.get_children():
			var row: Array = plate.find_children("*", "Button", true, false).filter(
				func(node: Node) -> bool: return (node as Button).focus_mode != Control.FOCUS_NONE)
			if not row.is_empty():
				rows.append(row)
		return rows

	## Tab stops once per grid, then visits each comparison, item and equipment control.
	func zone_input(event: InputEvent, source: Control) -> void:
		if source == compare_scroll:
			if _scroll_input(event, compare_scroll):
				return
		elif nav_input(event, source):
			return
		# Shift+Tab also matches the shift-less "next" action, so test "previous" first.
		var backward := event.is_action_pressed(&"ui_focus_prev")
		var forward := not backward and event.is_action_pressed(&"ui_focus_next")
		if not forward and not backward:
			return
		var order: Array = [close_button]
		for grid: Control in grids:
			if grid.get_child_count() > 0:
				var cell: Control = cells.get(selected_id)
				if cell != null and cell.get_parent() == grid:
					order.append(cell)
				else:
					order.append(grid.get_child(0))
		if columns.is_visible_in_tree():
			if comparison_modes.visible:
				order.append_array([changes_button, rolls_button])
			var range_bar := compare_scroll.get_v_scroll_bar()
			if comparison_modes.visible or source == compare_scroll or range_bar.max_value > range_bar.page:
				order.append(compare_scroll)
		order.append_array(_focusable_actions())
		for row: Array in _equipment_rows():
			order.append_array(row)
		var index := order.find(source)
		if index >= 0:
			order[posmod(index + (1 if forward else -1), order.size())].grab_focus()
			source.accept_event()

	func _scroll_input(event: InputEvent, scroll: ScrollContainer) -> bool:
		var range_bar := scroll.get_v_scroll_bar()
		var step := 0.0
		if event.is_action_pressed(&"ui_up", true):
			step = -32.0
		elif event.is_action_pressed(&"ui_down", true):
			step = 32.0
		elif event.is_action_pressed(&"ui_page_up", true):
			step = -range_bar.page
		elif event.is_action_pressed(&"ui_page_down", true):
			step = range_bar.page
		if step == 0.0:
			return false
		range_bar.value += step
		scroll.accept_event()
		return true

	func _open_preview() -> void:
		if confirmation != null or gear_quote.is_empty() or not gear_row.is_visible_in_tree():
			return
		var lines := PackedStringArray()
		for entry: Dictionary in gear_quote["comparison"]:
			var stat := StringName(entry["stat_id"])
			var kind := StringName(entry["kind"])
			var line := "%s   %s" % [_stat_name(stat), _stat_amount(stat, kind, entry["current"])]
			if gear_quote["level"] < gear_quote["cap"]:
				line += " → " + _stat_amount(stat, kind, entry["next"])
				if entry["current"] == entry["next"] and int(entry.get("first_change", 0)) > 0:
					line += "   ·   Changes at +%d" % entry["first_change"]
			lines.append(line)
		var title := "%s #%s" % [_typed_name(current_selection["selected"]["template_id"]), selected_id.trim_prefix("item_")]
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		confirmation = GearPreview.open(popup, widgets, title, gear_quote, lines,
			_commit_gear.bind(&"enhance", gear_quote), cancel_preview)
		var scroll := confirmation.find_child("GearStatsScroll", true, false) as ScrollContainer
		scroll.gui_input.connect(_scroll_input.bind(scroll))
		confirmation.find_child("CancelEnhance", true, false).grab_focus()

	func cancel_preview() -> bool:
		if confirmation == null or confirmation.name != &"GearPreview":
			return false
		confirmation.hide()
		confirmation.queue_free()
		confirmation = null
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		preview.grab_focus()
		return true

	func _commit_gear(operation: StringName, quote: Dictionary) -> void:
		if not panel.is_inside_tree() or quote != gear_quote or gear_quote.is_empty():
			return
		if operation == &"enhance" and (not quote["reason"].is_empty() or quote["level"] >= quote["cap"]
				or not cancel_preview()):
			return
		if confirmation == null:
			gear_quote = {}
			actions["commit_gear"].call(quote, operation)

	func _on_salvage_pressed() -> void:
		var request: Callable = actions.get("request_pack_salvage", Callable())
		if request.is_valid() and not salvage_quote.is_empty():
			request.call(salvage_quote.duplicate(), salvage_button.get_global_rect())

	## Applies the viewport-derived geometry. Runs on the root's `resized` only; no per-frame work.
	func relayout(viewport: Vector2) -> void:
		if viewport.x < 64.0 or viewport.y < 64.0:
			return
		var next := Layout.compute(viewport, show_stash)
		if next == geometry:
			return
		geometry = next
		var cell: float = next["cell"]
		var gap: int = next["gap"]
		panel.custom_minimum_size = next["content"]
		for grid: GridContainer in grids:
			grid.add_theme_constant_override("h_separation", gap)
			grid.add_theme_constant_override("v_separation", gap)
		for backdrop: SlotBackdrop in backdrops:
			backdrop.configure(backdrop.slots, cell, gap)
		for grid: GridContainer in grids:
			for child: Node in grid.get_children():
				(child as CellButton).place(cell)
			var backdrop_slots: int = grid.get_meta("slots")
			grid.get_parent().custom_minimum_size = Vector2(
				COLUMNS * cell + (COLUMNS - 1) * gap, ceili(float(backdrop_slots) / COLUMNS) * (cell + gap) - gap)
		equipment_column.custom_minimum_size.x = next["equipment_width"]
		var scale_factor: float = next["scale"]
		for icon: Control in slot_icons:
			var edge := roundf(52.0 * scale_factor)
			icon.custom_minimum_size = Vector2(edge, edge)
		selected_rolls.fit(scale_factor)
		equipped_rolls.fit(scale_factor)
		selected_header.fit(scale_factor)
		equipped_header.fit(scale_factor)

	func on_root_resized(root: Control) -> void:
		relayout(root.size)

	static func _compact(button: Button, glyph: String = "") -> void:
		InventoryScreen.compact(button)
		if not glyph.is_empty():
			button.icon = Look.icon(glyph)
			button.add_theme_constant_override(&"icon_max_width", 22)

	static func _stash_button(widgets: Widgets, action: Callable, id: String, deposit: bool,
			enabled: bool) -> Button:
		var button := widgets._button("STORE" if deposit else "TAKE", func(): action.call(id, deposit))
		button.name = ("Deposit_" if deposit else "Withdraw_") + id
		button.tooltip_text = "Move to Shared Stash." if deposit else "Move to Pack."
		View._compact(button, "chest" if deposit else "bag")
		Widgets.set_disabled(button, not enabled)
		return button

	static func _typed_name(id: StringName) -> String:
		return ItemNames.of(String(id))

	static func _typed_look(row: Dictionary, slot: String) -> GearDisplay.Entry:
		var id := StringName(row.get("template_id", ""))
		var look := GearDisplay.describe(id, StringName(slot))
		if not row.is_empty():
			look.display_name = View._typed_name(id)
			look.tier = int(row.get("tier", 0))
			look.description = String(row.get("quality_id", "")).capitalize()
			look.quality = StringName(str(row.get("quality_id", "")))
			look.known = true
		return look

	## Ordered (stat, kind, value) entries: the main rolls first, then the affixes, matching
	## the text lines below the two header lines.
	static func _roll_entries(row: Dictionary) -> Array:
		var entries: Array = []
		for group: String in ["main_rolls", "affixes"]:
			for roll: Dictionary in row.get(group, []):
				entries.append({"stat": StringName(roll["stat_id"]), "kind": StringName(roll["kind"]),
					"value": int(roll["value"])})
		return entries

	static func _stat_totals(row: Dictionary) -> Dictionary:
		var totals: Dictionary = {}
		for entry: Dictionary in View._roll_entries(row):
			var key := "%s|%s" % [entry["stat"], entry["kind"]]
			totals[key] = int(totals.get(key, 0)) + int(entry["value"])
		return totals

	static func _show_column(column: RollColumn, caption: String, row: Dictionary,
			slot_if_empty: String = "", mismatched: bool = false) -> void:
		if row.is_empty():
			var status := "Different slot" if mismatched else "Empty slot"
			column.configure(caption + "\n" + status, 2, caption, status, "", VoidTokens.INK_MUTED, [])
			column.empty_slot = slot_if_empty
			if column.icon_node != null:
				column.icon_node.visible = false
			column.queue_redraw()
			return
		var slot := String(row["slot_id"])
		var look := View._typed_look(row, slot)
		var quality := String(row["quality_id"])
		var number := String(row["item_instance_id"]).trim_prefix("item_")
		var text_value := "%s · %s\n%s #%s · %s" % [
			caption, Widgets.humanize(slot), look.display_name, number, quality.capitalize()]
		var shown := [] if column.header_only else View._roll_entries(row)
		if not column.header_only:
			text_value = View._roll_text(caption, row)
		column.configure(text_value, 2, caption, "%s #%s" % [look.display_name, number],
			"%s · %s" % [quality.capitalize(), GearIcon.tier_name(look.tier)],
			QUALITY_TINTS.get(quality, GearIcon.tier_color(look.tier)).lerp(Color.WHITE, 0.15), shown)
		View._show_icon(column, row)

	static func _show_icon(column: RollColumn, row: Dictionary) -> void:
		if column.icon_node == null:
			return
		var slot := String(row.get("slot_id", "weapon"))
		column.icon_node.set("entry", View._typed_look(row, slot))
		column.icon_node.set("ghost", row.is_empty() or int(row.get("tier", 0)) == 0)
		column.icon_node.queue_redraw()

	static func _roll_text(caption: String, row: Dictionary) -> String:
		if row.is_empty():
			return caption + "\nEmpty slot"
		var slot := String(row["slot_id"])
		var look := View._typed_look(row, slot)
		var id := String(row["item_instance_id"]).trim_prefix("item_")
		var lines := PackedStringArray([caption + " · " + Widgets.humanize(slot),
			"%s #%s · %s" % [look.display_name, id, String(row["quality_id"]).capitalize()]])
		for group: String in ["main_rolls", "affixes"]:
			for roll: Dictionary in row.get(group, []):
				var amount: int = int(roll["value"])
				var stat := StringName(roll["stat_id"])
				var value := _stat_amount(stat, StringName(roll["kind"]), amount)
				var name := _stat_name(stat)
				var affix := String(roll["affix_id"])
				if not affix.is_empty():
					name = "%s · %s" % [Widgets.humanize(affix), name]
					value += " · " + affix
				lines.append("%s: %s" % [name, value])
		return "\n".join(lines)


	static func _detail_label(text: String) -> Label:
		var label := Label.new()
		label.theme_type_variation = &"MutedLabel"
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", 16)
		return label


	static func _compare_pair() -> HBoxContainer:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", DETAIL_GAP)
		return pair



	static func _stat_name(stat: StringName) -> String:
		return STAT_NAMES.get(String(stat), Widgets.humanize(String(stat)))


	static func _stat_amount(stat: StringName, kind: StringName, amount: int,
			difference: bool = false, signed_value: bool = true) -> String:
		var ratio := kind == StatRegistry.PERCENT_BPS or stat in [
			StatRegistry.ATTACK_SPEED, StatRegistry.CAST_SPEED, StatRegistry.PROJECTILE_SPEED,
			StatRegistry.COOLDOWN_REDUCTION]
		var value := str(amount)
		if ratio:
			value = Widgets.progression_points(amount, 100) + (" pp" if difference else "%")
		elif stat == StatRegistry.MOVE_SPEED:
			value += " units/s"
		return ("+" if signed_value and amount > 0 else "") + value


	## A detached, ordered union: selected main rolls, selected affixes, then worn-only keys.
	static func comparison_rows(selected: Dictionary, equipped: Dictionary) -> Array[Dictionary]:
		var rows: Array[Dictionary] = []
		if (selected.is_empty() or equipped.is_empty() or selected.get("slot_id") != equipped.get("slot_id")
				or selected.get("item_instance_id") == equipped.get("item_instance_id")):
			return rows
		var incoming := _stat_totals(selected)
		var worn := _stat_totals(equipped)
		var order := incoming.duplicate()
		order.merge(worn)
		for key: String in order:
			var stat := StringName(key.get_slice("|", 0))
			var kind := StringName(key.get_slice("|", 1))
			var name := _stat_name(stat)
			var selected_present := incoming.has(key)
			var equipped_present := worn.has(key)
			var lhs := int(incoming.get(key, 0))
			var rhs := int(worn.get(key, 0))
			var delta := lhs - rhs
			var difference := name + " · Same"
			if delta != 0:
				if selected_present and equipped_present:
					difference = name + " " + _stat_amount(stat, kind, delta, true)
				else:
					difference = "%s %s %s" % ["Gain" if delta > 0 else "Lose",
						_stat_amount(stat, kind, absi(delta), true, false), name]
			rows.append({"stat_id": stat, "kind": kind, "name": name, "delta": delta,
				"selected": _stat_amount(stat, kind, lhs) if selected_present else "—",
				"equipped": _stat_amount(stat, kind, rhs) if equipped_present else "—",
				"difference": difference})
		return rows


## Detached comparison rows for the same occupied slot.
static func comparison_rows(selected: Dictionary, equipped: Dictionary) -> Array[Dictionary]:
	return View.comparison_rows(selected, equipped)


## Strict dominance inside one slot (and one weapon family): every stat of the
## equipped item is matched or beaten and at least one total is higher. No stat
## weighting is invented.
static func is_upgrade(row: Dictionary, equipped: Dictionary) -> bool:
	if (equipped.is_empty() or row.get("slot_id") != equipped.get("slot_id")
			or row.get("weapon_family", "") != equipped.get("weapon_family", "")
			or row.get("item_instance_id") == equipped.get("item_instance_id")):
		return false
	var mine := View._stat_totals(row)
	var worn := View._stat_totals(equipped)
	var better := false
	for key: String in worn:
		if int(mine.get(key, 0)) < int(worn[key]):
			return false
	for key: String in mine:
		if int(mine[key]) < int(worn.get(key, 0)):
			return false
		if int(mine[key]) > int(worn.get(key, 0)):
			better = true
	return better


## Same Layout math, exposed for the composition root and tests.
static func layout_for(viewport: Vector2, with_stash: bool) -> Dictionary:
	return Layout.compute(viewport, with_stash)


## Returns {"root": modal Control to mount over the whole screen, "panel": PackAndEquipment,
## "scroll": equipment slot scroll, "loadout_feedback": Label, "inspect": Callable(detail)}.
static func build(model: Dictionary, profile_ready: bool, widgets: Widgets, actions: Dictionary,
		new_pack_item: String = "") -> Dictionary:
	var state := String(model.get("app_state", ""))
	var failed := state == "FAILED"
	var can_act := profile_ready and not failed and bool(model.get("equipment_editable", true))
	var stash_action: Callable = actions.get("transfer_stash", Callable())
	var show_stash := state == "MENU" and stash_action.is_valid()
	var live := profile_ready and not failed and bool(model.get("live_weapon_enabled", false))
	var queued_id := String(model.get("live_weapon_pending_item", "")) if live else ""
	var inventory: Array = model.get("inventory", [])
	var stash: Array = model.get("stash", []) if show_stash else []
	var full := inventory.size() >= V101ProfileItems.PACK_CAPACITY
	var stash_full := stash.size() >= V101ProfileItems.SHARED_STASH_CAPACITY
	var warn_stash_at_header: bool = (show_stash and stash_full and not full
		and model.get("w2_reward_mode") == "approved_trial")
	var equipment: Dictionary = model.get("equipment", {})
	var lock_hint: String = (InventoryScreen.LOADOUT_LOCK_MESSAGE if state != "MENU"
		else "Select an available Base character to change gear.")
	if live:
		lock_hint = InventoryScreen.LIVE_WEAPON_ONLY

	var view := View.new()
	view.widgets = widgets
	view.actions = actions
	view.inspect = actions.get("inspect_item", Callable())
	view.can_act = can_act
	view.live = live
	view.queued_id = queued_id
	view.show_stash = show_stash
	view.stash_full = stash_full
	view.pack_full = full
	view.lock_hint = lock_hint
	view.equipment = equipment
	var compare: Callable = actions.get("compare_rows", Callable())
	if compare.is_valid():
		view.compared = compare.call((inventory + stash).map(
			func(entry: Dictionary) -> String: return String(entry.get("item_instance_id", ""))))
	for entry: Dictionary in inventory:
		view.packed[String(entry.get("item_instance_id", ""))] = entry
	for entry: Dictionary in stash:
		view.stashed[String(entry.get("item_instance_id", ""))] = entry

	var root := Control.new()
	root.name = "PackPopup"
	view.popup = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.z_index = POPUP_Z_INDEX
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_meta("pack_view", view)
	var scrim := ColorRect.new()
	scrim.name = "PackScrim"
	scrim.color = Color(0.02, 0.03, 0.05, 0.98)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(scrim)
	var center := CenterContainer.new()
	center.name = "PackCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := Surface.new()
	panel.name = "PackAndEquipment"
	panel.add_theme_constant_override("separation", 10)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	view.panel = panel
	center.add_child(panel)
	var first_layout := Layout.compute(Vector2(1920.0, 1080.0), show_stash)
	panel.custom_minimum_size = first_layout["content"]

	# --- Title, capacity and close -------------------------------------------------------
	var header := HBoxContainer.new()
	header.name = "InventoryHeader"
	header.add_theme_constant_override("separation", 12)
	header.custom_minimum_size.y = HEADER_HEIGHT
	header.add_child(Look.glyph("chest", 30.0, VoidTokens.GOLD_BRIGHT))
	var title := widgets.styled_label("PACK & EQUIPMENT", &"HeadingLabel")
	title.name = "PackTitle"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	var guide_hint := widgets.styled_label("", &"MutedLabel")
	guide_hint.name = "GuideHint"
	guide_hint.clip_text = true
	guide_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	guide_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	guide_hint.hide()
	header.add_child(guide_hint)
	var header_space := Control.new()
	header_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_space)
	guide_hint.visibility_changed.connect(func(): header_space.visible = not guide_hint.visible)
	var capacity := widgets.chip("%d / %d" % [inventory.size(), V101ProfileItems.PACK_CAPACITY],
		&"ChipDanger" if full else &"ChipGold")
	capacity.name = "CapacityChip"
	capacity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(capacity)
	if actions.has("stop_filter"):
		var stop := Button.new()
		stop.text = "STOP AUTO-SALVAGE"
		stop.theme_type_variation = &"Button"
		stop.pressed.connect(func():
			if actions.stop_filter.call():
				stop.text = "FILTER OFF"
				stop.disabled = true)
		header.add_child(stop)
	var close_action: Callable = actions.get("close_pack", Callable())
	if not close_action.is_valid():
		close_action = root.hide
	var close := widgets._button("CLOSE", close_action)
	close.name = "PackClose"
	close.custom_minimum_size = Vector2(120.0, 44.0)
	close.tooltip_text = "Close the Pack (Escape)."
	close.icon = Look.icon("leave")
	close.add_theme_constant_override(&"icon_max_width", 22)
	view.close_button = close
	close.gui_input.connect(view.zone_input.bind(close))
	header.add_child(close)
	panel.add_child(header)
	if warn_stash_at_header:
		panel.add_child(_notice("Shared Stash is full.", "Shared Stash is full. Take an item to make space.",
			true, "bag", "SharedStashFullHint"))

	var body := HBoxContainer.new()
	body.name = "PackBody"
	body.add_theme_constant_override("separation", int(COLUMN_GAP))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(body)

	# --- Left: Pack grid and (menu only) Shared Stash grid ------------------------------------
	var left := VBoxContainer.new()
	left.name = "PackColumn"
	left.add_theme_constant_override("separation", 6)
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(left)
	left.add_child(_heading(widgets, "PACK", "PackHeading"))
	left.add_child(_grid(view, "PackGrid", inventory, PACK_CELLS, "Item_", new_pack_item))
	if show_stash:
		_add_stash_section(left, stash, view, widgets)

	# --- Middle: stats, notices, comparison and actions ---------------------------------------
	var middle := VBoxContainer.new()
	middle.name = "DetailColumn"
	middle.add_theme_constant_override("separation", 8)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	var strip := StatStrip.new()
	strip.name = "StatRow"
	strip.show_stats(model.get("stats", {}))
	middle.add_child(strip)

	# Notices live in this column, never under the grids, so the grids keep their height.
	if show_stash and stash_full and not warn_stash_at_header:
		var message := "Shared Stash and Pack are full." if full else "Shared Stash is full."
		var tip := ("Shared Stash and Pack are full. TAKE needs a free Pack slot." if full
			else "Shared Stash is full. Take an item to make space.")
		middle.add_child(_notice(message, tip, true, "bag", "SharedStashFullHint"))
	if full:
		var how := (" Salvage an item to make room. Weapon SWAP still works in place." if live
			else " Store an item in Shared Stash or salvage one to make room." if show_stash and not stash_full
			else " Shared Stash is also full." if show_stash else " Salvage an item to make room.")
		middle.add_child(_notice("Pack full. Drops stay on the floor.",
			"Pack full. New drops stay on the arena floor for this run (at most %d; the oldest goes first)." \
			% FloorLoot.CAPACITY + how, true, "chest", "TypedPackCapacityHint"))
	var guide_text := ""
	var guide_tip := ""
	if not queued_id.is_empty():
		guide_text = "Swap queued."
		guide_tip = InventoryScreen.LIVE_SWAP_QUEUED
	elif live:
		guide_text = "Only Weapon swaps in battle."
		guide_tip = InventoryScreen.LIVE_WEAPON_ONLY
	elif not can_act:
		guide_text = "Gear is locked during a run." if state != "MENU" else "Pick an available Base character."
		guide_tip = lock_hint
	var guide := _notice(guide_text, guide_tip, not can_act and not live, "lock" if not can_act else "equip", "")
	guide.get_child(0).get_child(1).name = "PackLoadoutGuide"
	guide.visible = not guide_text.is_empty()
	middle.add_child(guide)
	var loadout_feedback := widgets.styled_label("", &"BodyLabel")
	loadout_feedback.name = "PackLoadoutFeedback"
	loadout_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loadout_feedback.custom_minimum_size.x = 60.0
	loadout_feedback.hide()
	middle.add_child(loadout_feedback)

	# Not tied to can_act: gear is locked during a run, salvage is not.
	var request_salvage: Callable = actions.get("request_pack_salvage", Callable()) \
		if profile_ready and not failed else Callable()
	var detail_box := _detail_card(view, widgets, request_salvage.is_valid())
	middle.add_child(detail_box)
	var salvage_prompt: Dictionary = model.get("salvage_confirmation", {}) if request_salvage.is_valid() else {}
	if not salvage_prompt.is_empty():
		detail_box.hide()
		view.confirmation = _salvage_confirmation_panel(widgets, actions, salvage_prompt)
		middle.add_child(view.confirmation)
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		view.confirmation.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED

	# --- Right: equipment slots ------------------------------------------------------------
	var right := VBoxContainer.new()
	right.name = "EquipmentColumn"
	right.add_theme_constant_override("separation", 6)
	right.custom_minimum_size.x = first_layout["equipment_width"]
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.equipment_column = right
	body.add_child(right)
	right.add_child(_heading(widgets, "EQUIPPED", "EquipmentHeading"))
	if full and can_act and not equipment.is_empty():
		var full_hint := widgets.styled_label(UNEQUIP_FULL_HINT, &"MutedLabel")
		full_hint.name = "UnequipFullHint"
		full_hint.add_theme_color_override("font_color", VoidTokens.DANGER)
		full_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		full_hint.custom_minimum_size.x = 60.0
		right.add_child(full_hint)
	var slot_scroll := ScrollContainer.new()
	slot_scroll.name = "EquipmentSlotsScroll"
	slot_scroll.custom_minimum_size.y = 120.0
	slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	slot_scroll.follow_focus = true
	right.add_child(slot_scroll)
	var slot_list := VBoxContainer.new()
	slot_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_list.add_theme_constant_override("separation", 6)
	slot_scroll.add_child(slot_list)
	var request_unequip: Callable = actions["unequip"]
	var inspect: Callable = view.inspect
	for slot_key: Variant in model.get("equipment_slots", []):
		var slot := String(slot_key)
		var equipped: Dictionary = equipment.get(slot, {})
		slot_list.add_child(_slot_card(view, widgets, slot, equipped, can_act, lock_hint, inspect, request_unequip))
	view.slot_list = slot_list
	view.present({})
	root.resized.connect(view.on_root_resized.bind(root))
	view.relayout(Vector2(1920.0, 1080.0))
	return {"root": root, "panel": panel, "scroll": slot_scroll, "loadout_feedback": loadout_feedback,
		"inspect": view.present}


## Detached read of the item and actions the Pack is currently displaying.
static func selection(root: Control) -> Dictionary:
	if not is_instance_valid(root):
		return {}
	var view: View = root.get_meta("pack_view", null)
	return view.current_selection.duplicate(true) if view != null else {}


## Preserve the same item or its grid position across replacement of the modal.
static func focus_anchor(root: Control) -> Dictionary:
	if not is_instance_valid(root):
		return {}
	var view: View = root.get_meta("pack_view", null)
	if view == null or view.selected_id.is_empty():
		return {}
	var cell: CellButton = view.cells.get(view.selected_id)
	return {"id": view.selected_id, "grid": view.grids.find(cell.get_parent()) if cell != null else -1,
		"index": cell.get_index() if cell != null else -1,
		"equipped": view.current_selection.get("equipped", {}).get("item_instance_id", ""),
		"show_changes": view.changes.visible, "scroll": view.compare_scroll.scroll_vertical}


static func set_focus_anchor(root: Control, anchor: Dictionary) -> void:
	if is_instance_valid(root) and root.has_meta("pack_view"):
		var view: View = root.get_meta("pack_view")
		view.focus_fallback = anchor
		var equipped: Dictionary = view.current_selection.get("equipped", {})
		if anchor.get("id") == view.selected_id and anchor.get("equipped") == equipped.get("item_instance_id", ""):
			view._set_changes(bool(anchor["show_changes"]))
			view.compare_scroll.set_deferred(&"scroll_vertical", int(anchor["scroll"]))


static func cancel_preview(root: Control) -> bool:
	if not is_instance_valid(root):
		return false
	var view: View = root.get_meta("pack_view", null)
	return view != null and view.cancel_preview()


static func allows_focus(root: Control, target: Control) -> bool:
	if not is_instance_valid(root):
		return true
	var view: View = root.get_meta("pack_view", null)
	return root.is_ancestor_of(target) and (view == null or view.confirmation == null or view.confirmation.is_ancestor_of(target))


## A confirmation owns focus. Otherwise restore the exact instance, its nearest
## surviving grid position, an available cell, or Close.
static func default_focus(root: Control) -> Control:
	var view: View = root.get_meta("pack_view", null)
	if view != null:
		if view.confirmation != null:
			return view.confirmation.find_child("Cancel*", true, false) as Control
		var id := view.selected_id
		if id.is_empty():
			id = String(view.focus_fallback.get("id", ""))
		if view.cells.has(id):
			return view.cells[id]
		if not id.is_empty():
			var inspect := root.find_child("Inspect_" + id, true, false) as Control
			if inspect != null:
				return inspect
		var grid_index := int(view.focus_fallback.get("grid", -1))
		if grid_index >= 0 and grid_index < view.grids.size():
			var grid: Control = view.grids[grid_index]
			if grid.get_child_count() > 0:
				return grid.get_child(clampi(int(view.focus_fallback["index"]), 0, grid.get_child_count() - 1))
		return view._grid_entry() if view._grid_entry() != null else view.close_button
	return root.find_child("PackClose", true, false) as Control


static func _heading(widgets: Widgets, caption: String, node_name: String) -> Label:
	var label := widgets.styled_label(caption, &"MutedLabel")
	label.name = node_name
	return label


## Compact notice: glyph plus one short line; the long explanation is the tooltip. The returned
## panel's HBox holds the glyph (0) and the Label (1).
static func _notice(text: String, tip: String, warn: bool, glyph: String, node_name: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = &"ChipDanger" if warn else &"Chip"
	box.tooltip_text = tip
	if not node_name.is_empty():
		box.name = node_name
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(Look.glyph(glyph, 20.0, VoidTokens.DANGER if warn else VoidTokens.INK_MUTED))
	var label := Label.new()
	label.theme_type_variation = &"MutedLabel"
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 60.0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if warn:
		label.add_theme_color_override("font_color", VoidTokens.DANGER)
	row.add_child(label)
	box.add_child(row)
	return box


static func _grid(view: View, grid_name: String, items: Array, slots: int, item_prefix: String,
		new_item: String) -> Control:
	var holder := StackBox.new()
	holder.name = grid_name + "Holder"
	var backdrop := SlotBackdrop.new()
	backdrop.name = grid_name + "Slots"
	backdrop.configure(maxi(slots, items.size()), CELL_DEFAULT, 8)
	holder.add_child(backdrop)
	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	holder.add_child(grid)
	_fill_grid(grid, backdrop, items, slots, item_prefix, view, new_item)
	view.grids.append(grid)
	view.backdrops.append(backdrop)
	return holder


## Filled cells only. The grid always shows `slots` frames (the backdrop draws every outline, meta
## "slots" records the count), so the 30/24 shape needs no placeholder nodes: the grid fills in order.
static func _fill_grid(grid: GridContainer, backdrop: SlotBackdrop, items: Array, slots: int,
		item_prefix: String, view: View, new_item: String) -> void:
	grid.set_meta("slots", maxi(slots, items.size()))
	for index: int in items.size():
		var entry: Dictionary = items[index]
		var id := String(entry.get("item_instance_id", ""))
		var cell := _item_cell(entry, id, item_prefix, view, id == new_item)
		grid.add_child(cell)
		cell.bind(backdrop, index)
		view.cells[id] = cell


static func _item_cell(entry: Dictionary, id: String, prefix: String, view: View, is_new: bool) -> CellButton:
	var look := View._typed_look(entry, String(entry.get("slot_id", "")))
	var quality := String(entry.get("quality_id", ""))
	var cell := CellButton.new()
	cell.name = prefix + id
	cell.tint = QUALITY_TINTS.get(quality, GearIcon.tier_color(look.tier))
	cell.set_meta("tint", cell.tint)
	cell.set_meta("item_id", id)
	var number := id.trim_prefix("item_")
	var copy := ("#" + number) if id.begins_with("item_") and number.is_valid_int() else ""
	cell.tooltip_text = "%s%s · %s · %s" % [look.display_name, (" " + copy) if not copy.is_empty() else "",
		quality.capitalize(), GearIcon.tier_name(look.tier)]
	cell.accessibility_name = cell.tooltip_text
	var icon: Control = GearIcon.create(look, CELL_DEFAULT * 0.64, look.tier == 0)
	icon.name = "ItemIcon"
	cell.add_child(icon)
	cell.icon_node = icon
	if not copy.is_empty():
		var number_label := Label.new()
		number_label.name = "ItemCopyNumber"
		number_label.text = copy
		number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(number_label)
		cell.copy_label = number_label
	if is_new:
		cell.accessibility_description = "New item."
		var tag := Label.new()
		tag.name = "NewLoot_%s" % id
		tag.text = "NEW"
		tag.label_settings = Look.settings("new", 15, VoidTokens.GOLD_BRIGHT)
		tag.add_theme_stylebox_override(&"normal", _new_ribbon())
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Overhangs the cell's top-right corner into the grid gap so the icon stays readable.
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		tag.offset_left = 8.0
		tag.offset_right = 8.0
		tag.offset_top = -12.0
		tag.offset_bottom = -12.0
		tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		tag.grow_vertical = Control.GROW_DIRECTION_END
		cell.add_child(tag)
	# Pack rows carry no rolls; ask the read-only detail once per cell at build time.
	var detail: Dictionary = view.compared.get(id, {})
	if is_upgrade(detail.get("selected", {}), detail.get("equipped", {})):
		var cue := UpgradeCue.new()
		cue.name = "Upgrade_%s" % id
		cell.add_child(cue)
		cell.tooltip_text += " · Upgrade: no stat lower than equipped"
		cell.accessibility_description += " Upgrade: no stat lower than equipped."
	cell.place(CELL_DEFAULT)
	cell.focus_entered.connect(view.select.bind(id))
	cell.pressed.connect(view.select.bind(id))
	cell.gui_input.connect(view.zone_input.bind(cell))
	return cell


static func _new_ribbon() -> StyleBoxTexture:
	var ribbon := Look.frame(Color("2b2210"), VoidTokens.GOLD, 1, 10)
	ribbon.content_margin_left = 7.0
	ribbon.content_margin_right = 7.0
	ribbon.content_margin_top = 1.0
	ribbon.content_margin_bottom = 1.0
	return ribbon


## Selection is a style swap, not a toggle: a toggle flips back on release after a focus-select.
static func _add_stash_section(left: VBoxContainer, stash: Array, view: View, widgets: Widgets) -> void:
	var heading := widgets.styled_label("SHARED STASH  %d / %d" % [
		stash.size(), V101ProfileItems.SHARED_STASH_CAPACITY], &"MutedLabel")
	heading.name = "SharedStashHeading"
	left.add_child(heading)
	left.add_child(_grid(view, "StashGrid", stash, STASH_CELLS, "StashItem_", ""))


static func _inspect_button(widgets: Widgets, inspect: Callable, id: String) -> Button:
	var button := widgets._button("VIEW", func(): inspect.call(id))
	button.name = "Inspect_" + id
	button.tooltip_text = "View this exact item's rolls and compare with its equipped slot."
	View._compact(button)
	return button


## One equipment slot: large item icon, short name, copy number, and the two actions of an equipped
## item. The plate keeps the legacy shape (panel > row > icon) and shares its stylebox.
static func _slot_card(view: View, widgets: Widgets, slot: String, equipped: Dictionary, can_act: bool,
		lock_hint: String, inspect: Callable, request_unequip: Callable) -> PanelContainer:
	var look := View._typed_look(equipped, slot)
	var filled := not equipped.is_empty()
	var plate := PanelContainer.new()
	plate.name = "Slot_%s" % slot
	plate.tooltip_text = "%s: %s" % [Widgets.humanize(slot), look.display_name if filled else "empty"]
	plate.add_theme_stylebox_override(&"panel", _slot_skin(filled))
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 10)
	line.add_theme_constant_override("v_separation", 4)
	plate.add_child(line)
	var icon: Control
	if filled:
		icon = GearIcon.create(look, 52.0, look.tier == 0 and not filled)
	else:
		icon = SlotGhost.new()
		(icon as SlotGhost).glyph = "slot_" + slot
	icon.name = "ItemIcon"
	icon.custom_minimum_size = Vector2(52.0, 52.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.slot_icons.append(icon)
	line.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slot_label := Label.new()
	slot_label.theme_type_variation = &"MutedLabel"
	slot_label.text = Widgets.humanize(slot).to_upper()
	slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(slot_label)
	if filled:
		var name_label := Label.new()
		name_label.text = look.display_name
		name_label.label_settings = Look.settings("slot_name", 20, VoidTokens.INK)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(name_label)
		var number := String(equipped["item_instance_id"]).trim_prefix("item_")
		if String(equipped["item_instance_id"]).begins_with("item_") and number.is_valid_int():
			var copy := Label.new()
			copy.name = "ItemCopyNumber"
			copy.theme_type_variation = &"MutedLabel"
			copy.text = "#" + number
			copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text.add_child(copy)
	line.add_child(text)
	if filled:
		var side := HBoxContainer.new()
		side.add_theme_constant_override("separation", 6)
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if inspect.is_valid():
			var inspect_button := _inspect_button(widgets, inspect, String(equipped["item_instance_id"]))
			inspect_button.gui_input.connect(view.zone_input.bind(inspect_button))
			side.add_child(inspect_button)
		var unequip := widgets._button("UNEQUIP", func(): request_unequip.call(StringName(slot)))
		unequip.name = "Unequip_%s" % slot
		View._compact(unequip)
		Widgets.set_disabled(unequip, not can_act or view.pack_full)
		unequip.gui_input.connect(view.zone_input.bind(unequip))
		if not can_act:
			unequip.tooltip_text = lock_hint
		elif view.pack_full:
			unequip.tooltip_text = UNEQUIP_FULL_HINT
		side.add_child(unequip)
		line.add_child(side)
	return plate


## Shared plate look for filled and empty slots (one cached box per state).
static func _slot_skin(filled: bool) -> StyleBoxTexture:
	var skin := Look.frame(Color("221d12") if filled else Color("17202b"),
		VoidTokens.GOLD if filled else VoidTokens.PANEL_EDGE, 2 if filled else 1)
	skin.content_margin_left = 10.0
	skin.content_margin_right = 10.0
	skin.content_margin_top = 6.0
	skin.content_margin_bottom = 6.0
	return skin


## V2 slot and tier come from the committed projection; family labels use exact template IDs.
static func _salvage_confirmation_panel(widgets: Widgets, actions: Dictionary, quote: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "PackSalvageConfirmation"
	panel.theme_type_variation = &"ChipDanger"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := View._typed_name(StringName(quote["template_id"]))
	var copy_id := String(quote["item_id"]).trim_prefix("item_")
	var label := widgets.styled_label("Permanently salvage %s #%s (%s)?\nReceive +%d Gold and +%d Cogs." % [
		title, copy_id, String(quote["quality_id"]).capitalize(), quote["gold"], quote["cogs"]], &"BodyLabel")
	label.name = "PackSalvageQuote"
	if int(quote.get("level", 0)) > 0:
		label.text += "\nLose all +%d upgrades. No upgrade refund." % quote["level"]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	var token: int = quote["action_id"]
	# Keep the irreversible action on the side opposite the right-aligned
	# detail opener. Focus is still assigned explicitly to Cancel.
	var confirm := widgets._button("CONFIRM SALVAGE", func(): actions["confirm_pack_salvage"].call(token))
	confirm.name = "ConfirmPackSalvage"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(confirm)
	var cancel := widgets._button("CANCEL", func(): actions["cancel_pack_salvage"].call(token))
	cancel.name = "CancelPackSalvage"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(cancel)
	for button: Button in [confirm, cancel]:
		var other := cancel if button == confirm else confirm
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.focus_next
	return panel


## Same-slot comparison (read-only) and the actions for the selected item, in one card.
static func _detail_card(view: View, widgets: Widgets, with_salvage: bool) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "ItemDetail"
	box.theme_type_variation = &"Chip"
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	box.add_child(root)
	var prompt := HBoxContainer.new()
	prompt.name = "ItemPrompt"
	prompt.add_theme_constant_override("separation", 10)
	prompt.add_child(Look.glyph("equip", 28.0, VoidTokens.INK_MUTED))
	var hint := widgets.styled_label("Select an item", &"MutedLabel")
	hint.tooltip_text = "Select an item in the grid to inspect its rolls."
	prompt.add_child(hint)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.prompt = prompt
	root.add_child(prompt)
	view.columns = VBoxContainer.new()
	view.columns.name = "ItemComparison"
	view.columns.add_theme_constant_override("separation", 5)
	view.columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(view.columns)
	_build_comparison(view, widgets)
	view.action_hint = View._detail_label("")
	view.action_hint.name = "PackItemLockReason"
	view.action_hint.add_theme_color_override(&"font_color", VoidTokens.INK_MUTED)
	view.action_hint.hide()
	root.add_child(view.action_hint)
	view.action_row = HBoxContainer.new()
	view.action_row.name = "ItemActions"
	view.action_row.add_theme_constant_override("separation", 8)
	root.add_child(view.action_row)
	view.action_box = HBoxContainer.new()
	view.action_box.name = "ItemActionButtons"
	view.action_box.add_theme_constant_override("separation", 8)
	view.action_row.add_child(view.action_box)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.action_row.add_child(spacer)
	if with_salvage:
		view.salvage_button = widgets._button("SALVAGE", view._on_salvage_pressed)
		view.salvage_button.name = "OpenPackSalvage"
		view.salvage_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		View._compact(view.salvage_button, "discard")
		view.salvage_button.gui_input.connect(view.zone_input.bind(view.salvage_button))
		view.action_row.add_child(view.salvage_button)
		view.salvage_button.hide()
	view.gear_row = HBoxContainer.new()
	root.add_child(view.gear_row)
	view.preview = widgets._button("ENHANCE…", view._open_preview)
	view.preview.name = "OpenEnhance"
	view.protect = widgets._button("LOCK", func(): view._commit_gear(&"lock", view.gear_quote))
	view.protect.name = "ToggleGearLock"
	view.protect.tooltip_text = "Protect from salvage. Locked items can still be equipped."
	view.source_button = widgets._button("WHERE TO FIND", func():
		view.actions["open_codex"].call(String(view.current_selection["selected"]["template_id"])))
	view.source_button.name = "GearSource"
	for button: Button in [view.preview, view.protect, view.source_button]:
		View._compact(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.gui_input.connect(view.zone_input.bind(button))
		view.gear_row.add_child(button)
	view.action_row.hide()
	return box


static func _build_comparison(view: View, widgets: Widgets) -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	view.comparison_modes = tabs
	view.columns.add_child(tabs)
	view.changes_button = _mode_button(widgets, view, "Changes", true)
	tabs.add_child(view.changes_button)
	view.rolls_button = _mode_button(widgets, view, "Rolls", false)
	tabs.add_child(view.rolls_button)
	var header_margin := MarginContainer.new()
	var headers := View._compare_pair()
	header_margin.add_child(headers)
	view.columns.add_child(header_margin)
	view.selected_header = _roll_column("SelectedItemHeader", headers, true)
	view.equipped_header = _roll_column("EquippedItemHeader", headers, true)
	view.compare_caption = View._detail_label("Selected minus equipped · item rolls only")
	view.compare_caption.name = "ItemChangesCaption"
	view.columns.add_child(view.compare_caption)
	view.family_hint = View._detail_label("")
	view.family_hint.name = "PackWeaponFamilyChange"
	view.columns.add_child(view.family_hint)

	var scroll := ScrollContainer.new()
	scroll.name = "ItemComparisonScroll"
	scroll.accessibility_name = "Item comparison"
	scroll.custom_minimum_size.y = 84.0
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_theme_stylebox_override(&"focus", Look.frame(Color.TRANSPARENT, VoidTokens.GOLD_BRIGHT, 2, 4, false))
	scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	scroll.gui_input.connect(view.zone_input.bind(scroll))
	view.compare_scroll = scroll
	view.columns.add_child(scroll)
	scroll.ready.connect(func(): header_margin.add_theme_constant_override(&"margin_right",
		ceili(scroll.get_v_scroll_bar().get_combined_minimum_size().x)))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	view.gear_summary = View._detail_label("")
	view.gear_summary.name = "GearSummary"
	content.add_child(view.gear_summary)
	view.changes = VBoxContainer.new()
	view.changes.name = "ItemChangeRows"
	view.changes.add_theme_constant_override("separation", 8)
	content.add_child(view.changes)
	view.rolls = View._compare_pair()
	view.rolls.name = "ItemRolls"
	content.add_child(view.rolls)
	view.selected_rolls = _roll_column("SelectedItemRolls", view.rolls, false)
	view.equipped_rolls = _roll_column("EquippedItemRolls", view.rolls, false)
	view.passive_hint = View._detail_label("")
	view.passive_hint.name = "PackWeaponPassive"
	content.add_child(view.passive_hint)


static func _mode_button(widgets: Widgets, view: View, caption: String, show_changes: bool) -> Button:
	var button := widgets._button(caption, view._set_changes.bind(show_changes))
	button.name = "PackShow" + caption
	button.toggle_mode = true
	View._compact(button)
	button.gui_input.connect(view.zone_input.bind(button))
	return button


static func _roll_column(node_name: String, parent: Control, header_only: bool) -> RollColumn:
	var column := RollColumn.new()
	column.name = node_name
	column.custom_minimum_size.x = 60.0
	column.header_only = header_only
	if header_only:
		var icon: Control = GearIcon.create(GearDisplay.default_for(&"weapon"), 56.0, true)
		icon.name = "DetailIcon"
		column.add_child(icon)
		column.icon_node = icon
	parent.add_child(column)
	return column
