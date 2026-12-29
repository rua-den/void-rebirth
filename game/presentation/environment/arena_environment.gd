class_name ArenaEnvironment
extends Node2D
## Layered, atmospheric environment for The Hollow Reach (V05). Presentation only: it never moves
## actors, changes spawn points or arena geometry, and has no collision.
##
## Layers (back to front):
##   Ground (flagstones, cracks, masonry decals, gold ring motif)  -> behind actors
##   Props  (pillars, lanterns, crystals, foliage, foot-Y sorted)  -> behind actors
##   Glow   (additive lantern / crystal light, flicker)            -> behind actors
##   Front  (z_index FRONT_Z: soft dark foreground blades, vignette, boss-enraged edge tint). It
##          only covers area outside the playfield (see EnvironmentLayout), so feet and health
##          bars are never hidden.
##
## The host must place this node behind its actors (ArenaView does via show_behind_parent).
##
## Quality: FULL draws bevelled stones, fine cracks, all glows with flicker and detailed props.
## LOW (the cheap variant) uses larger stones without bevels, fewer decals, lantern glows only,
## no flicker and fewer blades. Both use only gl_compatibility features (polygons, polylines,
## additive CanvasItemMaterial, GradientTexture2D).

enum Quality { FULL, LOW }

const AreaTheme = preload("res://game/presentation/environment/area_theme.gd")

const DEFAULT_SEED: int = 20261213
const FRONT_Z: int = 10
const _RAGE_ALPHA: float = 0.10
const _RAGE_EASE_PER_SECOND: float = 1.5

# The original procedural art is static until bounds/seed/quality changes.
# Preserve it as two native logical-resolution render targets rather than
# replaying its thousands of canvas commands every displayed frame.
const CACHE_MAX_SIDE: int = 4096
const CACHE_MAX_PIXELS: int = 12000000


class StaticPaintCache extends Node2D:
	var target: SubViewport
	var canvas: EnvironmentCanvas
	var image: Sprite2D

	func _init() -> void:
		target = SubViewport.new()
		target.name = "StaticTarget"
		target.size = Vector2i(2, 2)
		target.world_2d = World2D.new()
		target.disable_3d = true
		target.transparent_bg = true
		target.gui_disable_input = true
		target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(target)
		canvas = EnvironmentCanvas.new()
		target.add_child(canvas)
		image = Sprite2D.new()
		image.name = "CachedArt"
		image.centered = false
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# The transparent viewport accumulates premultiplied color.
		var blend := CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		image.material = blend
		image.texture = target.get_texture()
		add_child(image)

	func rebuild(rect: Rect2, painter: Callable) -> void:
		# Rects are pixel-aligned and the target uses exactly 1 px/world unit.
		target.size = Vector2i(rect.size)
		canvas.position = -rect.position
		canvas.painter = painter
		canvas.queue_redraw()
		image.position = rect.position
		target.render_target_update_mode = SubViewport.UPDATE_ONCE

var _bounds: Rect2 = Rect2()
var _weather: EnvironmentCanvas
var _area: StringName = &"area_01"
var _seed: int = DEFAULT_SEED
var _quality: Quality = Quality.FULL
var _layout: EnvironmentLayout = EnvironmentLayout.new()
var _paused: bool = false
var _speed: int = 1
var _time: float = 0.0
var _boss_enraged: bool = false
var _enrage_toggles: int = 0
var _enrage_amount: float = 0.0
var _exterior: Sprite2D
var _exterior_rect := Rect2()
var _ground: EnvironmentCanvas
var _props: EnvironmentCanvas
var _glow_root: Node2D
var _front: Node2D
var _front_canvas: EnvironmentCanvas
var _vignette: Sprite2D
var _rage_edge: Sprite2D
var _glow_sprites: Array[Sprite2D] = []
var _additive: CanvasItemMaterial = CanvasItemMaterial.new()
var _static_cache_requested: bool = false
var _back_cache: StaticPaintCache
var _front_cache: StaticPaintCache
var _cache_revision: int = 0
var _builds: int = 0


