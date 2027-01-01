extends Control
## Registered weapon icon or original procedural glyph for one GearDisplay entry.
## Reads presentation only; never alters inventory data.
## Glyphs are authored on a 100x100 canvas and scaled to the control size.

const W1WeaponLooks := preload("res://game/presentation/characters/gear/w1_weapon_looks.gd")

const TIER_COLORS: Array[Color] = [Color("6b7685"), Color("b4bcc8"), Color("6a9ad8"), Color("b48cff")]
const PLATE_GHOST_EDGE: Color = Color("2a3340")
const QUALITY_TINTS: Dictionary = {
	"bronze": Color("c98a4b"), "silver": Color("c3cad6"), "gold": Color("e6c27c")}
const Wearables = preload("res://game/presentation/characters/gear/v101_w2_wearable_visuals.gd")
const TierArt = preload("res://game/presentation/characters/gear/v101_tier_art.gd")

var entry: GearDisplay.Entry
## Dimmed silhouette used for an empty equipment slot.
var ghost: bool = false
var equipped: bool = false

## One shared nine-patch per look. A Pack of icons and frames must not allocate a StyleBoxFlat per
## redraw, and nine-patch draws with one texture batch into very few draw calls.
static var _plates: Dictionary = {}


## Rounded frame as a StyleBoxTexture generated once from a signed-distance field, so every frame of
## one look shares a single texture (`radius` and `border` in source pixels, straight alpha).
static func frame_box(fill: Color, edge: Color, radius: int, border: int) -> StyleBoxTexture:
	var key := "%s|%s|%d|%d" % [fill.to_html(true), edge.to_html(true), radius, border]
	var cached: StyleBoxTexture = _plates.get(key)
	if cached != null:
		return cached
	var margin := radius + border + 2
	var side := margin * 2 + 4
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var half := Vector2(side, side) * 0.5
	for y: int in side:
		for x: int in side:
			var q := (Vector2(x + 0.5, y + 0.5) - half).abs() - (half - Vector2(radius, radius))
			var distance := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius
			var outer := clampf(0.5 - distance, 0.0, 1.0)
			var inner := clampf(0.5 - (distance + border), 0.0, 1.0)
			var color := edge.lerp(fill, inner)
			color.a = outer * lerpf(edge.a, fill.a, inner)
			image.set_pixel(x, y, color)
	cached = StyleBoxTexture.new()
	cached.texture = ImageTexture.create_from_image(image)
	cached.set_texture_margin_all(float(margin))
	_plates[key] = cached
	return cached


static func plate_box(edge: Color) -> StyleBoxTexture:
	return frame_box(Color("0d121a"), edge, 8, 2)


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier, 0, TIER_COLORS.size() - 1)]


static func tier_name(tier: int) -> String:
	return ["Starter", "Tier I", "Tier II", "Tier III", "Tier IV", "Tier V"][clampi(tier, 0, 5)]


static func create(for_entry: GearDisplay.Entry, extent: float, is_ghost: bool = false) -> Control:
	var icon: Control = (load("res://game/presentation/ui/inventory/gear_icon.gd") as GDScript).new()
	icon.set("entry", for_entry)
	icon.set("ghost", is_ghost)
	icon.custom_minimum_size = Vector2(extent, extent)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Exact canonical schema-2 trial IDs only. W1 and historical fixtures retain their old looks.
static func reward_trial_family(template_id: StringName) -> StringName:
	for family: StringName in V101ItemTemplate.TRIAL_FAMILIES:
		if template_id == V101W2TrialWeaponDefinitions.schema2_template_id(family):
			return family
	return &""


func registered_icon_texture() -> Texture2D:
	if entry == null or ghost or not entry.known:
		return null
	if Wearables.SLOTS.has(entry.slot):
		return Wearables.icon(entry.template_id, entry.tier, entry.slot)
	if entry.slot != GearDisplay.SLOT_WEAPON:
		return null
	var tiered := TierArt.weapon(entry.template_id)
	if not tiered.is_empty():
		return TierArt.icon(tiered) if entry.tier == tiered["tier"] else null
	return _icon_for_weapon(entry.template_id, entry.slot)


