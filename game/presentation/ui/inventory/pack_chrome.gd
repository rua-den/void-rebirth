extends RefCounted
## Exact Pack/Stash R01 nine-slice geometry. One shared image and six static region/style views.

const ATLAS: Texture2D = preload("res://assets/ui/pack_chrome/pack_chrome_atlas_r01.png")
enum State { PANEL, EMPTY, OCCUPIED, HOVERED, SELECTED, FOCUS }
const REGIONS: Array[Rect2] = [
	Rect2(4, 4, 64, 64), Rect2(84, 4, 64, 64), Rect2(164, 4, 64, 64),
	Rect2(4, 84, 64, 64), Rect2(84, 84, 64, 64), Rect2(164, 84, 64, 64),
]

static var _boxes: Dictionary = {}


static func box(state: State) -> StyleBoxTexture:
	var cached: StyleBoxTexture = _boxes.get(state)
	if cached != null:
		return cached
	var slice := AtlasTexture.new()
	slice.atlas = ATLAS
	slice.region = REGIONS[state]
	slice.filter_clip = true
	var style := StyleBoxTexture.new()
	style.texture = slice
	style.region_rect = Rect2(Vector2.ZERO, slice.region.size)
	style.set_texture_margin_all(24.0 if state == State.PANEL else 16.0)
	style.set_content_margin_all(0.0)
	style.draw_center = state != State.FOCUS
	_boxes[state] = style
	return style
