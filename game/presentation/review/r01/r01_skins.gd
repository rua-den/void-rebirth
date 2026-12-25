extends RefCounted
## Presentation-only review. One shared atlas, one still cell per ID.
const ATLAS_PATH := "res://assets/review/r01/enemies.png"
const ROWS := {
	&"swarmer": [Rect2(0, 0, 384, 384), Vector2(128, 345), Rect2(29, 137, 326, 219), 58.0],
	&"grunt": [Rect2(384, 0, 384, 384), Vector2(159, 356), Rect2(29, 144, 326, 212), 78.0],
	&"brute": [Rect2(768, 0, 384, 384), Vector2(164, 356), Rect2(29, 98, 326, 258), 132.0],
	&"spitter": [Rect2(1152, 0, 384, 384), Vector2(171, 355), Rect2(29, 115, 326, 241), 85.0],
	&"shieldbearer": [Rect2(0, 384, 384, 384), Vector2(145, 352), Rect2(29, 33, 326, 323), 112.0],
	&"hollow_warden": [Rect2(384, 384, 384, 384), Vector2(156, 356), Rect2(29, 64, 326, 292), 175.0],
	&"mire_matron": [Rect2(768, 384, 384, 384), Vector2(183, 356), Rect2(29, 61, 326, 295), 135.0],
	&"quarry_colossus": [Rect2(1152, 384, 384, 384), Vector2(181, 355), Rect2(29, 73, 326, 283), 210.0],
}
static var _atlas: Texture2D

static func enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	return args.has("--r01-actor-art") and not args.has("--stock-actor-art")

static func sprite_for(id: StringName) -> Sprite2D:
	if not ROWS.has(id):
		return null
	if _atlas == null:
		_atlas = load(ATLAS_PATH) as Texture2D
	var row: Array = ROWS[id]
	var s := Sprite2D.new()
	s.name = "R01Art"
	s.texture = _atlas
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.region_enabled = true
	s.region_filter_clip_enabled = true
	s.region_rect = row[0]
	s.centered = false
	s.offset = -Vector2(row[1])
	var bounds: Rect2 = row[2]
	s.scale = Vector2.ONE * float(row[3]) / bounds.size.y
	return s

static func bounds_for(id: StringName) -> Rect2:
	var row: Array = ROWS[id]
	var b: Rect2 = row[2]
	var k := float(row[3]) / b.size.y
	return Rect2((b.position - Vector2(row[1])) * k, b.size * k)
