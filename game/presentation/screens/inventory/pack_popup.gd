extends RefCounted
## Typed (V1.0.1 / W2) Pack and Shared Stash as one centred modal popup.
##
## Pack and Shared Stash scroll independently in six columns. One backdrop draws the slot
## outlines and highlights. Pack positions are a local projection of committed item IDs.
## Selecting a cell shows the existing read-only same-slot comparison plus the actions for that
## exact item. The builder consumes committed data only; every command, confirmation and rule
## stays outside, in the `actions` the composition root passes in.
##
## Cost rules: widgets are built once; selection restyles two cells in place and rebuilds only the
## one or two action buttons; styleboxes, label settings and icon textures are shared; nothing
## runs per frame (layout reacts to the root's `resized` only).
const PackSlotLayout = preload("res://game/presentation/screens/inventory/pack_slot_layout.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const GearPreview = preload("res://game/presentation/screens/inventory/gear_preview.gd")
const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const Chrome = preload("res://game/presentation/ui/inventory/pack_chrome.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const SkillFacts = preload("res://game/presentation/mvp/skills/v101_active_skill_facts.gd")
const InventoryScreen = preload("res://game/presentation/screens/inventory/inventory_screen.gd")

const COLUMNS: int = 10
const STASH_COLUMNS: int = 6
const STASH_ROWS: int = 4
const PACK_CELLS: int = V101ProfileItems.PACK_CAPACITY
const STASH_CELLS: int = STASH_COLUMNS * STASH_ROWS
## Cell edge before the first layout and its bounds afterwards (logical px).
const CELL_DEFAULT: float = 88.0
const CELL_MIN: float = 48.0
const CELL_MAX: float = 96.0
## Share of the viewport the popup surface covers.
const PANEL_WIDTH_RATIO: float = 0.88
const PANEL_HEIGHT_RATIO: float = 0.90
## Distance the surface extends past the content box (same look as the shared panel).
const SURFACE_BLEED: Vector2 = Vector2(22.0, 16.0)
const COLUMN_GAP: float = 12.0
const HEADER_HEIGHT: float = 56.0
const MIDDLE_MIN_WIDTH: float = 240.0
const EQUIPMENT_MIN_WIDTH: float = 190.0
const EQUIPMENT_PAIRS: Array = [["helmet", "necklace"], ["chest", "weapon"],
	["gloves", "ring"], ["pants", "boots"]]
const EQUIPMENT_MAX_WIDTH: float = 520.0
const DETAIL_GAP: int = 14
const UNEQUIP_FULL_HINT := "Pack is full. Free a slot to unequip."
const MOVE_HELP := "Use arrows to choose a slot. Enter to place. Escape to cancel."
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
	static func compute(viewport: Vector2, with_stash: bool, inspect: bool = false) -> Dictionary:
		var surface := Vector2(viewport.x * PANEL_WIDTH_RATIO, viewport.y * PANEL_HEIGHT_RATIO)
		var inner := surface - SURFACE_BLEED * 2.0
		var visible_rows := 7 if with_stash else 8
		var usable_width := inner.x - 2.0 * COLUMN_GAP - MIDDLE_MIN_WIDTH - EQUIPMENT_MIN_WIDTH - 18.0
		var usable_height := inner.y - HEADER_HEIGHT - (90.0 if with_stash else 52.0)
		var cell := clampf(floorf(minf((usable_width - 40.0) / COLUMNS,
			usable_height / visible_rows - 8.0)), CELL_MIN, CELL_MAX)
		var gap := 8 if cell >= 72 else 5
		var grid_width := COLUMNS * cell + (COLUMNS - 1) * gap
		# A 600px inspector, 380px existing eight-slot portrait and 48px cells fit
		# together only above this threshold. Narrow layouts use a separate body page.
		var docked := inner.x >= 600.0 + 380.0 + COLUMNS * CELL_MIN + (COLUMNS - 1) * 5.0 + 2.0 * COLUMN_GAP + 18.0
		var inspector_width := 600.0 if docked else inner.x
		if inspect and docked:
			cell = clampf(floorf((inner.x - inspector_width - 380.0 - 2.0 * COLUMN_GAP - 18.0 - (COLUMNS - 1) * 5.0) / COLUMNS), CELL_MIN, CELL_MAX)
			gap = 5
			grid_width = COLUMNS * cell + (COLUMNS - 1) * gap
		var rest := inner.x - grid_width - 2.0 * COLUMN_GAP - 18.0 - 240.0
		var equipment := clampf(rest * 0.48, EQUIPMENT_MIN_WIDTH, EQUIPMENT_MAX_WIDTH)
		if inspect and docked:
			equipment = 380.0
		return {"inspector_width": inspector_width, "inspector_docked": docked, "surface": surface, "content": inner, "cell": cell, "gap": gap, "grid_width": grid_width,
			"equipment_width": equipment, "scale": clampf(viewport.y / 1080.0, 0.67, 1.0)}


## Shared, lazily built presentation resources. One instance per look, never one per cell.
class Look extends RefCounted:
	static var _icons: Dictionary = {}
	static var _settings: Dictionary = {}
	static var _empty: StyleBoxEmpty
	static var _trash: Texture2D

	static func slot_skin(filled: bool) -> StyleBoxTexture:
		return frame(Color("221d12") if filled else Color("17202b"),
			VoidTokens.GOLD if filled else VoidTokens.PANEL_EDGE, 2 if filled else 1)

	static func trash() -> Texture2D:
		if _trash == null:
			var pixels := Image.new()
			pixels.load_svg_from_string("""<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="#f3b49d" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 6h16M9 6V3h6v3M6 6l1 14h10l1-14M10 10v6m4-6v6"/></svg>""")
			_trash = ImageTexture.create_from_image(pixels)
		return _trash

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


## Only the portrait is previewing. Mark its socket without changing the
## committed slot icon, item ID, tooltip, selection state or input target.
class PreviewMarker extends Control:
	const ACCENT := Color("7ce9dd")
	func _draw() -> void:
		draw_style_box(Look.frame(Color.TRANSPARENT, ACCENT, 3), Rect2(Vector2.ZERO, size))
		var eye := Vector2(size.x - 9.0, 9.0)
		draw_circle(eye, 11.0, Color("102c35"), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([eye + Vector2(-9, 0), eye + Vector2(0, -6),
			eye + Vector2(9, 0), eye + Vector2(0, 6)]), ACCENT)
		draw_circle(eye, 3.0, Color("102c35"), true, -1.0, true)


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


## Receives primary pointer input before a consuming child (including a sort/filter button)
## can stop it, so an outside click consistently dismisses the item inspector.
class PackRoot extends Control:
	var outside_router: Callable

	func _ready() -> void:
		set_process_input(true)

	func _input(event: InputEvent) -> void:
		if outside_router.is_valid():
			outside_router.call(event)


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
	var grid_columns: int = COLUMNS
	var frames: Dictionary = {}
	var states: Dictionary = {}
	var focus_index: int = -1
	var drop_index: int = -1

	func set_drop(index: int) -> void:
		if drop_index != index:
			drop_index = index
			queue_redraw()

	func clear_cell(index: int) -> void:
		frames.erase(index)
		states.erase(index)
		set_focus(index, false)
		queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func configure(count: int, cell: float, spacing: int, columns_count: int = COLUMNS) -> void:
		slots = count
		extent = cell
		gap = spacing
		grid_columns = maxi(1, columns_count)
		queue_redraw()

	func clear_frames() -> void:
		frames.clear()
		states.clear()
		focus_index = -1
		drop_index = -1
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
		if drop_index >= 0:
			var target := _slot_rect(drop_index).grow(-2.0)
			draw_rect(target, Color(0.31, 0.72, 0.52, 0.28))
			draw_rect(target, GOOD, false, 2.0)

	@warning_ignore("integer_division")
	func _slot_rect(index: int) -> Rect2:
		return Rect2(Vector2((index % grid_columns) * (extent + gap), (index / grid_columns) * (extent + gap)),
			Vector2(extent, extent))


## Five stat glyphs with their numbers, drawn in one pass (HP, P/M ATK, P/M DEF).
class StatStrip extends Control:
	var values: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(0.0, 52.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _get_tooltip(at_position: Vector2) -> String:
		if values.is_empty() or size.x <= 0:
			return ""
		for index: int in values.size():
			var geometry := chip_layout(index)
			if (geometry["chip_rect"] as Rect2).grow(3.0).has_point(at_position):
				var entry: Array = values[index]
				return "%s  ·  %d" % [Widgets.STAT_TITLES.get(entry[0], entry[0]), entry[1]]
		return ""

	func show_stats(stats: Dictionary) -> void:
		values = []
		var tip := PackedStringArray()
		for mark: Array in STAT_MARKS:
			values.append([mark[0], int(stats.get(mark[0], 0))])
			tip.append("%s %d" % [mark[1], int(stats.get(mark[0], 0))])
		tooltip_text = "  ·  ".join(tip)
		accessibility_name = tooltip_text
		_update_chip_height()
		queue_redraw()

	func chip_caption(index: int) -> String:
		return tr(STAT_MARKS[index][1])

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSLATION_CHANGED:
			_update_chip_height()
			queue_redraw()

	## Shared paint/hit-test geometry. Keep the caption and value at their actual token roles.
	func _metrics() -> Dictionary:
		var font := get_theme_font(&"font", &"Label")
		var caption_h := ceilf(font.get_height(VoidTokens.FONT_UI_CAPTION))
		var value_h := ceilf(font.get_height(VoidTokens.FONT_STAT_VALUE))
		var widest_caption := 0.0
		var widest_value := 0.0
		for index: int in values.size():
			widest_caption = maxf(widest_caption, ceilf(font.get_string_size(chip_caption(index), HORIZONTAL_ALIGNMENT_LEFT, -1, VoidTokens.FONT_UI_CAPTION).x))
			widest_value = maxf(widest_value, ceilf(font.get_string_size(str(values[index][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, VoidTokens.FONT_STAT_VALUE).x))
		var min_width := maxf(28.0, maxf(widest_caption, widest_value)) + 8.0
		var columns := clampi(floori((size.x + 6.0) / (min_width + 6.0)), 1, maxi(1, values.size()))
		var width := (size.x - 6.0 * (columns - 1)) / columns
		var side_by_side := width >= 28.0 + widest_caption + 12.0
		var header_h := maxf(28.0, caption_h) if side_by_side else 28.0 + 2.0 + caption_h
		var height := 8.0 + header_h + 2.0 + value_h
		return {"columns": columns, "width": width, "height": height, "caption_h": caption_h,
			"value_h": value_h, "side_by_side": side_by_side, "header_h": header_h}

	func _update_chip_height() -> void:
		if values.is_empty() or size.x <= 0.0:
			return
		var metrics := _metrics()
		var rows := ceili(float(values.size()) / float(metrics["columns"]))
		custom_minimum_size.y = rows * float(metrics["height"]) + (rows - 1) * 6.0

	@warning_ignore("integer_division")
	func chip_layout(index: int) -> Dictionary:
		var metrics := _metrics()
		var columns: int = metrics["columns"]
		var width: float = metrics["width"]
		var height: float = metrics["height"]
		var origin := Vector2((index % columns) * (width + 6.0), (index / columns) * (height + 6.0))
		var font := get_theme_font(&"font", &"Label")
		var caption_w := ceilf(font.get_string_size(chip_caption(index), HORIZONTAL_ALIGNMENT_LEFT, -1, VoidTokens.FONT_UI_CAPTION).x)
		var value_w := ceilf(font.get_string_size(str(values[index][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, VoidTokens.FONT_STAT_VALUE).x)
		var caption_h: float = metrics["caption_h"]
		var value_h: float = metrics["value_h"]
		var glyph_origin := Vector2((width - 28.0) * 0.5, 4.0)
		var caption_origin := Vector2((width - caption_w) * 0.5, 34.0)
		if metrics["side_by_side"]:
			var left := (width - (28.0 + 4.0 + caption_w)) * 0.5
			glyph_origin = Vector2(left, 4.0)
			caption_origin = Vector2(left + 32.0, 4.0 + (float(metrics["header_h"]) - caption_h) * 0.5)
		var value_origin := Vector2((width - value_w) * 0.5, 6.0 + float(metrics["header_h"]))
		return {"chip_rect": Rect2(origin, Vector2(width, height)),
			"glyph_rect": Rect2(origin + glyph_origin, Vector2(28.0, 28.0)),
			"caption_rect": Rect2(origin + caption_origin, Vector2(caption_w, caption_h)),
			"value_rect": Rect2(origin + value_origin, Vector2(value_w, value_h)),
			"caption_px": VoidTokens.FONT_UI_CAPTION, "value_px": VoidTokens.FONT_STAT_VALUE}

	func _draw() -> void:
		if values.is_empty():
			return
		var font := get_theme_font(&"font", &"Label")
		var chip := Look.frame(VoidTokens.PANEL_RAISED, VoidTokens.PANEL_EDGE, 1)
		for index: int in values.size():
			var geometry := chip_layout(index)
			draw_style_box(chip, geometry["chip_rect"])
			draw_texture_rect(Look.icon(STAT_ICONS[values[index][0]]), geometry["glyph_rect"], false)
			for role: String in ["caption", "value"]:
				var rect: Rect2 = geometry[role + "_rect"]
				var px: int = geometry[role + "_px"]
				var text := chip_caption(index) if role == "caption" else str(values[index][1])
				draw_string(font, rect.position + Vector2(0.0, font.get_ascent(px)), text,
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, VoidTokens.INK)


## Small green arrow in a cell's top-left corner (see is_upgrade).
class UpgradeCue extends Control:
	var compact_edge: float = 0.0

	func fit_gutter(inset: float, compact: bool) -> void:
		# A compact corner mark is separate from the larger readable icon.
		compact_edge = minf(16.0, maxf(1.0, 2.0 * inset - 2.0)) if compact else 0.0
		position = Vector2(1.0, 1.0) if compact_edge > 0.0 else Vector2(5.0, 5.0)
		size = Vector2.ONE * (compact_edge if compact_edge > 0.0 else 16.0)
		queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		position = Vector2(5.0, 5.0)
		size = Vector2(16.0, 16.0)

	func _draw() -> void:
		if compact_edge > 0.0:
			var corner := PackedVector2Array([Vector2.ZERO, Vector2(compact_edge, 0.0), Vector2(0.0, compact_edge)])
			draw_colored_polygon(corner, GOOD)
			corner.append(Vector2.ZERO)
			draw_polyline(corner, Color("07090d"), 1.0, true)
			return
		var arrow := PackedVector2Array([Vector2(8, 0), Vector2(16, 9), Vector2(11, 9), Vector2(11, 16),
			Vector2(5, 16), Vector2(5, 9), Vector2(0, 9)])
		draw_colored_polygon(arrow, GOOD)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color("07090d"), 1.5)


## A four-point glint is a distinct NEW silhouette when the ribbon cannot fit.
class NewLootCompact extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func _draw() -> void:
		var edge := size.x
		var center := size * 0.5
		var points := PackedVector2Array([Vector2(edge * 0.5, 0), center + Vector2(edge * 0.14, -edge * 0.14),
			Vector2(edge, edge * 0.5), center + Vector2(edge * 0.14, edge * 0.14),
			Vector2(edge * 0.5, edge), center + Vector2(-edge * 0.14, edge * 0.14),
			Vector2(0, edge * 0.5), center + Vector2(-edge * 0.14, -edge * 0.14)])
		draw_colored_polygon(points, VoidTokens.GOLD_BRIGHT)
		points.append(points[0])
		draw_polyline(points, Color("07090d"), 1.0, true)


## One grid cell: a flat Button without own drawing. Its frame lives in the grid's SlotBackdrop;
## it hosts the item icon and the optional NEW badge, and reports hover,
## focus, press and selection changes to the backdrop. Its focus ring is drawn there too, so the only
## theme override is one shared empty focus box.
class CellButton extends Button:
	var tint: Color = Color.WHITE
	var selected: bool = false
	var icon_node: Control
	var backdrop: SlotBackdrop
	var slot_index: int = -1
	var arrangement: View

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if disabled or arrangement == null:
			return null
		var id := String(get_meta("item_id", ""))
		if not arrangement.begin_drag(id):
			return null
		var entry: Dictionary = arrangement.packed[id]
		var look := View._typed_look(entry, String(entry.get("slot_id", "")))
		var ghost: Control = GearIcon.create(look, size.x * 0.75, look.tier == 0)
		ghost.modulate.a = 0.75
		set_drag_preview(ghost)
		return {"pack_character": arrangement.character, "pack_item": id}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if arrangement == null or not arrangement.accepts_drop(data, slot_index):
			return false
		backdrop.set_drop(slot_index)
		return true

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if arrangement != null and arrangement.accepts_drop(data, slot_index):
			arrangement.place_item(data["pack_item"], slot_index)

	func _clear_hover_drop() -> void:
		if arrangement != null and arrangement.move_source.is_empty() and backdrop.drop_index == slot_index:
			backdrop.set_drop(-1)

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_theme_stylebox_override(&"focus", Look.empty())
		mouse_entered.connect(sync_frame)
		mouse_exited.connect(sync_frame)
		mouse_exited.connect(_clear_hover_drop)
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
		if backdrop == null or not has_meta("item_id"):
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

	## Square edge. Both the intended layout and actual resize set pixel-exact icon geometry.
	func place(extent: float) -> void:
		custom_minimum_size = Vector2(extent, extent)
		_place_children(extent)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and size.x > 0.0:
			_place_children(size.x)

	func _place_children(extent: float) -> void:
		if extent <= 0.0:
			return
		var small := extent < 64.0
		# Maintain the existing 40px readable icon minimum, even in a 48px
		# decision cell. Preserve at least four pixels of frame on each side.
		var edge := minf(maxf(40.0, roundf(extent * (0.58 if small else 0.64))), maxf(1.0, floorf(extent - 8.0)))
		var side := floorf((extent - edge) * 0.5)
		if icon_node != null:
			icon_node.custom_minimum_size = Vector2.ZERO
			icon_node.set_anchors_preset(Control.PRESET_TOP_LEFT)
			icon_node.position = Vector2(side, side)
			icon_node.size = Vector2(edge, edge)
		for child: Node in get_children():
			if child is UpgradeCue:
				child.fit_gutter(side, small)
			elif child is TextureRect and String(child.name).begins_with("Lock_"):
				child.position = Vector2(extent - 16.0, extent - 16.0)
				child.size = Vector2(16.0, 16.0)
			elif child is Label and String(child.name).begins_with("NewLoot_"):
				# Preserve the existing top-corner overhang rather than obscure the icon.
				child.label_settings = Look.settings("new_compact" if small else "new", 12 if small else 15, VoidTokens.GOLD_BRIGHT)
				var height: float = child.get_combined_minimum_size().y
				child.offset_top = side - height if small else -12.0
				child.offset_bottom = child.offset_top + height if small else -12.0
				_fit_new_badge.call_deferred(child)

	func _fit_new_badge(badge: Label) -> void:
		if not is_instance_valid(badge) or icon_node == null:
			return
		var compact := get_node_or_null("NewLootCompact_" + String(get_meta("item_id", ""))) as NewLootCompact
		var side := icon_node.position.y
		var gap := float(backdrop.gap if backdrop != null else 5)
		var available := 2.0 * side + gap
		var ribbon_fits := size.x >= 64.0 or badge.get_combined_minimum_size().y <= available
		badge.visible = ribbon_fits
		if compact != null:
			compact.visible = not ribbon_fits
			if not ribbon_fits:
				var edge := minf(12.0, available)
				compact.size = Vector2.ONE * edge
				compact.position = Vector2(size.x - edge - 1.0, side - edge)
				compact.queue_redraw()
		if ribbon_fits and size.x < 64.0:
			badge.size = badge.get_combined_minimum_size()
			badge.position = Vector2(size.x + 8.0 - badge.size.x, side - badge.size.y)


class PackScroll extends ScrollContainer:
	var backdrop: SlotBackdrop

	func _ready() -> void:
		set_process(false)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_BEGIN:
			var data: Variant = get_viewport().gui_get_drag_data()
			set_process(data is Dictionary and data.has("pack_item"))
		elif what == NOTIFICATION_DRAG_END:
			set_process(false)
			backdrop.set_drop(-1)

	func _process(delta: float) -> void:
		var pointer := get_local_mouse_position()
		if not Rect2(Vector2.ZERO, size).has_point(pointer):
			return
		var edge := 28.0
		var direction := -1.0 if pointer.y < edge else (1.0 if pointer.y > size.y - edge else 0.0)
		if direction != 0.0:
			get_v_scroll_bar().value += direction * 420.0 * delta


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
	var caption_px: int = VoidTokens.FONT_UI_CAPTION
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
		var name_height := font.get_multiline_string_size(tr(title), HORIZONTAL_ALIGNMENT_LEFT, room,
			title_px, -1, ROW_BREAKS).y
		var meta_height := font.get_multiline_string_size(tr(subtitle), HORIZONTAL_ALIGNMENT_LEFT, room,
			sub_px, -1, ROW_BREAKS).y if not subtitle.is_empty() else 0.0
		return _caption_height() + maxf(_header_icon_extent(),
			_header_text_top() + name_height + meta_height + 4.0) + 8.0

	func _caption_height() -> float:
		var font := get_theme_font(&"font", &"Label")
		return ceilf(font.get_height(caption_px)) + 4.0

	func _header_longest_word() -> float:
		var font := get_theme_font(&"font", &"Label")
		var longest := 0.0
		for word: String in tr(title).split(" ", false):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x)
		return ceilf(longest) + 8.0

	## Keep the 32px authored name readable: an adjacent icon may yield its
	## decorative padding, but never falls below the existing 40px art minimum.
	## A truly longer word uses a full-width title below the icon.
	func _header_icon_extent() -> float:
		if not header_only or size.x <= 60.0:
			return icon_edge
		var adjacent := floorf(size.x - _header_longest_word() - 10.0)
		return clampf(adjacent, 40.0, maxf(40.0, icon_edge))

	func _header_stacked() -> bool:
		return header_only and size.x > 60.0 and size.x - _header_icon_extent() - 10.0 < _header_longest_word()

	func _header_text_top() -> float:
		return _header_icon_extent() + 4.0 if _header_stacked() else 0.0

	func _header_room() -> float:
		if size.x <= 60.0:
			return 150.0
		return maxf(45.0, size.x if _header_stacked() else size.x - _header_icon_extent() - 10.0)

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
		icon_edge = roundf(62.0 * new_scale)
		title_px = VoidTokens.FONT_ITEM_NAME
		sub_px = VoidTokens.FONT_UI_CAPTION
		row_px = maxi(VoidTokens.FONT_UI_BODY, roundi(22.0 * new_scale))
		row_icon = roundf(28.0 * new_scale)
		add_theme_font_size_override(&"font_size", row_px)
		add_theme_constant_override(&"line_spacing", roundi(12.0 * new_scale))
		_skin.content_margin_left = row_icon + MARK_WIDTH + 12.0
		_skin.content_margin_top = header_height()
		_fit_height()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or (what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready()):
			_fit_height()

	func _fit_height() -> void:
		if icon_node != null:
			var extent := _header_icon_extent()
			var target := Vector2(extent, extent)
			if icon_node.custom_minimum_size != target:
				icon_node.custom_minimum_size = target
				icon_node.set_deferred("size", target)
			icon_node.position = Vector2(0.0, _caption_height())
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
		var caption_top := _caption_height()
		draw_string(font, Vector2(0.0, font.get_ascent(caption_px)), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, caption_px, VoidTokens.INK_MUTED)
		var text_x := 0.0 if _header_stacked() else _header_icon_extent() + 10.0
		var text_top := caption_top + _header_text_top()
		var room := _header_room()
		var name_height := font.get_multiline_string_size(tr(title), HORIZONTAL_ALIGNMENT_LEFT, room,
			title_px, -1, ROW_BREAKS).y
		draw_multiline_string(font, Vector2(text_x, text_top + font.get_ascent(title_px)), tr(title),
			HORIZONTAL_ALIGNMENT_LEFT, room, title_px, -1, title_color, ROW_BREAKS)
		if not subtitle.is_empty():
			draw_multiline_string(font, Vector2(text_x, text_top + 4.0 + name_height + font.get_ascent(sub_px)),
				tr(subtitle), HORIZONTAL_ALIGNMENT_LEFT, room, sub_px, -1, VoidTokens.INK_MUTED, ROW_BREAKS)
		if not empty_slot.is_empty():
			var extent := _header_icon_extent()
			var plate := Rect2(0.0, caption_top, extent, extent)
			draw_style_box(GearIcon.plate_box(GearIcon.PLATE_GHOST_EDGE), plate)
			draw_texture_rect(Look.icon("slot_" + empty_slot), plate.grow(-extent * 0.22), false, Color(1.0, 1.0, 1.0, 0.28))
	## The text of roll row `index`, one logical line after the header lines.
	func row_line(index: int) -> String:
		var lines := text.split("\n")
		if lines_skipped + index >= lines.size():
			return ""
		var line := String(lines[lines_skipped + index])
		# The durable identity remains in text/tooltip/accessibility and row metadata,
		# but the painted row shows the localized affix name exactly once.
		var affix := String(rows[index].get("affix_id", "")) if index < rows.size() else ""
		if not affix.is_empty():
			line = line.trim_suffix(" · " + affix)
		return tr(line)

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
	var stash_section: Control
	var stash_scroll: ScrollContainer
	var stash_tab: Button
	var pack_tab: Button
	var skills_tab: Button
	var filter_buttons: Array[Button] = []
	var sort_button: Button
	var filter_mode: int = 0
	var stash_filter_buttons: Array[Button] = []
	var stash_sort_button: Button
	var pack_section: Control
	var notices: Control
	var pack_full: bool = false
	var lock_hint: String = ""
	var equipment: Dictionary = {}
	var worn: Dictionary = {}
	var character: String
	var pack_layout: PackSlotLayout
	var pack_scroll: PackScroll
	var pack_grid: GridContainer
	var move_source: String = ""
	var move_destination: int = -1
	var move_hint: Label
	var prompt_caption: Label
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
	var compare_content: VBoxContainer
	var weapon_kit: VBoxContainer
	var weapon_roles: Dictionary = {}
	var mastery_model: Dictionary = {}
	var change_columns: HBoxContainer
	var score_box: HBoxContainer
	var score_value: Label
	var score_delta: Label
	var verdict: Label
	var affordability: Label
	var action_hint: Label
	var action_row: HBoxContainer
	var more_button: Button
	var more_open: bool = false
	var action_box: HFlowContainer
	var popup: Control
	var gear_row: HBoxContainer
	var gear_summary: Label
	var gear_quote: Dictionary
	var preview: Button
	var protect: Button
	var source_button: Button
	var salvage_button: Button
	var salvage_quote: Dictionary = {}
	var automatic_selection := ""
	var close_button: Button
	var slot_buttons: Array = []
	var slot_rows: Array = []
	var panel: Control
	var equipment_column: Control
	var pack_column: Control
	var restoring_focus := false
	var outfit_heading: Label
	var outfit_preview: ClassPreview
	var try_on: Button
	var trying_on := false
	var preview_markers: Dictionary = {}
	var grids: Array = []
	var backdrops: Array = []
	var geometry: Dictionary = {}
	var item_card: Control
	var card_pinned: bool = false
	var card_id: String = ""

	## Explicit click or Enter toggles a pin. Hover and focus only inspect.
	func activate_item(id: String) -> void:
		if id.is_empty():
			return
		if card_id == id and card_pinned:
			close_item_card()
			return
		if automatic_selection == id:
			automatic_selection = ""
			if salvage_button != null and not salvage_quote.is_empty():
				Widgets.set_disabled(salvage_button, bool(salvage_quote.get("keep_weapon", false)))
		# Mark the intent before inspect_item: the composition may synchronously replace this popup.
		card_pinned = true
		card_id = id
		select(id)
		if not is_instance_valid(popup) or not popup.is_inside_tree() or not is_instance_valid(item_card):
			return
		item_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		item_card.mouse_filter = Control.MOUSE_FILTER_STOP
		comparison_modes.visible = not current_selection.get("equipped", {}).is_empty()
		var close_button := item_card.find_child("CloseItemCard", true, false) as Control
		if close_button != null:
			close_button.show()
		_place_item_card(_anchor_for(id))

	## Focus and pointer hover use the cached read-only projection. They never ask the
	## composition root to inspect an item (which can also prepare an action quote).
	func focus_item(id: String) -> void:
		if restoring_focus or card_pinned or id.is_empty() or confirmation != null:
			return
		# Disabled buttons still receive mouse-enter signals in Godot.
		var cell: CellButton = cells.get(id)
		if cell != null and cell.disabled:
			return
		var entry: Dictionary = packed.get(id, stashed.get(id, worn.get(id, {})))
		if entry.is_empty():
			return
		var detail: Dictionary = compared.get(id, {})
		if detail.is_empty():
			detail = {"selected": entry, "equipped": equipment.get(entry.get("slot_id", ""), {})}
		present(detail)
		card_id = id
		if not card_pinned:
			action_row.hide()
			comparison_modes.hide()
			item_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
			item_card.mouse_filter = Control.MOUSE_FILTER_STOP
			var close_button := item_card.find_child("CloseItemCard", true, false) as Control
			if close_button != null:
				close_button.hide()
			# No space is reserved alongside an unpinned Pack at either supported
			# size. Keep the read-only projection and existing cell tooltip; only
			# explicit activation opens the dock/page. Never displace sockets.
			item_card.hide()

	func hover_item(id: String) -> void:
		if card_pinned:
			return
		focus_item(id)

	func leave_item(id: String) -> void:
		if not card_pinned and card_id == id and is_instance_valid(popup) and popup.is_inside_tree():
			await popup.get_tree().create_timer(0.16).timeout
			if (not is_instance_valid(popup) or not popup.is_inside_tree()
					or not is_instance_valid(item_card) or not item_card.is_inside_tree()):
				return
			if not card_pinned and card_id == id:
				close_item_card()

	func close_item_card() -> void:
		# A live quote must remain reachable until explicitly confirmed or cancelled.
		if confirmation != null:
			return
		var source := _anchor_for(card_id) if card_pinned else null
		card_pinned = false
		card_id = ""
		if item_card != null:
			item_card.hide()
			item_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
			item_card.mouse_filter = Control.MOUSE_FILTER_STOP
			var close_button := item_card.find_child("CloseItemCard", true, false) as Control
			if close_button != null:
				close_button.show()
		_update_inspector()
		if is_instance_valid(source) and source.is_visible_in_tree():
			restoring_focus = true
			source.grab_focus()
			restoring_focus = false
		_apply_selection("")
		prompt.visible = true
		columns.visible = false
		current_selection = {}
		_notify_selection()

	func _anchor_for(id: String) -> Control:
		var anchor: Control = cells.get(id)
		if anchor != null:
			return anchor
		for candidate: Control in slot_buttons:
			if String(candidate.get_meta("item_id", "")) == id:
				return candidate
		return null

	func _place_item_card(anchor: Control) -> void:
		if item_card == null or not is_instance_valid(anchor) or popup == null:
			return
		if not card_pinned:
			return
		item_card.show()
		_update_inspector()

	func _update_inspector() -> void:
		if item_card == null or pack_column == null or equipment_column == null:
			return
		var shown := item_card.visible
		var next := Layout.compute(popup.size, show_stash, shown and card_pinned)
		var docked: bool = next["inspector_docked"]
		var page := shown and card_pinned and not docked and move_source.is_empty()
		pack_column.visible = not page
		# At 720p the detail page has room for the existing equipment portrait
		# next to it, even though the full bag cannot coexist with both.
		var page_outfit: bool = page and not more_open and float(next["content"].x) >= 1000.0
		equipment_column.visible = not shown or (card_pinned and docked) or page_outfit
		item_card.custom_minimum_size = Vector2(600.0 if shown and card_pinned and docked else (0.0 if page else 420.0), 0.0)
		item_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL if page else Control.SIZE_FILL
		# The dock reserves space beside the grid rather than painting over it.
		# Unpinned focus and pointer hover never change the equipment layout.
		pack_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fit_inspector_chrome(page)
		relayout(popup.size)
		if page and confirmation == null and popup.is_inside_tree():
			var back := item_card.find_child("CloseItemCard", true, false) as Button
			var owner := popup.get_viewport().gui_get_focus_owner()
			if back != null and (owner == null or not item_card.is_ancestor_of(owner)):
				back.grab_focus()


	## Narrow pages reduce decorative gutters, never the decision type, hit
	## targets or the independent comparison viewport.
	func _fit_inspector_chrome(narrow: bool) -> void:
		var detail := item_card.find_child("ItemDetail", true, false) as PanelContainer
		for box: Control in [item_card, detail]:
			box.remove_theme_stylebox_override(&"panel")
			if narrow:
				var skin := box.get_theme_stylebox(&"panel").duplicate() as StyleBox
				skin.content_margin_top = 4.0
				skin.content_margin_bottom = 4.0
				box.add_theme_stylebox_override(&"panel", skin)
		(item_card.get_child(0) as VBoxContainer).add_theme_constant_override(&"separation", 4 if narrow else 6)
		(detail.get_child(0) as VBoxContainer).add_theme_constant_override(&"separation", 4 if narrow else 8)
		columns.add_theme_constant_override(&"separation", 3 if narrow else 5)

	func set_filter(mode: int) -> void:
		filter_mode = posmod(mode, 3)
		for id: String in cells:
			var cell: CellButton = cells[id]
			var row: Dictionary = packed.get(id, stashed.get(id, {}))
			var matches := filter_mode == 0 or (filter_mode == 1 and String(row.get("slot_id", "")) == "weapon") or (filter_mode == 2 and String(row.get("slot_id", "")) != "weapon")
			cell.disabled = not matches
			cell.focus_mode = Control.FOCUS_ALL if matches else Control.FOCUS_NONE
			cell.modulate.a = 1.0 if matches else 0.12

	func sort_pack() -> void:
		var ids := _sorted_ids(packed)
		var ordered := PackedStringArray()
		ordered.resize(PACK_CELLS)
		for index: int in mini(ids.size(), ordered.size()):
			ordered[index] = ids[index]
		if not pack_layout.set_sorted_order(ordered):
			return
		var backdrop: SlotBackdrop = backdrops[0]
		backdrop.clear_frames()
		var ordered_cells: Array[CellButton] = []
		for id: String in ids:
			var occupied: CellButton = cells.get(id)
			if occupied != null:
				ordered_cells.append(occupied)
		for child: Node in pack_grid.get_children():
			var empty := child as CellButton
			if empty != null and not empty.has_meta("item_id"):
				ordered_cells.append(empty)
		for index: int in ordered_cells.size():
			var cell := ordered_cells[index]
			pack_grid.move_child(cell, index)
			cell.bind(backdrop, index)
		_reanchor_sorted_pin.call_deferred(pack_scroll)

	func sort_stash() -> void:
		if stash_section == null or grids.size() < 2 or backdrops.size() < 2:
			return
		var ids := _sorted_ids(stashed)
		var stash_grid := grids[1] as GridContainer
		var backdrop := backdrops[1] as SlotBackdrop
		backdrop.clear_frames()
		for index: int in mini(ids.size(), stash_grid.get_child_count()):
			var cell: CellButton = cells.get(ids[index])
			if cell != null:
				stash_grid.move_child(cell, index)
				cell.bind(backdrop, index)
		_reanchor_sorted_pin.call_deferred(stash_scroll)

	func _reanchor_sorted_pin(scroll: ScrollContainer) -> void:
		if not card_pinned or confirmation != null or not is_instance_valid(popup) or not popup.is_inside_tree():
			return
		var anchor := _anchor_for(card_id)
		if is_instance_valid(anchor) and anchor.is_visible_in_tree() and scroll.is_ancestor_of(anchor):
			scroll.ensure_control_visible(anchor)
			_place_item_card(anchor)

	func _sorted_ids(source: Dictionary) -> Array[String]:
		var ids: Array[String] = []
		for key: Variant in source.keys():
			ids.append(String(key))
		ids.sort_custom(func(a: String, b: String) -> bool:
			var left: Dictionary = source[a]
			var right: Dictionary = source[b]
			var left_slot := String(left.get("slot_id", ""))
			var right_slot := String(right.get("slot_id", ""))
			if left_slot != right_slot:
				return left_slot < right_slot
			var left_template := String(left.get("template_id", ""))
			var right_template := String(right.get("template_id", ""))
			return left_template < right_template if left_template != right_template else a < b)
		return ids

	func set_tab(tab: StringName, focus_first: bool = true) -> bool:
		if confirmation != null:
			return false
		if tab == &"stash" and (not show_stash or stash_section == null):
			return false
		var show_pack := tab != &"stash"
		if pack_section != null:
			pack_section.visible = show_pack
		if stash_section != null:
			stash_section.visible = not show_pack
		if notices != null:
			notices.visible = show_pack
		if pack_tab != null:
			pack_tab.button_pressed = show_pack
		if stash_tab != null:
			stash_tab.button_pressed = not show_pack
		if show_pack:
			if pack_scroll != null:
				pack_scroll.scroll_vertical = 0
				var first := _occupied(pack_grid)
				if focus_first and first != null and first.is_visible_in_tree() and first.focus_mode == Control.FOCUS_ALL and not first.disabled:
					first.grab_focus()
		else:
			if stash_scroll != null:
				stash_scroll.scroll_vertical = 0
				var stash_grid := grids[1] as Control if grids.size() > 1 else null
				var first_stash := _occupied(stash_grid) if stash_grid != null else null
				if focus_first and first_stash != null and first_stash.is_visible_in_tree() and first_stash.focus_mode == Control.FOCUS_ALL and not first_stash.disabled:
					first_stash.grab_focus()
		if not card_id.is_empty():
			var visible_anchor := _anchor_for(card_id)
			if visible_anchor == null or not visible_anchor.is_visible_in_tree():
				close_item_card()
		return true

	func outside_input(event: InputEvent) -> void:
		if (confirmation != null or item_card == null or not item_card.visible
				or not is_instance_valid(popup) or not popup.is_inside_tree()):
			return
		var point := Vector2.ZERO
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if not mouse.pressed or mouse.button_index != MOUSE_BUTTON_LEFT:
				return
			point = mouse.position
		elif event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if not touch.pressed:
				return
			point = touch.position
		else:
			return
		# These buttons act on the current selection or move its anchor. Dispatch them
		# before treating a press elsewhere on the panel as an outside dismissal.
		if card_pinned:
			for action: Button in [try_on, sort_button, stash_sort_button]:
				if is_instance_valid(action) and action.is_visible_in_tree() and action.get_global_rect().has_point(point):
					return
		# Do not resize the dock before the actual pressed event is delivered to
		# a different item. That click must retain its exact instance identity.
		for candidate: Control in cells.values() + slot_buttons:
			if candidate.is_visible_in_tree() and not (candidate as Button).disabled and candidate.get_global_rect().has_point(point):
				return
		if not item_card.get_global_rect().has_point(point):
			close_item_card()

	func select(id: String) -> void:
		if id.is_empty() or (id == selected_id and not inspect.is_valid()):
			return
		if not move_source.is_empty():
			clear_move()
		if inspect.is_valid():
			inspect.call(id)
		else:
			var entry: Dictionary = packed.get(id, stashed.get(id, worn.get(id, {})))
			var detail: Dictionary = compared.get(id, {})
			if detail.is_empty() and not entry.is_empty():
				detail = {"selected": entry, "equipped": equipment.get(entry.get("slot_id", ""), {})}
			present(detail)

	func select_slot(slot: String, id: String) -> void:
		if not id.is_empty():
			select(id)
			return
		if not move_source.is_empty():
			clear_move()
		if inspect.is_valid():
			inspect.call("")
		present({})
		prompt_caption.text = popup.tr("%s · Empty") % popup.tr(Widgets.humanize(slot))

	func begin_drag(id: String) -> bool:
		if not profile_can_arrange(id) or not move_source.is_empty():
			return false
		select(id)
		return true

	func profile_can_arrange(id: String) -> bool:
		return confirmation == null and packed.has(id)

	func accepts_drop(data: Variant, destination: int) -> bool:
		return (data is Dictionary and data.get("pack_character") == character
			and data.get("pack_item") is String and profile_can_arrange(data["pack_item"])
			and destination >= 0 and destination < pack_layout.slots.size()
			and pack_layout.slots[destination] != data["pack_item"])

	func place_item(id: String, destination: int) -> void:
		var origin := pack_layout.slots.find(id)
		clear_move()
		if not profile_can_arrange(id) or origin < 0 or not pack_layout.arrange(id, destination):
			return
		var moving := pack_grid.get_child(origin) as CellButton
		var target := pack_grid.get_child(destination) as CellButton
		var backdrop: SlotBackdrop = backdrops[0]
		backdrop.clear_cell(origin)
		backdrop.clear_cell(destination)
		pack_grid.move_child(moving, destination)
		pack_grid.move_child(target, origin)
		moving.bind(backdrop, destination)
		target.bind(backdrop, origin)
		select(id)
		moving.grab_focus()
		backdrop.set_focus(destination, moving.has_focus())
		pack_scroll.ensure_control_visible.call_deferred(moving)

	func start_move(id: String) -> void:
		if not profile_can_arrange(id):
			return
		move_source = id
		_update_inspector()
		move_destination = pack_layout.slots.find(id)
		move_hint.show()
		_choose_destination(move_destination)
		(cells[id] as Control).grab_focus()

	func clear_move() -> void:
		move_source = ""
		_update_inspector()
		move_destination = -1
		move_hint.hide()
		backdrops[0].set_drop(-1)

	func _choose_destination(index: int) -> void:
		move_destination = clampi(index, 0, pack_layout.slots.size() - 1)
		backdrops[0].set_drop(move_destination)
		pack_scroll.ensure_control_visible(pack_grid.get_child(move_destination))
		move_hint.text = popup.tr("Slot %d / %d") % [move_destination + 1, PACK_CELLS] + "\n" + popup.tr(MOVE_HELP)

	func keyboard_move_input(event: InputEvent, source: Control) -> bool:
		if move_source.is_empty():
			return false
		if event.is_action_pressed(&"ui_cancel"):
			clear_move()
		elif event.is_action_pressed(&"ui_accept") and not event.is_echo():
			place_item(move_source, move_destination)
		else:
			var next := move_destination
			if event.is_action_pressed(&"ui_left", true):
				next -= 1
			elif event.is_action_pressed(&"ui_right", true):
				next += 1
			elif event.is_action_pressed(&"ui_up", true):
				next -= COLUMNS
			elif event.is_action_pressed(&"ui_down", true):
				next += COLUMNS
			elif not (event.is_action(&"ui_focus_next") or event.is_action(&"ui_focus_prev")):
				return false
			_choose_destination(next)
		source.accept_event()
		return true

	## Created only for the first requested detail; fixed per inspector, never per cell.
	func _ensure_decision_nodes() -> void:
		if score_box != null:
			return
		score_box = HBoxContainer.new()
		compare_content.add_child(score_box)
		score_value = _detail_label("", VoidTokens.FONT_ITEM_SCORE)
		score_value.name = "ItemScoreValue"
		# A number is one metric, never a paragraph. Reserve its measured width
		# before the flexible text summary takes the remaining space.
		score_value.autowrap_mode = TextServer.AUTOWRAP_OFF
		score_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		score_box.add_theme_constant_override("separation", 12)
		score_box.add_child(score_value)
		score_delta = _detail_label("")
		score_delta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		score_box.add_child(score_delta)
		verdict = _detail_label("")
		verdict.name = "ItemVerdict"
		compare_content.add_child(verdict)
		affordability = _detail_label("")
		affordability.name = "GearAffordabilityReason"
		affordability.add_theme_color_override("font_color", BAD)
		compare_content.add_child(affordability)
		change_columns = HBoxContainer.new()
		change_columns.add_theme_constant_override("separation", 8)
		var stat_spacer := Control.new()
		stat_spacer.custom_minimum_size.x = 28.0
		change_columns.add_child(stat_spacer)
		for heading: String in ["Stat", "Equipped", "Selected", "Delta"]:
			change_columns.add_child(_table_cell(heading, "Column" + heading, heading == "Stat", true))
		compare_content.add_child(change_columns)
		for node: Control in [score_box, verdict, affordability, change_columns]:
			compare_content.move_child(node, changes.get_index())
		weapon_kit = VBoxContainer.new()
		weapon_kit.name = "WeaponKitRows"
		compare_content.add_child(weapon_kit)
		for role: String in ["normal", "active", "passive"]:
			var label := _detail_label("")
			label.name = "Weapon" + role.capitalize()
			weapon_roles[role] = label
			weapon_kit.add_child(label)

	## Detached read-only detail from the composition root; empty clears the selection.
	func present(detail: Dictionary) -> void:
		if not detail.is_empty():
			_ensure_decision_nodes()
		gear_quote = detail.get("gear_quote", {}).duplicate(true)
		if salvage_button != null:
			salvage_quote = detail.get("salvage_quote", {})
			if gear_quote.get("locked", false) or salvage_quote.get("locked", false):
				salvage_quote = {}
			var guarded := bool(salvage_quote.get("keep_weapon", false))
			salvage_button.visible = not salvage_quote.is_empty()
			salvage_button.text = popup.tr("KEEP LAST WEAPON") if guarded else ""
			var offer := popup.tr("Salvage for Gold and Cogs.")
			if salvage_quote.has("needs_confirmation"):
				offer = popup.tr("Salvage for %d Gold and %d Cogs.") % [salvage_quote["gold"], salvage_quote["cogs"]]
			salvage_button.tooltip_text = popup.tr("Keep a weapon that a Base character can equip.") if guarded else offer
			salvage_button.accessibility_name = salvage_button.tooltip_text
			Widgets.set_disabled(salvage_button, guarded or automatic_selection == String(detail.get("selected", {}).get("item_instance_id", "-")))
		preview.visible = not gear_quote.is_empty() and actions.has("commit_gear") and can_act
		protect.visible = preview.visible
		source_button.visible = actions.has("open_codex") and detail.has("selected")
		gear_row.visible = preview.visible or source_button.visible
		gear_summary.visible = not gear_quote.is_empty()
		if score_box != null:
			score_box.visible = not gear_quote.is_empty()
			affordability.hide()
		if gear_quote.is_empty() and detail.get("salvage_quote", {}).get("locked", false):
			gear_summary.visible = true
			gear_summary.text = "Locked · Protected from salvage"
			gear_summary.add_theme_color_override("font_color", VoidTokens.GOLD_BRIGHT)
		if not gear_quote.is_empty():
			var delta := int(gear_quote["score"]) - int(gear_quote["equipped_score"])
			var state := "Locked" if gear_quote["locked"] else "Unlocked"
			gear_summary.text = "+%d / +%d   ·   %s" % [gear_quote["level"], gear_quote["cap"], state]
			gear_summary.add_theme_color_override("font_color", VoidTokens.INK)
			score_value.text = str(gear_quote["score"])
			var score_font := score_value.get_theme_font("font")
			score_value.custom_minimum_size.x = ceilf(score_font.get_string_size(score_value.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, VoidTokens.FONT_ITEM_SCORE).x) + 2.0
			score_value.accessibility_name = popup.tr("Score") + " " + score_value.text
			score_delta.text = popup.tr("Score") + "\n" + popup.tr("Equipped score") + " " + str(gear_quote["equipped_score"]) + "  (" + ("%+d" % delta) + ")"
			score_delta.add_theme_color_override("font_color", VoidTokens.INK)
			protect.text = "UNLOCK" if gear_quote["locked"] else "LOCK"
			preview.tooltip_text = gear_quote["reason"]
			preview.text = "ENHANCE…" if preview.tooltip_text.is_empty() else "DETAILS…"
			if not preview.tooltip_text.is_empty():
				affordability.text = preview.tooltip_text
				affordability.show()
		prompt_caption.text = popup.tr("Select an item")
		prompt.visible = detail.is_empty()
		columns.visible = not detail.is_empty()
		current_selection = {}
		action_hint.text = ""
		action_hint.name = "PackItemLockReason"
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
		var comparable := not same and not mismatched
		if not comparable or right.is_empty():
			score_delta.text = popup.tr("Score")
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
		_show_verdict(left, right, next_rows, same, mismatched)
		Widgets.set_disabled(changes_button, not comparable)
		comparison_modes.visible = comparable
		var incoming_family := StringName(left.get("weapon_family", ""))
		var worn_family := StringName(right.get("weapon_family", ""))
		family_hint.text = ""
		if comparable and slot == "weapon" and incoming_family != worn_family \
				and V101ItemTemplate.supports_weapon_family(worn_family) \
				and V101ItemTemplate.supports_weapon_family(incoming_family):
			family_hint.text = "%s → %s · Weapon skills change" % [
				SkillFacts.family_name(worn_family), SkillFacts.family_name(incoming_family)]
			var before := String(SkillFacts.for_family(worn_family)["normal"].get("channel", ""))
			var after := String(SkillFacts.for_family(incoming_family)["normal"].get("channel", ""))
			if before != after and not before.is_empty() and not after.is_empty():
				family_hint.text += "\nDamage · %s → %s" % [before.capitalize(), after.capitalize()]
		family_hint.visible = not family_hint.text.is_empty()
		_show_passive(incoming_family if slot == "weapon" else &"", worn_family if slot == "weapon" else &"")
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
		if change_columns != null:
			change_columns.visible = show_changes
		rolls.visible = not show_changes
		compare_caption.visible = show_changes
		changes_button.set_pressed_no_signal(show_changes)
		rolls_button.set_pressed_no_signal(not show_changes)
		compare_scroll.scroll_vertical = 0

	func _show_verdict(left: Dictionary, right: Dictionary, rows: Array[Dictionary], same: bool, mismatched: bool) -> void:
		var losses := PackedStringArray()
		for entry: Dictionary in rows:
			if int(entry["delta"]) < 0:
				losses.append(popup.tr(String(entry["name"])))
		verdict.text = "Inspect only"
		if same:
			verdict.text = "ALREADY EQUIPPED"
		elif not mismatched:
			if right.is_empty():
				verdict.text = "Empty slot"
			elif left.get("weapon_family", "") != right.get("weapon_family", ""):
				verdict.text = "Family change"
			elif not losses.is_empty():
				verdict.text = "Trade-off"
			elif is_upgrade(left, right):
				verdict.text = "Upgrade"
			elif rows.any(func(entry: Dictionary) -> bool: return int(entry["delta"]) != 0):
				verdict.text = "Trade-off"
			else:
				verdict.text = "Same stats"
		if not losses.is_empty():
			verdict.text = popup.tr(verdict.text) + " · " + (popup.tr("Loses: %s") % ", ".join(losses))
		verdict.add_theme_color_override("font_color", BAD if not losses.is_empty() else VoidTokens.INK)

	func _show_changes(rows: Array[Dictionary]) -> void:
		for child: Node in changes.get_children():
			changes.remove_child(child)
			child.queue_free()
		for entry: Dictionary in rows:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.custom_minimum_size.y = 52.0
			var stat := String(entry["stat_id"])
			var title := String(Widgets.STAT_TITLES.get(stat, entry["name"]))
			if stat == StatRegistry.ATTACK_SPEED:
				title = "Attack speed"
			var ratio: bool = entry["kind"] == StatRegistry.PERCENT_BPS
			var delta_text := _stat_amount(entry["stat_id"], entry["kind"], entry["delta"], true) if entry["delta"] != 0 else "Same"
			row.tooltip_text = String(entry["difference"])
			row.accessibility_name = popup.tr(title) + " · " + popup.tr(String(entry["difference"]))
			var mixed: bool = rows.any(func(other: Dictionary) -> bool:
				return other["stat_id"] == entry["stat_id"] and other["kind"] != entry["kind"])
			var title_text := popup.tr(title) + (" · " + popup.tr("Percentage") if ratio else (
				" · " + popup.tr("Flat") if mixed else ""))
			var title_cell := _table_cell(title_text, "StatTitle", true)
			row.add_child(Look.glyph(String(STAT_ICONS.get(stat, "generic")), 28.0))
			row.add_child(title_cell)
			row.add_child(_table_cell(String(entry["equipped"]), "StatEquipped"))
			row.add_child(_table_cell(String(entry["selected"]), "StatSelected"))
			var delta := _table_cell(delta_text, "StatDelta")
			delta.add_theme_color_override("font_color", GOOD if entry["delta"] > 0 else (
				BAD if entry["delta"] < 0 else VoidTokens.INK_MUTED))
			delta.add_theme_font_size_override("font_size", VoidTokens.FONT_STAT_DELTA)
			row.add_child(delta)
			changes.add_child(row)

	static func _table_cell(value: String, id: String, first: bool = false, heading: bool = false) -> Label:
		var label := _detail_label(value, VoidTokens.FONT_UI_CAPTION if heading else (
			VoidTokens.FONT_UI_BODY if first else VoidTokens.FONT_STAT_VALUE))
		label.name = id
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if first else Control.SIZE_FILL
		label.custom_minimum_size.x = 110.0 if first else 100.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if first else HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return label

	func _show_passive(incoming: StringName, worn: StringName) -> void:
		weapon_kit.visible = incoming != &""
		if incoming == &"":
			passive_hint.text = ""
			passive_hint.hide()
			return
		var lines := PackedStringArray()
		if worn != &"":
			lines.append("Equipped family · " + SkillFacts.family_name(worn))
		passive_hint.text = "\n".join(lines)
		passive_hint.visible = not lines.is_empty()
		for role: String in ["normal", "active", "passive"]:
			var parts := PackedStringArray()
			for family: StringName in [worn, incoming] if worn != &"" and worn != incoming else [incoming]:
				var facts: Dictionary = SkillFacts.for_family(family, SkillFacts.mastery_level(mastery_model, family))[role]
				var tip := String(facts["tip"]) if not String(facts["number"]).is_empty() else "Not available"
				if role == "normal" and facts.has("channel"):
					tip += " · " + String(facts["channel"]).capitalize()
				var designation := "Selected" if family == incoming else "Equipped"
				parts.append(popup.tr(designation) + ": " + popup.tr(tip))
			var label: Label = weapon_roles[role]
			label.text = popup.tr(role.capitalize()) + "\n" + "\n".join(parts)
			label.accessibility_name = label.text


	## Only an inspected Pack or Stash wearable can replace one slot on the
	## private portrait. The action buttons and equipped slots remain committed.
	func _try_on_row() -> Dictionary:
		var row: Dictionary = packed.get(selected_id, stashed.get(selected_id, {}))
		var slot := StringName(row.get("slot_id", ""))
		if not Wearables.WORN_SLOTS.has(slot) or not Wearables.matches_row(row, slot):
			return {}
		if equipment.get(String(slot), {}).get("item_instance_id", "") == selected_id:
			return {}
		return row

	func _toggle_try_on() -> void:
		if try_on.is_visible_in_tree() and confirmation == null:
			_show_outfit(not trying_on)

	func _show_outfit(preview_item: bool) -> void:
		var row := _try_on_row() if outfit_preview.live else {}
		try_on.visible = not row.is_empty()
		var active := preview_item and try_on.visible
		if not active and not trying_on:
			return
		trying_on = active
		var shown := equipment.duplicate(true)
		if active:
			shown[String(row["slot_id"])] = row.duplicate(true)
		outfit_preview.rig.apply_equipment(shown)
		outfit_preview.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		var preview_slot := String(row["slot_id"]) if active else ""
		for slot: String in preview_markers:
			preview_markers[slot].visible = slot == preview_slot
		outfit_heading.text = "PREVIEW ONLY · " + preview_slot.to_upper() if active else "EQUIPPED"
		if active:
			outfit_heading.add_theme_color_override("font_color", PreviewMarker.ACCENT)
		else:
			outfit_heading.remove_theme_color_override("font_color")
		try_on.text = "SHOW EQUIPPED" if active else "TRY ON"

	func toggle_more() -> void:
		more_open = not more_open
		for child: Node in action_box.get_children():
			var button := child as Control
			if button.name == "MovePackItem" or String(button.name).begins_with("Deposit_") or String(button.name).begins_with("Withdraw_"):
				button.visible = more_open
		source_button.visible = more_open and actions.has("open_codex") and not current_selection.is_empty()
		gear_row.visible = preview.visible or protect.visible or source_button.visible
		more_button.text = popup.tr("Less") if more_open else popup.tr("More")
		_update_inspector()

	func _apply_selection(id: String) -> void:
		var previous: CellButton = cells.get(selected_id)
		if previous != null:
			previous.set_selected(false)
		selected_id = id
		_show_outfit(false)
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
		elif worn.has(id):
			_add_unequip(String(worn[id].get("slot_id", "")))
		for button: Button in slot_buttons:
			var worn_id := String(button.get_meta("item_id", ""))
			var active := worn_id == id and not id.is_empty()
			button.add_theme_stylebox_override("normal", Look.frame(Color("2a3342"), VoidTokens.GOLD_BRIGHT, 2)
				if active else Look.slot_skin(not worn_id.is_empty()))
		more_open = false
		var secondary := false
		for child: Node in action_box.get_children():
			var button := child as Control
			var is_secondary := button.name == "MovePackItem" or String(button.name).begins_with("Deposit_") or String(button.name).begins_with("Withdraw_")
			button.visible = not is_secondary
			secondary = secondary or is_secondary
		if gear_row != null:
			source_button.visible = false
			gear_row.visible = preview.visible or protect.visible
		more_button.visible = secondary or actions.has("open_codex")
		more_button.text = popup.tr("More")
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
		var equip: Callable = actions.get("equip", Callable())
		var act := live_action if live_action.is_valid() else func():
			if equip.is_valid():
				equip.call(id)
		var queued := is_live_weapon and queued_id == id
		var button := widgets._button("QUEUED" if queued else ("SWAP" if replaces else "EQUIP"), act, true)
		button.name = "Equip_%s" % id
		var eligible := bool(current_selection.get("selected", {}).get("equip_eligible", true))
		var available := live_action.is_valid() if is_live_weapon else (can_act and eligible and equip.is_valid())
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
		var move := widgets._button(popup.tr("MOVE"), start_move.bind(id))
		move.name = "MovePackItem"
		move.tooltip_text = popup.tr(MOVE_HELP)
		View._compact(move)
		_add_action(move)
		var transfer: Callable = actions.get("transfer_stash", Callable())
		if show_stash and transfer.is_valid():
			var store := View._stash_button(widgets, transfer, id, true, can_act and not stash_full)
			if store.disabled:
				store.tooltip_text = lock_hint if not can_act else "Shared Stash is full."
				_block_action(store.tooltip_text)
			_add_action(store)

	func _add_unequip(slot: String) -> void:
		var request: Callable = actions.get("unequip", Callable())
		if not request.is_valid():
			return
		var button := widgets._button(popup.tr("UNEQUIP"), func(): request.call(StringName(slot)))
		button.name = "Unequip_%s" % slot
		View._compact(button)
		var reason := lock_hint if not can_act else ""
		if live and slot == "weapon":
			reason = popup.tr("Swap weapons in battle.")
		elif can_act and pack_full:
			reason = popup.tr(UNEQUIP_FULL_HINT)
		Widgets.set_disabled(button, not reason.is_empty())
		button.tooltip_text = reason
		if not reason.is_empty():
			if pack_full and (not live or slot != "weapon"):
				action_hint.name = "UnequipFullHint"
			_block_action(reason)
		_add_action(button)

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
		_decision(button)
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
			_grab_zone_focus(target)
		return true

	func _grab_zone_focus(target: Control) -> void:
		if target.is_visible_in_tree():
			target.grab_focus()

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
				if not rows.is_empty():
					for button: Button in slot_buttons:
						if not selected_id.is_empty() and button.get_meta("item_id", "") == selected_id:
							return button
					return rows[0][0]
				return close_button
			return _grid_entry() if step == Vector2i.UP else null
		for row: int in rows.size():
			var column: int = rows[row].find(source)
			if column < 0:
				continue
			if step == Vector2i.LEFT:
				if not actions_now.is_empty():
					return actions_now[0]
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
		var grid := cell.get_parent() as GridContainer
		if not cell.is_visible_in_tree():
			return null
		var columns_count := maxi(1, grid.columns)
		var index := cell.get_index()
		var column := index % columns_count
		var row := index / columns_count
		var in_stash: bool = grids.size() > 1 and grid == grids[1]
		var jump := step.x + step.y * columns_count
		var next := index + jump
		while next >= 0 and next < grid.get_child_count():
			if step.y == 0 and next / columns_count != row:
				break
			var candidate := grid.get_child(next) as CellButton
			if candidate.focus_mode != Control.FOCUS_NONE:
				return candidate
			next += jump
		if step == Vector2i.UP:
			if in_stash:
				var last := _occupied(grids[0], true)
				if last != null:
					return last
			return close_button
		if step == Vector2i.DOWN:
			var row_start := (row + 1) * columns_count
			for index_in_row: int in range(mini(row_start + columns_count - 1, grid.get_child_count() - 1), row_start - 1, -1):
				var short_row_cell := grid.get_child(index_in_row) as CellButton
				if short_row_cell.focus_mode != Control.FOCUS_NONE:
					return short_row_cell
		if step == Vector2i.DOWN and not in_stash and grids.size() > 1:
			var stash_cell := _occupied(grids[1], false, column)
			if stash_cell != null:
				return stash_cell
		return _side_entry() if step.x >= 0 and step != Vector2i.UP else null

	func _occupied(grid: Control, reverse: bool = false, start: int = 0) -> Control:
		var children: Array[Node] = grid.get_children()
		if reverse:
			children.reverse()
		for index: int in range(start, children.size()):
			var cell := children[index] as Control
			if cell.is_visible_in_tree() and not cell.disabled and cell.focus_mode != Control.FOCUS_NONE:
				return cell
		if start > 0:
			return _occupied(grid, reverse)
		return null

	## Where the Right and Down edges of a grid lead.
	func _side_entry() -> Control:
		var actions_now := _focusable_actions()
		if not actions_now.is_empty():
			return actions_now[0]
		var rows := _equipment_rows()
		return rows[0][0] if not rows.is_empty() else close_button

	## The selected cell, else the first filled cell.
	func _grid_entry() -> Control:
		if cells.has(selected_id) and cells[selected_id].is_visible_in_tree():
			return cells[selected_id]
		for grid: Control in grids:
			var first := _occupied(grid)
			if first != null:
				return first
		return null

	func _focusable_actions() -> Array:
		var found: Array = []
		var candidates := action_box.get_children()
		if salvage_button != null:
			candidates.append(salvage_button)
		candidates.append(more_button)
		candidates.append_array([preview, protect, source_button])
		for child: Node in candidates:
			var button := child as Button
			if button.is_visible_in_tree() and button.focus_mode != Control.FOCUS_NONE:
				found.append(button)
		return found

	func _equipment_rows() -> Array:
		if not equipment_column.is_visible_in_tree():
			return []
		return slot_rows + [[try_on]] if try_on.visible else slot_rows

	## Tab stops once per grid, then visits each comparison, item and equipment control.
	func zone_input(event: InputEvent, source: Control) -> void:
		if keyboard_move_input(event, source):
			return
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
		for button: Button in [pack_tab, stash_tab, skills_tab]:
			if button != null and button.is_visible_in_tree() and not button.disabled:
				order.append(button)
		var active_filters := stash_filter_buttons if stash_section != null and stash_section.visible else filter_buttons
		for filter: Button in active_filters:
			if filter.is_visible_in_tree():
				order.append(filter)
		var active_sort := stash_sort_button if stash_section != null and stash_section.visible else sort_button
		if active_sort != null and active_sort.is_visible_in_tree():
			order.append(active_sort)
		var active_grid: Control = grids[1] if stash_section != null and stash_section.visible and grids.size() > 1 else (grids[0] if not grids.is_empty() else null)
		if active_grid != null:
			var cell: Control = cells.get(selected_id)
			if cell == null or cell.get_parent() != active_grid or not cell.is_visible_in_tree() or cell.focus_mode == Control.FOCUS_NONE:
				cell = _occupied(active_grid)
			if cell != null:
				order.append(cell)
		var back := item_card.find_child("CloseItemCard", true, false) as Button
		if back.is_visible_in_tree() and card_pinned and not pack_column.visible:
			order.append(back)
		if columns.is_visible_in_tree():
			if comparison_modes.visible:
				order.append_array([changes_button, rolls_button])
			var range_bar := compare_scroll.get_v_scroll_bar()
			if comparison_modes.visible or source == compare_scroll or range_bar.max_value > range_bar.page:
				order.append(compare_scroll)
		order.append_array(_focusable_actions())
		for row: Array in _equipment_rows():
			order.append_array(row)
		if back.is_visible_in_tree() and card_pinned and pack_column.visible:
			order.append(back)
		var index := order.find(source)
		if index >= 0:
			_grab_zone_focus(order[posmod(index + (1 if forward else -1), order.size())])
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
		var title := _typed_name(current_selection["selected"]["template_id"])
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
		if request.is_valid() and not salvage_quote.is_empty() and automatic_selection != selected_id:
			request.call(salvage_quote.duplicate(), salvage_button.get_global_rect())

	## Applies the viewport-derived geometry. Runs on the root's `resized` only; no per-frame work.
	func relayout(viewport: Vector2) -> void:
		if viewport.x < 64.0 or viewport.y < 64.0:
			return
		var next := Layout.compute(viewport, show_stash, item_card.visible and card_pinned)
		if next == geometry:
			return
		geometry = next
		var cell: float = next["cell"]
		var gap: int = next["gap"]
		panel.custom_minimum_size = next["content"]
		for grid_index: int in grids.size():
			var grid := grids[grid_index] as GridContainer
			var backdrop := backdrops[grid_index] as SlotBackdrop
			backdrop.configure(backdrop.slots, cell, gap, grid.columns)
			grid.add_theme_constant_override("h_separation", gap)
			grid.add_theme_constant_override("v_separation", gap)
			for child: Node in grid.get_children():
				(child as CellButton).place(cell)
			var backdrop_slots: int = grid.get_meta("slots")
			var columns_count := maxi(1, grid.columns)
			grid.get_parent().custom_minimum_size = Vector2(
				columns_count * cell + (columns_count - 1) * gap, ceili(float(backdrop_slots) / columns_count) * (cell + gap) - gap)
		equipment_column.custom_minimum_size.x = next["equipment_width"]
		var scale_factor: float = next["scale"]
		for button: Control in slot_buttons:
			var edge := maxf(56.0, roundf(68.0 * scale_factor))
			button.custom_minimum_size = Vector2(edge, edge)
		selected_rolls.fit(scale_factor)
		equipped_rolls.fit(scale_factor)
		selected_header.fit(scale_factor)
		equipped_header.fit(scale_factor)

	func on_root_resized(root: Control) -> void:
		_update_inspector()

	static func _decision(button: Button) -> void:
		button.add_theme_font_size_override("font_size", VoidTokens.FONT_UI_ACTION)
		button.custom_minimum_size.y = VoidTokens.UI_ACTION_MIN_HEIGHT
		button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, VoidTokens.UI_ACTION_MIN_HEIGHT)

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
					"value": int(roll["value"]), "affix_id": StringName(roll.get("affix_id", ""))})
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
		var text_value := "%s · %s\n%s · %s" % [
			caption, Widgets.humanize(slot), look.display_name, quality.capitalize()]
		var shown := [] if column.header_only else View._roll_entries(row)
		if not column.header_only:
			text_value = View._roll_text(caption, row)
		column.configure(text_value, 2, caption, look.display_name,
			"%s · %s" % [quality.capitalize(), GearIcon.tier_name(look.tier)],
			QUALITY_TINTS.get(quality, GearIcon.tier_color(look.tier)).lerp(Color.WHITE, 0.15), shown)
		column.tooltip_text = text_value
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
		var lines := PackedStringArray([caption + " · " + Widgets.humanize(slot),
			"%s · %s" % [look.display_name, String(row["quality_id"]).capitalize()]])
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


	static func _detail_label(text: String, font_size: int = VoidTokens.FONT_UI_BODY) -> Label:
		var label := Label.new()
		label.theme_type_variation = &"MutedLabel"
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", font_size)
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


	## Canonical strict dominance shared by public PackPopup.is_upgrade and the visible verdict.
	static func is_upgrade(row: Dictionary, equipped: Dictionary) -> bool:
		if (equipped.is_empty() or row.get("slot_id") != equipped.get("slot_id")
				or row.get("weapon_family", "") != equipped.get("weapon_family", "")
				or row.get("item_instance_id") == equipped.get("item_instance_id")):
			return false
		var mine := _stat_totals(row)
		var worn := _stat_totals(equipped)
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

	## A detached, ordered union: selected main rolls, selected affixes, then worn-only keys.
	static func comparison_rows(selected: Dictionary, equipped: Dictionary) -> Array[Dictionary]:
		var rows: Array[Dictionary] = []
		if (selected.is_empty() or (not equipped.is_empty() and selected.get("slot_id") != equipped.get("slot_id"))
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
				"selected": _stat_amount(stat, kind, lhs) if selected_present else "0",
				"equipped": _stat_amount(stat, kind, rhs) if equipped_present else "0",
				"difference": difference})
		return rows


## Detached comparison rows for the same occupied slot.
static func comparison_rows(selected: Dictionary, equipped: Dictionary) -> Array[Dictionary]:
	return View.comparison_rows(selected, equipped)


## Strict dominance inside one slot (and one weapon family): every stat of the
## equipped item is matched or beaten and at least one total is higher. No stat
## weighting is invented.
static func is_upgrade(row: Dictionary, equipped: Dictionary) -> bool:
	return View.is_upgrade(row, equipped)


## Same Layout math, exposed for the composition root and tests.
static func layout_for(viewport: Vector2, with_stash: bool) -> Dictionary:
	return Layout.compute(viewport, with_stash)


## Returns {"root": modal Control to mount over the whole screen, "panel": PackAndEquipment,
## "scroll": Pack grid scroll, "loadout_feedback": Label, "inspect": Callable(detail)}.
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
	view.mastery_model = model
	view.character = String(model.get("selected_character_id", ""))
	var equipped_ids := {}
	for slot: String in equipment:
		var row: Dictionary = equipment[slot]
		var id := String(row.get("item_instance_id", ""))
		equipped_ids[slot] = id
		view.worn[id] = row
	var compare: Callable = actions.get("compare_rows", Callable())
	if compare.is_valid():
		view.compared = compare.call((inventory + stash + equipment.values()).map(
			func(entry: Dictionary) -> String: return String(entry.get("item_instance_id", ""))))
	for entry: Dictionary in inventory:
		view.packed[String(entry.get("item_instance_id", ""))] = entry
	for entry: Dictionary in stash:
		view.stashed[String(entry.get("item_instance_id", ""))] = entry
	view.pack_layout = PackSlotLayout.new(view.character, PACK_CELLS,
		String(model.get("pack_layout_path", PackSlotLayout.PATH)))
	view.pack_layout.reconcile(PackedStringArray(view.packed.keys()), equipped_ids)

	var root := PackRoot.new()
	root.name = "PackPopup"
	view.popup = root
	root.outside_router = view.outside_input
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
	var bag_tab := widgets._button(root.tr("BAG"), view.set_tab.bind(&"pack"))
	bag_tab.name = "BagTab"
	bag_tab.toggle_mode = true
	bag_tab.button_pressed = true
	header.add_child(bag_tab)
	view.pack_tab = bag_tab
	bag_tab.gui_input.connect(view.zone_input.bind(bag_tab))
	if show_stash:
		var stash_tab := widgets._button(root.tr("STASH"), view.set_tab.bind(&"stash"))
		stash_tab.name = "StashTab"
		stash_tab.toggle_mode = true
		header.add_child(stash_tab)
		view.stash_tab = stash_tab
		stash_tab.gui_input.connect(view.zone_input.bind(stash_tab))
	var skills_action: Callable = actions.get("open_pack_skills", Callable())
	if skills_action.is_valid():
		var skills := widgets._button(root.tr("SKILLS"), skills_action)
		skills.name = "PackSkills"
		skills.tooltip_text = root.tr("Open the skill loadout.")
		header.add_child(skills)
		view.skills_tab = skills
		skills.gui_input.connect(view.zone_input.bind(skills))
	var wallet: Dictionary = model.get("wallet", {})
	if not wallet.is_empty():
		for key: String in ["gold", "cogs"]:
			var currency := HBoxContainer.new()
			currency.name = "Currency_%s" % key.capitalize()
			currency.add_child(Look.glyph("currency_" + key, 20.0, VoidTokens.GOLD_BRIGHT))
			currency.add_child(widgets.styled_label("%d" % int(wallet.get(key, 0)), &"MutedLabel"))
			header.add_child(currency)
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
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var pack_section := VBoxContainer.new()
	pack_section.name = "PackSection"
	pack_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(pack_section)
	pack_section.add_child(_heading(widgets, "PACK", "PackHeading"))
	var pack_tools := HBoxContainer.new()
	pack_tools.name = "PackTools"
	for entry: Array in [["ALL", 0], ["WEAPONS", 1], ["WEARABLES", 2]]:
		var filter_button := widgets._button(root.tr(entry[0]), view.set_filter.bind(entry[1]))
		filter_button.name = "PackFilter_%s" % String(entry[0]).to_lower()
		filter_button.custom_minimum_size = Vector2(0.0, 32.0)
		pack_tools.add_child(filter_button)
		view.filter_buttons.append(filter_button)
		filter_button.gui_input.connect(view.zone_input.bind(filter_button))
	view.sort_button = widgets._button(root.tr("SORT"), view.sort_pack)
	view.sort_button.name = "PackSort"
	view.sort_button.custom_minimum_size = Vector2(0.0, 32.0)
	view.sort_button.gui_input.connect(view.zone_input.bind(view.sort_button))
	pack_tools.add_child(view.sort_button)
	pack_section.add_child(pack_tools)
	var pack_items: Array = []
	for id: String in view.pack_layout.slots:
		pack_items.append(view.packed.get(id, {}))
	var pack_scroll := PackScroll.new()
	pack_scroll.name = "PackScroll"
	_setup_grid_scroll(pack_scroll)
	pack_scroll.size_flags_stretch_ratio = 2.25
	pack_scroll.add_child(_grid(view, "PackGrid", pack_items, PACK_CELLS, "Item_", new_pack_item))
	pack_scroll.backdrop = view.backdrops[0]
	view.pack_grid = view.grids[0]
	view.pack_scroll = pack_scroll
	view.pack_section = pack_section
	pack_section.add_child(pack_scroll)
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
		var how := (" Salvage an item to make room. Equipped gear can still be swapped." if live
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
	elif live and not can_act:
		guide_text = "Swap weapons in battle."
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

	var request_salvage: Callable = actions.get("request_pack_salvage", Callable()) \
		if profile_ready and not failed else Callable()
	var detail_box := _detail_card(view, widgets, request_salvage.is_valid())
	var item_card := PanelContainer.new()
	item_card.name = "ItemCard"
	item_card.theme_type_variation = &"Chip"
	item_card.custom_minimum_size = Vector2(420.0, 0.0)
	item_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_content := VBoxContainer.new()
	card_content.add_theme_constant_override("separation", 6)
	var card_head := HBoxContainer.new()
	var card_title := widgets.styled_label("ITEM DETAILS", &"MutedLabel")
	card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_head.add_child(card_title)
	var card_close := widgets._button(root.tr("Back"), view.close_item_card)
	View._decision(card_close)
	card_close.gui_input.connect(view.zone_input.bind(card_close))
	card_close.name = "CloseItemCard"
	card_close.tooltip_text = root.tr("Close item card.")
	card_head.add_child(card_close)
	card_content.add_child(card_head)
	detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_content.add_child(detail_box)
	item_card.add_child(card_content)
	view.item_card = item_card
	body.add_child(item_card)
	item_card.hide()
	var salvage_prompt: Dictionary = model.get("salvage_confirmation", {}) if request_salvage.is_valid() else {}
	if not salvage_prompt.is_empty():
		detail_box.hide()
		view.confirmation = _salvage_confirmation_panel(widgets, actions, salvage_prompt)
		item_card.add_child(view.confirmation)
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		item_card.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
		view.confirmation.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED

	# --- Right: equipment slots ------------------------------------------------------------
	var right := VBoxContainer.new()
	right.name = "EquipmentColumn"
	right.add_theme_constant_override("separation", 6)
	right.custom_minimum_size.x = first_layout["equipment_width"]
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.equipment_column = right
	body.add_child(right)
	body.move_child(item_card, -1)
	view.pack_column = left
	view.outfit_heading = _heading(widgets, "EQUIPPED", "EquipmentHeading")
	right.add_child(view.outfit_heading)
	right.add_child(_outfit(view, model))
	view.try_on = widgets._button("TRY ON", view._toggle_try_on)
	view.try_on.name = "PackTryOn"
	View._compact(view.try_on)
	view.try_on.gui_input.connect(view.zone_input.bind(view.try_on))
	right.add_child(view.try_on)
	body.remove_child(middle)
	left.add_child(middle)
	left.move_child(middle, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	middle.custom_minimum_size.x = 0.0
	view.notices = middle
	middle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.present({})
	root.resized.connect(view.on_root_resized.bind(root))
	view.relayout(Vector2(1920.0, 1080.0))
	return {"root": root, "panel": panel, "scroll": pack_scroll, "loadout_feedback": loadout_feedback,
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
	if view == null:
		return {}
	var cell: CellButton = view.cells.get(view.selected_id)
	return {"id": view.selected_id, "selected_id": view.selected_id,
		"pinned_id": view.card_id if view.card_pinned else "", "automatic_selection": view.automatic_selection,
		"grid": view.grids.find(cell.get_parent()) if cell != null else -1,
		"index": cell.get_index() if cell != null else -1,
		"equipped": view.current_selection.get("equipped", {}).get("item_instance_id", ""),
		"show_changes": view.changes.visible, "scroll": view.compare_scroll.scroll_vertical,
		"move_source": view.move_source, "move_destination": view.move_destination,
		"card_pinned": view.card_pinned, "active_tab": "stash" if view.stash_section != null and view.stash_section.visible else "pack",
		"filter_mode": view.filter_mode}


static func set_focus_anchor(root: Control, anchor: Dictionary) -> void:
	if is_instance_valid(root) and root.has_meta("pack_view"):
		var view: View = root.get_meta("pack_view")
		view.focus_fallback = anchor
		view.automatic_selection = String(anchor.get("automatic_selection", ""))
		view.set_filter(int(anchor.get("filter_mode", 0)))
		var pinned_id := String(anchor.get("pinned_id", ""))
		var active_tab := StringName(anchor.get("active_tab", "pack"))
		if view.stashed.has(pinned_id):
			active_tab = &"stash"
		elif view.packed.has(pinned_id):
			active_tab = &"pack"
		view.set_tab(active_tab, false)
		if not view.automatic_selection.is_empty() and view.automatic_selection == view.selected_id and view.salvage_button != null:
			Widgets.set_disabled(view.salvage_button, true)
		var equipped: Dictionary = view.current_selection.get("equipped", {})
		if anchor.get("id") == view.selected_id and anchor.get("equipped") == equipped.get("item_instance_id", ""):
			view._set_changes(bool(anchor["show_changes"]))
			view.compare_scroll.set_deferred(&"scroll_vertical", int(anchor["scroll"]))
		var pin_cell: CellButton = view.cells.get(pinned_id)
		var pin_visible := pin_cell != null and pin_cell.is_visible_in_tree()
		if view.worn.has(pinned_id):
			pin_visible = true
		if not pinned_id.is_empty() and pin_visible:
			view.card_id = pinned_id
			if view.inspect.is_valid():
				view.inspect.call(pinned_id)
			view.card_pinned = true
			view.item_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			view.item_card.mouse_filter = Control.MOUSE_FILTER_STOP
			var close_card := view.item_card.find_child("CloseItemCard", true, false) as Control
			if close_card != null:
				close_card.show()
			view._place_item_card(view._anchor_for(pinned_id))
		var moving_id := String(anchor.get("move_source", ""))
		if not moving_id.is_empty() and view.profile_can_arrange(moving_id):
			view.start_move(moving_id)
			view._choose_destination(int(anchor.get("move_destination", -1)))


## Reserved seam for the compact item card: clears its hover/pinned presentation without
## changing the selected item, focus anchor, or command state.
static func cancel_item_card(root: Control) -> bool:
	if not is_instance_valid(root):
		return false
	var view: View = root.get_meta("pack_view", null)
	if view == null or view.item_card == null or not view.item_card.visible:
		return false
	view.close_item_card()
	return true


## The typed popup currently presents Pack and Stash together. This seam lets the owning
## composition root select a view when a responsive tab shell is present.
static func select_tab(root: Control, tab: StringName) -> bool:
	if not is_instance_valid(root) or not root.has_meta("pack_view") or not ["pack", "stash"].has(String(tab)):
		return false
	var view: View = root.get_meta("pack_view")
	return view.set_tab(tab)


static func cancel_preview(root: Control) -> bool:
	if not is_instance_valid(root):
		return false
	var view: View = root.get_meta("pack_view", null)
	return view != null and view.cancel_preview()


static func cancel_arrangement(root: Control) -> bool:
	if not is_instance_valid(root):
		return false
	var view: View = root.get_meta("pack_view", null)
	if view == null:
		return false
	if not view.move_source.is_empty():
		view.clear_move()
		return true
	var viewport := root.get_viewport()
	var data: Variant = viewport.gui_get_drag_data()
	if data is Dictionary and data.has("pack_item"):
		viewport.gui_cancel_drag()
		return true
	return false


static func focus_after_salvage(root: Control) -> void:
	if not is_instance_valid(root):
		return
	var view: View = root.get_meta("pack_view")
	if view.confirmation != null:
		return
	var first := view._occupied(view.pack_grid)
	if first != null:
		first.grab_focus()
		view.select(String(first.get_meta("item_id", "")))
		view.automatic_selection = view.selected_id
		if view.salvage_button != null:
			Widgets.set_disabled(view.salvage_button, true)
		view.pack_scroll.ensure_control_visible.call_deferred(first)
	else:
		view.present({})
		view.pack_scroll.scroll_vertical = 0
		view.close_button.grab_focus()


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
		if id.is_empty() and view.focus_fallback.is_empty():
			return view.close_button
		if view.cells.has(id):
			return view.cells[id]
		if not id.is_empty():
			for button: Button in view.slot_buttons:
				if button.get_meta("item_id", "") == id:
					return button
		var grid_index := int(view.focus_fallback.get("grid", -1))
		if grid_index >= 0 and grid_index < view.grids.size():
			var grid: Control = view.grids[grid_index]
			var nearest := view._occupied(grid, false, maxi(0, int(view.focus_fallback["index"])))
			if nearest != null:
				return nearest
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


static func _setup_grid_scroll(scroll: ScrollContainer) -> void:
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE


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
	grid.columns = STASH_COLUMNS if grid_name == "StashGrid" else COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	holder.add_child(grid)
	_fill_grid(grid, backdrop, items, slots, item_prefix, view, new_item)
	view.grids.append(grid)
	view.backdrops.append(backdrop)
	return holder


## Personal gaps are real drop targets. Stash is compact and only its occupied slots need nodes.
static func _fill_grid(grid: GridContainer, backdrop: SlotBackdrop, items: Array, slots: int,
		item_prefix: String, view: View, new_item: String) -> void:
	grid.set_meta("slots", maxi(slots, items.size()))
	for index: int in items.size():
		var entry: Dictionary = items[index]
		var id := String(entry.get("item_instance_id", ""))
		var cell := CellButton.new() if entry.is_empty() else _item_cell(entry, id, item_prefix, view, id == new_item)
		if entry.is_empty():
			cell.name = "EmptyPackCell_%d" % (index + 1)
			cell.focus_mode = Control.FOCUS_NONE
			cell.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			view.cells[id] = cell
		if item_prefix == "Item_":
			cell.arrangement = view
		grid.add_child(cell)
		cell.bind(backdrop, index)


static func _item_cell(entry: Dictionary, id: String, prefix: String, view: View, is_new: bool) -> CellButton:
	var look := View._typed_look(entry, String(entry.get("slot_id", "")))
	var quality := String(entry.get("quality_id", ""))
	var cell := CellButton.new()
	cell.name = prefix + id
	cell.tint = QUALITY_TINTS.get(quality, GearIcon.tier_color(look.tier))
	cell.set_meta("tint", cell.tint)
	cell.set_meta("item_id", id)
	cell.tooltip_text = "%s · %s · %s" % [look.display_name, quality.capitalize(), GearIcon.tier_name(look.tier)]
	cell.accessibility_name = cell.tooltip_text
	var icon: Control = GearIcon.create(look, CELL_DEFAULT * 0.64, look.tier == 0)
	icon.name = "ItemIcon"
	cell.add_child(icon)
	cell.icon_node = icon
	if is_new:
		cell.accessibility_description = view.popup.tr("New item.")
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
		var compact := NewLootCompact.new()
		compact.name = "NewLootCompact_" + id
		compact.accessibility_name = view.popup.tr("New item.")
		cell.add_child(compact)
	# Pack rows carry no rolls; ask the read-only detail once per cell at build time.
	var detail: Dictionary = view.compared.get(id, {})
	if bool(detail.get("selected", entry).get("locked", false)):
		cell.add_child(_lock_marker(id))
		cell.tooltip_text += " · " + view.popup.tr("Locked")
		cell.accessibility_description += " " + view.popup.tr("Locked")
	if is_upgrade(detail.get("selected", {}), detail.get("equipped", {})):
		var cue := UpgradeCue.new()
		cue.name = "Upgrade_%s" % id
		cell.add_child(cue)
		cell.tooltip_text += " · " + view.popup.tr("Upgrade: no stat lower than equipped")
		cell.accessibility_description += " " + view.popup.tr("Upgrade: no stat lower than equipped.")
	cell.place(CELL_DEFAULT)
	cell.focus_entered.connect(view.focus_item.bind(id))
	cell.mouse_entered.connect(view.hover_item.bind(id))
	cell.mouse_exited.connect(view.leave_item.bind(id))
	cell.pressed.connect(view.activate_item.bind(id))
	cell.gui_input.connect(view.zone_input.bind(cell))
	return cell


static func _lock_marker(id: String) -> TextureRect:
	var marker := TextureRect.new()
	marker.name = "Lock_" + id
	marker.texture = Widgets.icon("lock")
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return marker


static func _new_ribbon() -> StyleBoxTexture:
	var ribbon := Look.frame(Color("2b2210"), VoidTokens.GOLD, 1, 10)
	ribbon.content_margin_left = 7.0
	ribbon.content_margin_right = 7.0
	ribbon.content_margin_top = 1.0
	ribbon.content_margin_bottom = 1.0
	return ribbon


## Selection is a style swap, not a toggle: a toggle flips back on release after a focus-select.
static func _add_stash_section(left: VBoxContainer, stash: Array, view: View, widgets: Widgets) -> void:
	var section := VBoxContainer.new()
	section.name = "StashSection"
	section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heading := widgets.styled_label("SHARED STASH  %d / %d" % [
		stash.size(), V101ProfileItems.SHARED_STASH_CAPACITY], &"MutedLabel")
	heading.name = "SharedStashHeading"
	section.add_child(heading)
	var tools := HBoxContainer.new()
	tools.name = "StashTools"
	for entry: Array in [["ALL", 0], ["WEAPONS", 1], ["WEARABLES", 2]]:
		var filter_button := widgets._button(view.popup.tr(entry[0]), view.set_filter.bind(entry[1]))
		filter_button.name = "StashFilter_%s" % String(entry[0]).to_lower()
		filter_button.custom_minimum_size = Vector2(0.0, 32.0)
		tools.add_child(filter_button)
		view.stash_filter_buttons.append(filter_button)
		filter_button.gui_input.connect(view.zone_input.bind(filter_button))
	view.stash_sort_button = widgets._button(view.popup.tr("SORT"), view.sort_stash)
	view.stash_sort_button.name = "StashSort"
	view.stash_sort_button.custom_minimum_size = Vector2(0.0, 32.0)
	view.stash_sort_button.gui_input.connect(view.zone_input.bind(view.stash_sort_button))
	tools.add_child(view.stash_sort_button)
	section.add_child(tools)
	var scroll := ScrollContainer.new()
	scroll.name = "StashScroll"
	_setup_grid_scroll(scroll)
	scroll.add_child(_grid(view, "StashGrid", stash, STASH_CELLS, "StashItem_", ""))
	section.add_child(scroll)
	left.add_child(section)
	view.stash_section = section
	view.stash_scroll = scroll
	section.hide()


static func _outfit(view: View, model: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.name = "EquippedOutfit"
	row.add_theme_constant_override("separation", 6)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for column: VBoxContainer in [left, right]:
		column.add_theme_constant_override("separation", 6)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	# Rank I retains the locked Base body. The model supplies the active
	# character's equipment and typed family on each Pack rebuild.
	var kane := ClassPreview.create(&"base", view.equipment, 256.0, false, true)
	view.outfit_preview = kane
	kane.name = "EquippedKane"
	kane.custom_minimum_size = Vector2(230.0, 340.0)
	kane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if kane.live:
		kane.rig.call("set_typed_weapon_family", StringName(model.get("weapon_family", "")))
		if not view.equipment.has("weapon"):
			kane.ready.connect(func() -> void:
				var body := (kane.rig as ClassPreview.LiveRig).body_renderer()
				if body != null:
					body.weapon_node().modulate = Color.TRANSPARENT,
				CONNECT_ONE_SHOT)
	row.add_child(kane)
	row.add_child(right)
	var slots: Array = model.get("equipment_slots", V101ItemTemplate.SLOT_ORDER)
	for pair: Array in EQUIPMENT_PAIRS:
		var buttons: Array = []
		for i: int in pair.size():
			var slot: String = pair[i]
			if not slots.has(slot):
				continue
			var button := _slot_button(view, slot, view.equipment.get(slot, {}))
			(left if i == 0 else right).add_child(button)
			buttons.append(button)
		if not buttons.is_empty():
			view.slot_rows.append(buttons)
	return row


static func _slot_button(view: View, slot: String, equipped: Dictionary) -> Button:
	var look := View._typed_look(equipped, slot)
	var id := String(equipped.get("item_instance_id", ""))
	var caption := view.popup.tr(Widgets.humanize(slot))
	var filled := not id.is_empty()
	var slot_action: Callable = view.activate_item.bind(id) if filled else view.select_slot.bind(slot, id)
	var button := view.widgets._button("", slot_action)
	button.name = "Slot_%s" % slot
	button.set_meta("item_id", id)
	button.add_theme_stylebox_override("normal", Look.slot_skin(filled))
	button.add_theme_stylebox_override("pressed", Look.frame(Color("2a3342"), VoidTokens.GOLD_BRIGHT, 2))
	button.custom_minimum_size = Vector2(64.0, 64.0)
	button.tooltip_text = view.popup.tr("%s · Empty") % caption
	if filled:
		var detail: Dictionary = view.compared.get(id, {}).get("selected", equipped)
		var summary := PackedStringArray([caption, look.display_name,
			view.popup.tr(String(equipped.get("quality_id", "")).capitalize()),
			view.popup.tr("Locked" if detail.get("locked", false) else "Unlocked")])
		for roll: Dictionary in View._roll_entries(detail):
			summary.append("%s %s" % [view.popup.tr(View._stat_name(roll["stat"])),
				View._stat_amount(roll["stat"], roll["kind"], roll["value"])])
		button.tooltip_text = "\n".join(summary)
	button.accessibility_name = button.tooltip_text
	if filled:
		button.focus_entered.connect(view.focus_item.bind(id))
		button.mouse_entered.connect(view.hover_item.bind(id))
		button.mouse_exited.connect(view.leave_item.bind(id))
	button.gui_input.connect(view.zone_input.bind(button))
	var icon: Control
	if filled:
		icon = GearIcon.create(look, 48.0, false)
	else:
		icon = SlotGhost.new()
		(icon as SlotGhost).glyph = "slot_" + slot
	icon.name = "ItemIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.custom_minimum_size = Vector2.ZERO
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		icon.set_offset(side, 8.0 if side == SIDE_TOP or side == SIDE_LEFT else -8.0)
	if filled and bool(view.compared.get(id, {}).get("selected", equipped).get("locked", false)):
		var locked := _lock_marker(id)
		button.add_child(locked)
		locked.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		locked.offset_left = -20.0
		locked.offset_top = -20.0
		locked.offset_right = -4.0
		locked.offset_bottom = -4.0
	if Wearables.WORN_SLOTS.has(StringName(slot)):
		var marker := PreviewMarker.new()
		marker.name = "PreviewMarker"
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.hide()
		button.add_child(marker)
		marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.preview_markers[slot] = marker
	view.slot_buttons.append(button)
	return button


## V2 slot and tier come from the committed projection; family labels use exact template IDs.
static func _salvage_confirmation_panel(widgets: Widgets, actions: Dictionary, quote: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "PackSalvageConfirmation"
	panel.theme_type_variation = &"ChipDanger"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := View._typed_name(StringName(quote["template_id"]))
	var label := widgets.styled_label("Permanently salvage %s (%s)?\nReceive +%d Gold and +%d Cogs." % [
		title, String(quote["quality_id"]).capitalize(), quote["gold"], quote["cogs"]], &"BodyLabel")
	label.name = "PackSalvageQuote"
	label.set_meta("item_id", String(quote["item_id"]))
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
	view.prompt_caption = hint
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
	view.move_hint = View._detail_label(view.popup.tr(MOVE_HELP))
	view.move_hint.name = "PackMoveHint"
	view.move_hint.hide()
	root.add_child(view.move_hint)
	view.action_row = HBoxContainer.new()
	view.action_row.name = "ItemActions"
	view.action_row.add_theme_constant_override("separation", 8)
	root.add_child(view.action_row)
	view.action_box = HFlowContainer.new()
	view.action_box.name = "ItemActionButtons"
	view.action_box.add_theme_constant_override("h_separation", 8)
	view.action_box.add_theme_constant_override("v_separation", 4)
	view.action_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.action_row.add_child(view.action_box)
	view.more_button = widgets._button(view.popup.tr("More"), view.toggle_more)
	view.more_button.name = "MoreActions"
	view.more_button.tooltip_text = view.popup.tr("More item actions.")
	View._decision(view.more_button)
	view.more_button.hide()
	view.more_button.gui_input.connect(view.zone_input.bind(view.more_button))
	view.action_row.add_child(view.more_button)
	if with_salvage:
		view.salvage_button = widgets._button("", view._on_salvage_pressed)
		view.salvage_button.name = "OpenPackSalvage"
		view.salvage_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		View._decision(view.salvage_button)
		view.salvage_button.icon = Look.trash()
		view.salvage_button.custom_minimum_size.x = VoidTokens.UI_ACTION_MIN_HEIGHT
		view.salvage_button.add_theme_constant_override(&"icon_max_width", 22)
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
		View._decision(button)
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
	for header: Control in [view.selected_header, view.equipped_header]:
		header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	view.compare_caption = View._detail_label("Selected minus equipped · item rolls only", VoidTokens.FONT_UI_CAPTION)
	view.compare_caption.name = "ItemChangesCaption"
	view.columns.add_child(view.compare_caption)
	view.family_hint = View._detail_label("")
	view.family_hint.name = "PackWeaponFamilyChange"
	view.columns.add_child(view.family_hint)

	var scroll := ScrollContainer.new()
	scroll.name = "ItemComparisonScroll"
	scroll.accessibility_name = "Item comparison"
	# Keep the first comparison's selected/equipped values visible beside its delta at
	# 720p. Longer comparisons still scroll inside this viewport, below the fixed headers.
	scroll.custom_minimum_size.y = 144.0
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
	view.compare_content = content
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
	View._decision(button)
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