## The same registered texture used by a typed Pack item, without creating a GearIcon node.
static func trial_family_icon(family: StringName) -> Texture2D:
	return _icon_for_weapon(V101W2WeaponVisuals.trial_template_id(family), GearDisplay.SLOT_WEAPON)


static func _icon_for_weapon(template_id: StringName, slot: StringName) -> Texture2D:
	var family := reward_trial_family(template_id)
	if family == &"":
		return W1WeaponLooks.find_look(template_id).get("icon") as Texture2D
	var look := V101W2WeaponVisuals.find_trial_look(template_id, family, slot)
	return V101W2WeaponVisuals.registered_trial(look).get("icon") as Texture2D


## A missing approved icon falls back to its family label, never to another weapon.
func placeholder_text() -> String:
	if entry == null or ghost or not entry.known or entry.slot != GearDisplay.SLOT_WEAPON:
		return ""
	match reward_trial_family(entry.template_id):
		&"sword": return "SWD" if registered_icon_texture() == null else ""
		&"wand": return "WND" if registered_icon_texture() == null else ""
		&"slingshot": return "SLG" if registered_icon_texture() == null else ""
		&"gloves": return "GLV" if registered_icon_texture() == null else ""
		&"dagger": return "DGR" if registered_icon_texture() == null else ""
	return ""