func _init() -> void:
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	# A single bounded texture draw behind both uncached and cached native art.
	# It never replaces or moves the authored stones, props, ring or vignette.
	_exterior = Sprite2D.new()
	_exterior.name = "ExteriorStone"
	_exterior.centered = false
	_exterior.region_enabled = true
	_exterior.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_exterior.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var exterior_material := ShaderMaterial.new()
	exterior_material.shader = EnvironmentTextures.exterior_feather_shader()
	_exterior.material = exterior_material
	_exterior.hide()
	add_child(_exterior)
	_ground = _canvas("Ground", func(ci: CanvasItem) -> void: EnvironmentPainter.draw_ground(ci, _layout))
	_props = _canvas("Props", func(ci: CanvasItem) -> void: EnvironmentPainter.draw_props(ci, _layout.props, _layout.low))
	_glow_root = Node2D.new()
	_glow_root.name = "Glow"
	add_child(_glow_root)
	_front = Node2D.new()
	_front.name = "Front"
	_front.z_index = FRONT_Z
	add_child(_front)
	_front_canvas = EnvironmentCanvas.new()
	_front_canvas.name = "Blades"
	_front_canvas.painter = func(ci: CanvasItem) -> void: EnvironmentPainter.draw_props(ci, _layout.front_props, _layout.low)
	_front.add_child(_front_canvas)
	_vignette = Sprite2D.new()
	_vignette.name = "Vignette"
	_vignette.texture = EnvironmentTextures.vignette()
	_front.add_child(_vignette)
	_rage_edge = Sprite2D.new()
	_rage_edge.name = "RageEdge"
	_rage_edge.texture = EnvironmentTextures.edge_glow()
	_rage_edge.material = _additive
	_rage_edge.modulate = Color(VoidTokens.ENEMY_ENRAGED, 0.0)
	_front.add_child(_rage_edge)
	_update_processing()


func _canvas(node_name: String, painter: Callable) -> EnvironmentCanvas:
	var c := EnvironmentCanvas.new()
	c.name = node_name
	c.painter = painter
	add_child(c)
	return c


func _ready() -> void:
	_sync_static_cache()


## Only the normal live host opts in. Labs and headless keep direct drawing.
func set_static_cache_enabled(enabled: bool) -> void:
	if enabled == _static_cache_requested:
		return
	_static_cache_requested = enabled
	_sync_static_cache()


func static_cache_active() -> bool:
	return is_instance_valid(_back_cache) and is_instance_valid(_front_cache)


func static_cache_revision() -> int:
	return _cache_revision


static func _pixel_rect(rect: Rect2) -> Rect2:
	var origin: Vector2 = rect.position.floor()
	return Rect2(origin, rect.end.ceil() - origin)


## Include art outside the ground rectangle: overhanging stones, crack walks,
## shadow/foliage extents, and foreground blades. Never scale down to fit.
static func static_cache_rects(layout_data: EnvironmentLayout) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if layout_data == null or layout_data.is_empty():
		return result
	var back: Rect2 = layout_data.ground.grow(416.0)
	for p: EnvironmentLayout.Prop in layout_data.props:
		back = back.merge(p.rect.grow(64.0))
	var front: Rect2 = layout_data.ground
	for p: EnvironmentLayout.Prop in layout_data.front_props:
		var reach: float = p.size + p.height + 64.0
		front = front.merge(Rect2(p.foot - Vector2.ONE * reach, Vector2.ONE * reach * 2.0))
	back = _pixel_rect(back)
	front = _pixel_rect(front)
	if maxf(back.size.x, back.size.y) > CACHE_MAX_SIDE or maxf(front.size.x, front.size.y) > CACHE_MAX_SIDE:
		return result
	if back.get_area() + front.get_area() > CACHE_MAX_PIXELS:
		return result
	result.assign([back, front])
	return result


func _drop_static_cache() -> void:
	if is_instance_valid(_back_cache):
		remove_child(_back_cache)
		_back_cache.free()
		_back_cache = null
	if is_instance_valid(_front_cache):
		_front.remove_child(_front_cache)
		_front_cache.free()
		_front_cache = null
	_ground.show()
	_props.show()
	_front_canvas.show()


