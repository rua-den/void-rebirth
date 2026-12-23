extends Node2D
## Floor loot drawn in the arena, below every body and below the attack telegraphs. Reads the
## detached `floor_loot` rows and never writes anything back. Items that dropped close together are
## spread into their own square cells, so each one stays individually clickable. Icons are built
## only when the list changes; nothing runs per frame.

const GearIcon = preload("res://game/presentation/ui/inventory/gear_icon.gd")
const ItemNames = preload("res://game/presentation/ui/shared/item_names.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")

## Smallest cell edge in arena units, and the smallest one on the 1920x1080 canvas.
const MIN_CELL: float = 50.0
const MIN_CANVAS_HIT: float = 48.0
const GAP: float = 3.0
## Rings of cells searched around the drop point.
const _RINGS: int = 12
const _ICON_INSET: float = 3.0

var _bounds := Rect2(-480.0, -270.0, 960.0, 540.0)
var _cell: float = MIN_CELL
## Oldest first, as received.
var _rows: Array[Dictionary] = []
## floor_id -> cell centre. A placed item keeps its cell while it stays on the floor.
var _spots: Dictionary = {}
var _icons: Dictionary = {}


## True when the floor changed. An unchanged list costs one comparison per item.
func set_items(rows: Array) -> bool:
	if _same(rows):
		return false
	_rows.clear()
	var live: Dictionary = {}
	for row: Dictionary in rows:
		_rows.append(row.duplicate())
		live[int(row.get("floor_id", -1))] = true
	for id: int in _icons.keys():
		if not live.has(id):
			(_icons[id] as Node).free()
			_icons.erase(id)
			_spots.erase(id)
	_place()
	return true


func set_bounds(bounds: Rect2) -> void:
	if bounds != _bounds:
		_bounds = bounds
		_replace_all()


## Keeps the hit area large enough on the canvas when the camera zooms out.
func set_view_scale(view_scale: float) -> void:
	var cell := maxf(MIN_CELL, ceilf(MIN_CANVAS_HIT / clampf(view_scale, 0.25, 1.0) / 4.0) * 4.0)
	if not is_equal_approx(cell, _cell):
		_cell = cell
		_replace_all()


func count() -> int:
	return _rows.size()


func floor_ids() -> Array[int]:
	var ids: Array[int] = []
	for row: Dictionary in _rows:
		ids.append(int(row.get("floor_id", -1)))
	return ids


## Clickable square of one item in arena coordinates; empty when it is not on the floor.
func hit_rect(floor_id: int) -> Rect2:
	if not _spots.has(floor_id):
		return Rect2()
	var at: Vector2 = _spots[floor_id]
	return Rect2(at - Vector2.ONE * _cell * 0.5, Vector2.ONE * _cell)


## The item whose cell holds `point` (arena coordinates), or -1. Cells never overlap.
func item_at(point: Vector2) -> int:
	var half := _cell * 0.5
	for id: int in _spots:
		var off: Vector2 = point - (_spots[id] as Vector2)
		if absf(off.x) <= half and absf(off.y) <= half:
			return id
	return -1


func item_name(floor_id: int) -> String:
	var row := _row(floor_id)
	return "" if row.is_empty() else ItemNames.of(String(row.get("template_id", "")))


func quality_of(floor_id: int) -> String:
	return String(_row(floor_id).get("quality_id", ""))


func icon_of(floor_id: int) -> Control:
	return _icons.get(floor_id)


func clear() -> void:
	set_items([])


func _row(floor_id: int) -> Dictionary:
	for row: Dictionary in _rows:
		if int(row.get("floor_id", -1)) == floor_id:
			return row
	return {}


func _same(rows: Array) -> bool:
	if rows.size() != _rows.size():
		return false
	for index: int in rows.size():
		var next: Dictionary = rows[index]
		var held: Dictionary = _rows[index]
		for key: String in ["floor_id", "template_id", "quality_id", "position"]:
			if next.get(key) != held.get(key):
				return false
	return true


func _replace_all() -> void:
	_spots.clear()
	_place()


func _place() -> void:
	var half := Vector2.ONE * _cell * 0.5
	var low := _bounds.position + half
	var high := (_bounds.end - half).max(low)
	for row: Dictionary in _rows:
		var id := int(row.get("floor_id", -1))
		if not _spots.has(id):
			var wanted: Vector2 = row.get("position", Vector2.ZERO)
			_spots[id] = _free_spot(wanted.clamp(low, high), low, high)
		var icon: Control = _icons.get(id)
		if icon == null:
			icon = _make_icon(row)
			_icons[id] = icon
			add_child(icon)
		var edge := _cell - _ICON_INSET * 2.0
		icon.size = Vector2(edge, edge)
		icon.position = (_spots[id] as Vector2) - icon.size * 0.5
	queue_redraw()


## The nearest free cell to the drop point, so a pile fans out around where the enemies died.
func _free_spot(wanted: Vector2, low: Vector2, high: Vector2) -> Vector2:
	var pitch := _cell + GAP
	for ring: int in _RINGS + 1:
		var best := Vector2.INF
		for x: int in range(-ring, ring + 1):
			for y: int in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var candidate := (wanted + Vector2(x, y) * pitch).clamp(low, high)
				if _is_free(candidate) and candidate.distance_squared_to(wanted) < best.distance_squared_to(wanted):
					best = candidate
		if best.is_finite():
			return best
	return wanted


func _is_free(candidate: Vector2) -> bool:
	for spot: Vector2 in _spots.values():
		if absf(spot.x - candidate.x) < _cell + 0.5 and absf(spot.y - candidate.y) < _cell + 0.5:
			return false
	return true


## The same registered art and quality frame the Pack shows for this template.
func _make_icon(row: Dictionary) -> Control:
	var template := StringName(str(row.get("template_id", "")))
	var slot := StringName(str(row.get("slot_id", "weapon")))
	var look := GearDisplay.describe(template, slot)
	var tiered := TierArt.weapon(template)
	if not tiered.is_empty():
		look.tier = int(tiered["tier"])
	elif Wearables.slot_of(template) == slot:
		look.tier = Wearables.tier_of(template)
	elif not look.known:
		look.tier = 1
	look.known = true
	look.quality = StringName(str(row.get("quality_id", "")))
	return GearIcon.create(look, _cell - _ICON_INSET * 2.0)


## A quality-coloured pool of light under each item; the icon child draws the framed art.
func _draw() -> void:
	for row: Dictionary in _rows:
		var id := int(row.get("floor_id", -1))
		var tint: Color = GearIcon.QUALITY_TINTS.get(String(row.get("quality_id", "")), VoidTokens.INK_MUTED)
		draw_set_transform((_spots[id] as Vector2) + Vector2(0.0, _cell * 0.36), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, _cell * 0.66, Color(tint, 0.22))
		draw_circle(Vector2.ZERO, _cell * 0.46, Color(tint, 0.30))
	draw_set_transform(Vector2.ZERO)