func _draw() -> void:
	if entry == null:
		return
	draw_style_box(plate_box(plate_edge()), Rect2(Vector2.ZERO, size))
	var registered := registered_icon_texture()
	if registered != null:
		draw_texture_rect(registered, Rect2(size * 0.06, size * 0.88), false)
		return
	var marker := placeholder_text()
	if not marker.is_empty():
		var font := ThemeDB.fallback_font
		var font_size := maxi(9, roundi(size.y * 0.30))
		var text_width := font.get_string_size(marker, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		draw_string(font, Vector2((size.x - text_width) * 0.5, baseline), marker,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("dce4ef"))
		return
	if entry.tier >= 2 and not ghost:
		var glow: Color = entry.accent
		glow.a = 0.14 if entry.tier == 2 else 0.24
		draw_circle(size * 0.5, size.x * 0.42, glow)
	draw_set_transform(Vector2.ZERO, 0.0, size / 100.0)
	_glyph()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Frame color: the committed quality when the row carries one, else the tier.
func plate_edge() -> Color:
	if ghost or entry == null:
		return PLATE_GHOST_EDGE
	return QUALITY_TINTS.get(String(entry.quality), tier_color(entry.tier))


func _tint(c: Color) -> Color:
	if not ghost:
		return c
	return Color(0.32, 0.38, 0.46, 0.55)


func _poly(points: PackedVector2Array, fill: Color, edge: Color = Color("07090d")) -> void:
	draw_colored_polygon(points, _tint(fill))
	var loop: PackedVector2Array = points.duplicate()
	loop.append(points[0])
	draw_polyline(loop, _tint(edge) if not ghost else _tint(fill), 2.0)


func _glyph() -> void:
	var p: Color = entry.primary
	var s: Color = entry.secondary
	var a: Color = entry.accent
	match String(entry.icon_key):
		"weapon_rusted": _sword(p, s, a, 0.9, 5.0, false, true)
		"weapon_falchion": _falchion(p, s, a)
		"weapon_warden": _sword(p, s, a, 1.0, 8.0, true, false)
		"weapon_plain": _sword(p, s, a, 0.7, 4.0, false, false)
		"armor_hide": _armor(p, s, a, 0)
		"armor_mail": _armor(p, s, a, 1)
		"armor_hollow": _armor(p, s, a, 2)
		"armor_plain": _armor(p, s, a, 3)
		"trinket_bone": _bone(p, s, a)
		"trinket_ember": _ember(p, s, a)
		"trinket_void": _shard(p, s, a)
		_: _dashed_ring()


## Diagonal blade from lower-left hilt to upper-right tip.
func _sword(blade: Color, guard: Color, accent: Color, length: float, width: float, glow: bool, notched: bool) -> void:
	var hilt := Vector2(28.0, 74.0)
	var tip: Vector2 = hilt + Vector2(46.0, -50.0) * length
	var dir: Vector2 = (tip - hilt).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var base: Vector2 = hilt + dir * 10.0
	if glow:
		draw_line(base, tip, _tint(Color(accent, 0.35)), width * 2.6)
	var body: PackedVector2Array = [base + nrm * width, tip - dir * 8.0 + nrm * width * 0.6, tip, tip - dir * 8.0 - nrm * width * 0.6, base - nrm * width]
	_poly(body, blade)
	draw_line(base + dir * 4.0, tip - dir * 8.0, _tint(accent), 1.5)
	if notched:
		for t: float in [0.35, 0.55, 0.72]:
			var at: Vector2 = base.lerp(tip, t)
			draw_circle(at + nrm * width * 0.5, 2.2, _tint(guard))
		draw_line(base + dir * 14.0 - nrm * width, base + dir * 14.0 + nrm * width, _tint(guard), 3.0)
	var g: Vector2 = hilt + dir * 8.0
	draw_line(g - nrm * 12.0, g + nrm * 12.0, _tint(guard), 5.0)
	draw_line(hilt + dir * 8.0, hilt - dir * 4.0, _tint(Color("4a3324")), 5.0)
	draw_circle(hilt - dir * 6.0, 3.6, _tint(accent))


func _falchion(blade: Color, guard: Color, accent: Color) -> void:
	var pts := PackedVector2Array()
	var back := PackedVector2Array()
	for i: int in range(0, 11):
		var t: float = float(i) / 10.0
		var c := Vector2(30.0 + 44.0 * t, 70.0 - 52.0 * t) + Vector2(-1.0, -1.0).normalized().rotated(PI * 0.5) * sin(t * PI) * -8.0
		pts.append(c + Vector2(4.5 * (1.0 - t * 0.6), 4.5 * (1.0 - t * 0.6)))
		back.append(c - Vector2(4.5 * (1.0 - t * 0.8), 4.5 * (1.0 - t * 0.8)))
	back.reverse()
	pts.append_array(back)
	_poly(pts, blade)
	draw_line(Vector2(34.0, 66.0), Vector2(68.0, 24.0), _tint(accent), 1.5)
	draw_line(Vector2(20.0, 62.0), Vector2(40.0, 80.0), _tint(guard), 5.0)
	draw_arc(Vector2(30.0, 71.0), 11.0, PI * 0.55, PI * 1.6, 12, _tint(guard), 3.0)
	draw_line(Vector2(30.0, 72.0), Vector2(22.0, 84.0), _tint(Color("4a3324")), 5.0)
	draw_circle(Vector2(21.0, 85.0), 3.4, _tint(accent))


func _armor(main: Color, trim: Color, accent: Color, kind: int) -> void:
	var torso: PackedVector2Array = [Vector2(34, 22), Vector2(42, 16), Vector2(58, 16), Vector2(66, 22),
		Vector2(78, 30), Vector2(72, 46), Vector2(68, 44), Vector2(68, 84), Vector2(32, 84), Vector2(32, 44),
		Vector2(28, 46), Vector2(22, 30)]
	if kind == 3:
		torso = [Vector2(38, 18), Vector2(62, 18), Vector2(76, 30), Vector2(70, 42), Vector2(68, 82), Vector2(32, 82), Vector2(30, 42), Vector2(24, 30)]
	_poly(torso, main)
	_poly([Vector2(42, 16), Vector2(50, 28), Vector2(58, 16)], trim)
	match kind:
		0:
			for y: float in [44.0, 56.0, 68.0]:
				draw_line(Vector2(38, y), Vector2(62, y), _tint(accent), 1.6)
				for x: float in [41.0, 50.0, 59.0]:
					draw_line(Vector2(x, y - 3.0), Vector2(x, y + 3.0), _tint(accent), 1.4)
		1:
			_poly([Vector2(18, 26), Vector2(34, 20), Vector2(36, 34), Vector2(22, 38)], trim)
			_poly([Vector2(82, 26), Vector2(66, 20), Vector2(64, 34), Vector2(78, 38)], trim)
			for p: Vector2 in [Vector2(40, 40), Vector2(60, 40), Vector2(40, 56), Vector2(60, 56), Vector2(50, 70)]:
				draw_circle(p, 2.4, _tint(accent))
			draw_line(Vector2(32, 76), Vector2(68, 76), _tint(accent), 2.0)
		2:
			draw_polyline(PackedVector2Array([Vector2(50, 28), Vector2(46, 44), Vector2(54, 58), Vector2(48, 80)]), _tint(Color(accent, 0.9)), 3.0)
			draw_polyline(PackedVector2Array([Vector2(36, 36), Vector2(42, 50)]), _tint(accent), 2.0)
			draw_polyline(PackedVector2Array([Vector2(64, 36), Vector2(58, 50)]), _tint(accent), 2.0)
		_:
			draw_line(Vector2(50, 28), Vector2(50, 80), _tint(accent), 1.5)


func _bone(bone: Color, shade: Color, cord: Color) -> void:
	draw_arc(Vector2(50, 30), 16.0, PI * 1.05, PI * 1.95, 14, _tint(shade), 2.0)
	draw_line(Vector2(30, 76), Vector2(70, 40), _tint(shade), 9.0)
	draw_line(Vector2(30, 76), Vector2(70, 40), _tint(bone), 6.0)
	for end: Vector2 in [Vector2(28, 70), Vector2(34, 80), Vector2(66, 36), Vector2(72, 46)]:
		draw_circle(end, 6.0, _tint(shade))
		draw_circle(end, 4.6, _tint(bone))
	draw_circle(Vector2(50, 58), 2.0, _tint(cord))


func _ember(main: Color, deep: Color, bright: Color) -> void:
	draw_circle(Vector2(50, 52), 30.0, _tint(Color(main, 0.18)))
	draw_circle(Vector2(50, 52), 24.0, _tint(deep))
	draw_arc(Vector2(50, 52), 24.0, 0.0, TAU, 28, _tint(bright), 2.0)
	var flame: PackedVector2Array = [Vector2(50, 30), Vector2(62, 52), Vector2(56, 70), Vector2(44, 70), Vector2(38, 52), Vector2(46, 44)]
	_poly(flame, main, deep)
	_poly([Vector2(50, 46), Vector2(56, 60), Vector2(52, 68), Vector2(46, 68), Vector2(44, 58)], bright, main)


func _shard(main: Color, deep: Color, bright: Color) -> void:
	draw_circle(Vector2(50, 50), 32.0, _tint(Color(bright, 0.14)))
	var crystal: PackedVector2Array = [Vector2(50, 12), Vector2(66, 40), Vector2(58, 84), Vector2(42, 84), Vector2(34, 40)]
	_poly(crystal, main, deep)
	_poly([Vector2(50, 12), Vector2(58, 40), Vector2(50, 84), Vector2(42, 84), Vector2(34, 40)], deep, deep)
	draw_line(Vector2(50, 18), Vector2(50, 76), _tint(bright), 1.6)
	draw_line(Vector2(34, 40), Vector2(66, 40), _tint(bright), 1.2)


func _dashed_ring() -> void:
	for i: int in range(12):
		var a0: float = TAU * float(i) / 12.0
		draw_arc(Vector2(50, 50), 24.0, a0, a0 + TAU / 24.0, 4, _tint(Color("46505e")), 3.0)