func _sync_static_cache() -> void:
	if not _static_cache_requested or not is_inside_tree() or DisplayServer.get_name() == "headless":
		_drop_static_cache()
		return
	var rects: Array[Rect2] = static_cache_rects(_layout)
	if rects.size() != 2:
		# Oversized/empty layouts keep the original vector rendering.
		_drop_static_cache()
		return
	if not static_cache_active():
		_back_cache = StaticPaintCache.new()
		_back_cache.name = "StaticBackCache"
		add_child(_back_cache)
		move_child(_back_cache, _glow_root.get_index())
		_front_cache = StaticPaintCache.new()
		_front_cache.name = "StaticFrontCache"
		_front.add_child(_front_cache)
		_front.move_child(_front_cache, _vignette.get_index())
	_back_cache.rebuild(rects[0], func(ci: CanvasItem) -> void:
		EnvironmentPainter.draw_ground(ci, _layout)
		ci.draw_set_transform(Vector2.ZERO)
		EnvironmentPainter.draw_props(ci, _layout.props, _layout.low))
	_front_cache.rebuild(rects[1], func(ci: CanvasItem) -> void:
		EnvironmentPainter.draw_props(ci, _layout.front_props, _layout.low))
	_ground.hide()
	_props.hide()
	_front_canvas.hide()
	_cache_revision += 1


## The playfield (ArenaView passes Rect2(-half_extents, half_extents * 2)). Dressing extends well
## beyond it. Identical bounds are a no-op; changed bounds rebuild everything deterministically.
func set_bounds(rect: Rect2) -> void:
	if rect == _bounds:
		return
	_bounds = rect
	_rebuild()


## Swaps the dressing only; bounds and geometry stay. Unthemed ids use the stock arena.
func set_area(area_id: StringName) -> void:
	if area_id == _area:
		return
	var stock: bool = not AreaTheme.has_theme(area_id) and not AreaTheme.has_theme(_area)
	_area = area_id
	if not stock:
		_rebuild()


func area_id() -> StringName:
	return _area


func set_seed(value: int) -> void:
	if value == _seed:
		return
	_seed = value
	_rebuild()


## Cheap quality switch (see class comment). Rebuilds the layout for the new quality.
func set_quality(value: Quality) -> void:
	if value == _quality:
		return
	_quality = value
	_rebuild()
	_update_processing()


func quality() -> Quality:
	return _quality


## Presentation-only boss mood: a subtle red shift of lantern light and the scene edge. Calling it
## with the current value is a no-op, so the shift starts once per change.
func set_boss_enraged(enraged: bool) -> void:
	if enraged == _boss_enraged:
		return
	_boss_enraged = enraged
	_enrage_toggles += 1
	_update_processing()


func boss_enraged() -> bool:
	return _boss_enraged


## Number of times the enraged state actually changed.
func enrage_toggle_count() -> int:
	return _enrage_toggles


## 0..1 eased ambient shift (moves only while the presentation clock runs).
func enrage_amount() -> float:
	return _enrage_amount


## Flicker and ambient motion freeze while paused; speed (1, 2, ...) scales the motion.
func set_presentation_clock(paused: bool, speed: int) -> void:
	_paused = paused
	_speed = maxi(speed, 1)


## Full layout builds so far.
func build_count() -> int:
	return _builds


func layout_signature() -> String:
	return _layout.signature()


func layout() -> EnvironmentLayout:
	return _layout


func bounds() -> Rect2:
	return _bounds


## Draw commands plus light sprites; the number the quality switch lowers.
func draw_object_count() -> int:
	return _layout.draw_op_estimate() + _glow_sprites.size() + 2 + int(_exterior.visible)


## World-space viewport supplied only by the live camera. At 1x, the original
## floor already covers it and the layer is hidden. Zoom changes update one
## quad, not the seeded layout or its static-cache targets.
func set_viewport_exterior(rect: Rect2) -> void:
	if rect == _exterior_rect:
		return
	_exterior_rect = rect
	_sync_exterior()


func _sync_exterior() -> void:
	var show := _exterior_rect.has_area() and not _layout.is_empty() and not _layout.ground.encloses(_exterior_rect)
	_exterior.visible = show
	if not show:
		return
	if _exterior.texture == null:
		_exterior.texture = EnvironmentTextures.exterior_stone()
	# The authored floor's perimeter already has a neutral dark vignette.
	# Match that edge (not the warmer inner stone palette), then softly
	# feather into dim architectural tiles in the surrounding space.
	_exterior.position = _exterior_rect.position
	_exterior.region_rect = _exterior_rect
	var material := _exterior.material as ShaderMaterial
	material.set_shader_parameter("exterior_origin", _exterior_rect.position)
	material.set_shader_parameter("floor_min", _layout.ground.position)
	material.set_shader_parameter("floor_max", _layout.ground.end)


