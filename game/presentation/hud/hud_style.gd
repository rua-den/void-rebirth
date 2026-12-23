extends RefCounted
## HUD-local visual constants and cached draw resources. Every value is a plain constant or built
## once, so a redraw never allocates a style box, parses a colour string or formats a string it
## already formatted. Swap the constants for shared tokens later without touching the callers.

const TRACK_EMPTY := Color(0.105, 0.133, 0.188, 1.0)
const TRACK_BOSS := Color(0.42, 0.17, 0.20, 1.0)
const DISC := Color(0.075, 0.10, 0.145, 1.0)
const DISC_EDGE_DIM := Color(0.227, 0.278, 0.337, 0.6)
const SWEEP := Color(0.02, 0.03, 0.05, 0.70)
const FLASH := Color(1.0, 0.95, 0.75, 0.55)
const TEXT_OUTLINE := Color(0.0, 0.0, 0.0, 0.9)
const COOLING_TINT := Color(0.88, 0.9, 0.96, 1.0)
const PILL_BG := Color(0.03, 0.04, 0.06, 0.92)

const FONT_COOLDOWN: int = 26
const FONT_KEY: int = 14
const FONT_AUTO: int = 12
const FONT_TILE_NUMBER: int = 14

static var _pill: StyleBoxFlat
static var _tile: Dictionary = {}
static var _tile_pill: StyleBoxFlat


## Small rounded label plate behind the Q key hint and the AUTO mark.
static func pill() -> StyleBoxFlat:
	if _pill == null:
		_pill = _box(PILL_BG, VoidTokens.PANEL_EDGE, 1, 6)
	return _pill


static func tile_plate(role: StringName) -> StyleBoxFlat:
	if not _tile.has(role):
		_tile[role] = _box(Color(0.075, 0.10, 0.145, 0.95),
			VoidTokens.PANEL_EDGE if role == &"normal" else VoidTokens.GOLD_DEEP, 2, 10)
	return _tile[role]


static func tile_pill() -> StyleBoxFlat:
	if _tile_pill == null:
		_tile_pill = _box(Color(0.03, 0.04, 0.06, 0.94), VoidTokens.PANEL_EDGE, 1, 9)
	return _tile_pill


static func _box(fill: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	return style
