extends Control
## Clickable tags for the run-only drops lying on the arena floor, and the pick-up-all button.
## Presentation only: rows come from the read model and a click is a signal the composition root
## turns into a command. Tags keep a fixed size, so they stay clickable at every arena scale.

const Widgets = preload("res://game/presentation/ui/shared/ui_widgets.gd")
const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const Registry = preload("res://game/presentation/ui/icons/ui_icon_registry.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")

signal pick_requested(floor_id: int)
signal pick_all_requested

const TAG_SIZE: Vector2 = Vector2(52.0, 52.0)
## Above the arena and the low-HP vignette, below the HUD (z 400) and every popup.
const LAYER_Z_INDEX: int = 395
const _GAP: float = 4.0
## How far a tag may be nudged, in tag steps, to stay clear of the others.
const _RINGS: int = 8

var show_drops := true
var _widgets := Widgets.new()
var _all: Button
var _rows: Array = []
var _tags: Dictionary = {}  # floor_id -> Button
var _spots: Dictionary = {}  # floor_id -> top-left, kept until the arena frame changes
var _origin := Vector2.ZERO
var _factor: float = 1.0
var _zone := Rect2()
var _keep_out: Array[Rect2] = []


func _init() -> void:
	name = "FloorLootLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = LAYER_Z_INDEX
	visible = false
	_all = _widgets.hud_button("PICK UP ALL", "", func() -> void: pick_all_requested.emit())
	_all.name = "PickUpAllFloorLoot"
	_all.custom_minimum_size = Vector2(250.0, 46.0)
	_all.tooltip_text = "Pick up floor drops, oldest first, until the Pack is full."
	add_child(_all)


## Mirrors the floor rows (oldest first). Returns how many shown drops a full floor pushed out:
## a pickup always leaves the floor below its cap, so only the cap can remove one from a full floor.
func update(rows: Array, shown: bool, pack_full: bool) -> int:
	var present: Dictionary = {}
	for row: Dictionary in rows:
		present[int(row["floor_id"])] = true
	var pushed_out := 0
	for id: int in _tags.keys():
		if present.has(id):
			continue
		if rows.size() >= FloorLoot.CAPACITY:
			pushed_out += 1
		var gone: Button = _tags[id]
		_tags.erase(id)
		_spots.erase(id)
		remove_child(gone)
		gone.queue_free()
	for row: Dictionary in rows:
		var id := int(row["floor_id"])
		if not _tags.has(id):
			_tags[id] = _make_tag(row, id)
			add_child(_tags[id])
	_rows = rows.duplicate()
	visible = shown and not rows.is_empty()
	var caption := "PICK UP ALL (%d)%s" % [rows.size(), "  ·  PACK FULL" if pack_full else ""]
	if _all.text != caption:
		_all.text = caption
	_arrange()
	return pushed_out


## The arena transform and the screen rect the tags and the button must stay inside.
func place(origin: Vector2, factor: float, zone: Rect2, keep_out: Array[Rect2]) -> void:
	if origin == _origin and factor == _factor and zone == _zone and keep_out == _keep_out:
		return
	_origin = origin
	_factor = factor
	_zone = zone
	_keep_out = keep_out.duplicate()
	_spots.clear()
	_arrange()


func _arrange() -> void:
	if _zone.size.x <= TAG_SIZE.x or _zone.size.y <= TAG_SIZE.y:
		return
	_all.size = _all.get_combined_minimum_size()
	_all.position = _zone.end - _all.size - Vector2(8.0, 8.0)
	var taken: Array[Rect2] = [Rect2(_all.position, _all.size)]
	taken.append_array(_keep_out)
	for id: int in _spots:
		taken.append(Rect2(_spots[id], TAG_SIZE))
	for row: Dictionary in _rows:
		var id := int(row["floor_id"])
		if not _spots.has(id):
			_spots[id] = _free_spot(_origin + (row["position"] as Vector2) * _factor, taken)
			taken.append(Rect2(_spots[id], TAG_SIZE))
		var tag: Button = _tags[id]
		tag.position = _spots[id]
		tag.size = TAG_SIZE


## The nearest spot to the drop that overlaps no other tag, the button or a HUD card.
func _free_spot(anchor: Vector2, taken: Array[Rect2]) -> Vector2:
	var low := _zone.position
	var high := _zone.end - TAG_SIZE
	var base := (anchor - TAG_SIZE * 0.5).clamp(low, high)
	var step := TAG_SIZE + Vector2(_GAP, _GAP)
	for ring: int in _RINGS + 1:
		for y: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var at := (base + Vector2(x, y) * step).clamp(low, high)
				var rect := Rect2(at, TAG_SIZE)
				if not taken.any(func(other: Rect2) -> bool: return other.intersects(rect)):
					return at
	return base


## Hiding clutter never removes the bulk pickup action or changes the floor queue.
func set_show_drops(enabled: bool) -> void:
	show_drops = enabled
	for tag: Button in _tags.values():
		tag.visible = enabled


func _make_tag(row: Dictionary, id: int) -> Button:
	var button := Button.new()
	button.name = "FloorItem_%d" % id
	# Focus stays with the run controls; the keyboard path is the pick-up-all button.
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = TAG_SIZE
	var quality := String(row.get("quality_id", ""))
	button.tooltip_text = "%s · %s\nClick to pick up." % [ItemNames.of(String(row.get("template_id", ""))),
		quality.capitalize()]
	# Only the art is painted. Keep the full, non-overlapping target for pickup.
	button.visible = show_drops
	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(10.0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, clear)
	button.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.85))
	button.add_theme_color_override("icon_hover_color", Color(1.35, 1.35, 1.35))
	button.icon = _art(row)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(func() -> void: pick_requested.emit(id))
	return button


static func _art(row: Dictionary) -> Texture2D:
	var template := StringName(row.get("template_id", ""))
	var worn := Wearables.slot_of(template)
	var art: Texture2D
	if worn != &"":
		art = Wearables.icon(template, Wearables.tier_of(template), worn)
	elif not String(row.get("family_id", "")).is_empty():
		art = GearIcon.trial_family_icon(StringName(row["family_id"]))
	return art if art != null else Registry.texture("item")