func back_layer_nodes() -> Array[Node]:
	return [_ground, _props, _glow_root]


func front_layer() -> Node2D:
	return _front


func glow_sprites() -> Array[Sprite2D]:
	return _glow_sprites


func _process(delta: float) -> void:
	advance_presentation(delta)


## Advances flicker and the enraged ease. _process calls this; tests may call it directly.
func advance_presentation(delta: float) -> void:
	if _paused:
		return
	var step := delta * float(_speed)
	_time += step
	var target: float = 1.0 if _boss_enraged else 0.0
	var eased := false
	if not is_equal_approx(_enrage_amount, target):
		_enrage_amount = move_toward(_enrage_amount, target, _RAGE_EASE_PER_SECOND * step)
		eased = true
	if _weather != null and _weather.visible:
		_weather.queue_redraw()
	if _quality == Quality.FULL or eased:
		_apply_ambient()
	_update_processing()


static func flicker(time: float, phase: float, amount: float) -> float:
	return 1.0 + amount * (0.55 * sin(time * 7.1 + phase * TAU) + 0.3 * sin(time * 13.7 + phase * 3.1) + 0.15 * sin(time * 3.3 + phase))


func _update_processing() -> void:
	set_process(_quality == Quality.FULL or not is_equal_approx(_enrage_amount, 1.0 if _boss_enraged else 0.0))


func _rebuild() -> void:
	_builds += 1
	_layout = EnvironmentLayout.build(_bounds, _seed, _quality == Quality.LOW)
	AreaTheme.apply(_layout, _area)
	var show_weather := _area in [AreaTheme.CINDER, AreaTheme.ABBEY, AreaTheme.RUST, AreaTheme.CANOPY] and not _layout.is_empty() and _quality == Quality.FULL
	if show_weather and _weather == null:
		_weather = _canvas("Weather", func(ci: CanvasItem) -> void:
			if _area == AreaTheme.RUST:
				AreaTheme.RustDressing.draw_steam(ci,_layout.bounds,_time)
			elif _area == AreaTheme.ABBEY:
				AreaTheme.AbbeyDressing.draw_crests(ci, _layout.bounds, _time)
			elif _area == AreaTheme.CANOPY:
				AreaTheme.FrontierDressing.draw_petals(ci, _layout.bounds, _time)
			else:
				AreaTheme.draw_embers(ci, _layout.bounds, _time))
	if _weather != null:
		_weather.visible = show_weather
	for s: Sprite2D in _glow_sprites:
		_glow_root.remove_child(s)
		s.free()
	_glow_sprites.clear()
	for g: EnvironmentLayout.Glow in _layout.glows:
		var s := Sprite2D.new()
		s.texture = EnvironmentTextures.glow()
		s.material = _additive
		s.position = g.pos
		s.scale = g.radii * 2.0 / float(EnvironmentTextures.SIZE)
		_glow_root.add_child(s)
		_glow_sprites.append(s)
	if _layout.is_empty():
		_vignette.visible = false
		_rage_edge.visible = false
	else:
		var ctr := _layout.ground.get_center()
		var sc := _layout.ground.size / float(EnvironmentTextures.SIZE)
		for s: Sprite2D in [_vignette, _rage_edge]:
			s.visible = true
			s.position = ctr
			s.scale = sc
	_sync_exterior()
	_apply_ambient()
	_ground.queue_redraw()
	_props.queue_redraw()
	_front_canvas.queue_redraw()
	_sync_static_cache()


func _apply_ambient() -> void:
	for i: int in range(_glow_sprites.size()):
		var g := _layout.glows[i]
		var amount := g.flicker if _quality == Quality.FULL else 0.0
		var k := 1.0
		if amount > 0.0:
			if g.kind == EnvironmentLayout.GlowKind.CRYSTAL_POOL or g.kind == EnvironmentLayout.GlowKind.CRYSTAL_BLOOM:
				k = 1.0 + amount * sin(_time * 1.6 + g.phase * TAU)
			else:
				k = flicker(_time, g.phase, amount)
		var c := g.color
		var tinted := c.lerp(VoidTokens.ENEMY_ENRAGED, _enrage_amount * 0.35)
		_glow_sprites[i].modulate = Color(tinted.r, tinted.g, tinted.b, c.a * k)
	_rage_edge.modulate = Color(VoidTokens.ENEMY_ENRAGED, _RAGE_ALPHA * _enrage_amount)
